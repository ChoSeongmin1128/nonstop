import NonstopCore
import Foundation
import Testing
import XPC
@testable import Nonstop
@testable import NonstopHelperKit

@MainActor
final class XPCHelperFixture {
    let helper = HelperFixture()
    private(set) var clientSessions: [XPCSession] = []
    private let listener: XPCListener

    init(roleOfSender: @escaping @Sendable (XPCReceivedMessage) -> HelperClientRole?) {
        let receiver = HelperRequestReceiver(controller: helper.controller, roleOfSender: roleOfSender)
        listener = XPCListener(targetQueue: .main, incomingSessionHandler: receiver.accept)
    }

    func connectApp() -> DaemonHelperConnection {
        DaemonHelperConnection { [self] receiveMessage, receiveCancellation in
            let session = try XPCSession(endpoint: listener.endpoint, targetQueue: .main, incomingMessageHandler: receiveMessage, cancellationHandler: receiveCancellation)
            clientSessions.append(session)
            return session
        }
    }

    func openSession() throws -> XPCSession {
        let session = try XPCSession(endpoint: listener.endpoint, targetQueue: .main, cancellationHandler: nil)
        clientSessions.append(session)
        return session
    }

    func endClientSessions() {
        clientSessions.forEach { $0.cancel(reason: "test ended") }
        clientSessions = []
    }

    func tearDown() {
        endClientSessions()
        listener.cancel()
    }
}

@MainActor
struct HelperConnectionTests {
    private func reply(to message: some Encodable & Sendable, from session: XPCSession) async throws -> HelperReply {
        try await withCheckedThrowingContinuation { continuation in
            do { try session.send(message) { (result: Result<HelperReply, any Error>) in continuation.resume(with: result) } } catch { continuation.resume(throwing: error) }
        }
    }

    @Test func appSendsCommandsAndReceivesStatusChanges() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        let connection = fixture.connectApp()
        var receivedStatuses: [NonstopStatus] = []
        connection.onStatusChange = { receivedStatuses.append($0) }
        try await connection.attachApp(settings: NonstopSettings())
        #expect(connection.isAppAttached)
        try await connection.send(.turnOn(.minutes(120)))
        #expect(fixture.helper.sleepControl.isSleepDisabled == true)
        try await waitUntil { receivedStatuses.count == 2 }
        #expect(receivedStatuses.map(\.isOn) == [false, true])
        fixture.helper.changeConditions { $0.batteryPercent = 10 }
        try await waitUntil { receivedStatuses.count == 3 }
        #expect(receivedStatuses.last == fixture.helper.controller.status)
        #expect(receivedStatuses.last?.automaticOffReason == .lowBattery)
        await #expect(throws: HelperFailure.batteryTooLowToKeepOn) { try await connection.send(.keepOnDespiteLowBattery) }
        #expect(try await connection.loadHistory().count == 2)
        try await connection.clearHistory()
        #expect(try await connection.loadHistory().isEmpty)
    }

    @Test func reportedWiFiTurnsOn() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        let connection = fixture.connectApp()
        var settings = NonstopSettings()
        settings.wifiAutoOnRules = [WiFiAutoOnRule(networkName: "Office")]
        try await connection.attachApp(settings: settings)
        try await connection.reportConnectedWiFi(networkName: "Office")
        #expect(fixture.helper.controller.status.isOn)
    }

    @Test func losingTheAppTurnsOff() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        let connection = fixture.connectApp()
        try await connection.attachApp(settings: NonstopSettings())
        try await connection.send(.turnOn(.indefinite))
        fixture.endClientSessions()
        try await waitUntil { fixture.helper.sleepControl.isSleepDisabled == false }
        #expect(fixture.helper.sleepControl.isSleepDisabled == false)
        #expect(!fixture.helper.controller.status.isOn)
    }

    @Test func losingTheAppRestoresWhatItSlowed() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        let app = fixture.helper.processControl.start(10, "/Applications/Drawing.app/Contents/MacOS/Drawing")
        fixture.helper.processControl.change(10) { $0.isSlowed = true }
        let connection = fixture.connectApp(), slowed = SlowedProcesses(beganAt: december2026(28, 18, 0), identities: [app])
        // 연결된 앱이 없으면 끊길 때 되돌릴 수 없음
        await #expect(throws: HelperFailure.appNotRunning) { try await connection.reportSlowedProcesses(slowed) }
        try await connection.attachApp(settings: NonstopSettings())
        try await connection.reportSlowedProcesses(slowed)
        #expect(fixture.helper.processControl.slowedPIDs == [10])
        fixture.endClientSessions()
        try await waitUntil { fixture.helper.processControl.slowedPIDs.isEmpty }
        #expect(fixture.helper.processControl.slowedPIDs.isEmpty)
    }

    @Test func anAppThatIsNotRunningCannotReportSlowedProcesses() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        fixture.helper.attachApp()
        let request = HelperRequest.reportSlowedProcesses(nil, app: ProcessIdentity(pid: getpid(), startMicrosecondsSince1970: 0))
        #expect(try await reply(to: request, from: fixture.openSession()) == .failed(.requestNotPermitted))
    }

    @Test func losingTheHelperIsReportedAndTheAppCanAttachAgain() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        let dyingHelper = XPCListener(targetQueue: .main) { incomingSession in
            let (decision, session) = incomingSession.accept(incomingMessageHandler: { (_: XPCReceivedMessage) -> (any Encodable)? in nil })
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { session.cancel(reason: "helper died") }
            return decision
        }
        defer { dyingHelper.cancel() }
        var openedSessionCount = 0
        let connection = DaemonHelperConnection { receiveMessage, receiveCancellation in
            openedSessionCount += 1
            guard openedSessionCount > 1 else {
                return try XPCSession(endpoint: dyingHelper.endpoint, targetQueue: .main, incomingMessageHandler: receiveMessage, cancellationHandler: receiveCancellation)
            }
            return try fixture.openSession()
        }
        var disconnectCount = 0
        connection.onDisconnect = { disconnectCount += 1 }
        await #expect(throws: HelperConnectionError.notConnected) { try await connection.attachApp(settings: NonstopSettings()) }
        try await waitUntil { disconnectCount == 1 }
        #expect(disconnectCount == 1)
        #expect(!connection.isAppAttached)
        try await connection.attachApp(settings: NonstopSettings())
        #expect(connection.isAppAttached)
    }

    @Test func commandLineToolCanOnlyUseAgentCommands() async throws {
        let fixture = XPCHelperFixture { _ in .commandLineTool }
        defer { fixture.tearDown() }
        let session = try fixture.openSession()
        let agentCommand = HelperRequest.command(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", endsAt: december2026(28, 20, 0))))
        #expect(try await reply(to: agentCommand, from: session) == .failed(.appNotRunning))
        fixture.helper.attachApp()
        for request: HelperRequest in [.attachApp(NonstopSettings()), .command(.turnOn(.indefinite)), .command(.turnOff), .command(.keepOnDespiteLowBattery), .command(.changeSettings(NonstopSettings())), .clearHistory, .reportConnectedWiFi(networkName: "Office"), .reportSlowedProcesses(nil, app: ProcessIdentity(pid: 1, startMicrosecondsSince1970: 0))] {
            #expect(try await reply(to: request, from: session) == .failed(.requestNotPermitted))
        }
        #expect(!fixture.helper.controller.status.isOn)
        #expect(try await reply(to: agentCommand, from: session) == .status(fixture.helper.controller.status))
        #expect(fixture.helper.receivedStatuses.last?.isOn == true)
        fixture.endClientSessions()
        try await Task.sleep(for: .milliseconds(100))
        #expect(fixture.helper.controller.status.isOn)
    }

    @Test func unsignedClientIsRejected() async throws {
        let fixture = XPCHelperFixture(roleOfSender: HelperClientRole.init(senderOf:))
        defer { fixture.tearDown() }
        #expect(try await reply(to: HelperRequest.attachApp(NonstopSettings()), from: fixture.openSession()) == .failed(.requestNotPermitted))
    }

    @Test func unreadableRequestIsAnswered() async throws {
        let fixture = XPCHelperFixture { _ in .app }
        defer { fixture.tearDown() }
        #expect(try await reply(to: ["unknown": "request"], from: fixture.openSession()) == .failed(.unreadableRequest))
    }
}
