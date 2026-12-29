import AppKit
import NonstopCore
import ServiceManagement
import XPC

// 상태는 답이 아니라 도우미가 보내는 메시지로만 받음. 둘을 섞으면 늦게 처리된 답이 새 상태를 덮어쓸 수 있음
@MainActor
final class DaemonHelperConnection: HelperConnection {
    typealias ReceiveMessage = @Sendable (XPCReceivedMessage) -> (any Encodable)?
    typealias ReceiveCancellation = @Sendable (XPCRichError) -> Void
    typealias OpenSession = (@escaping ReceiveMessage, @escaping ReceiveCancellation) throws -> XPCSession

    var onStatusChange: (NonstopStatus) -> Void = { _ in }
    var onDisconnect: () -> Void = {}
    private(set) var isAppAttached = false

    private let daemon = SMAppService.daemon(plistName: "\(NonstopBundleIdentifier.helper).plist")
    private let openSession: OpenSession
    private var session: XPCSession?
    private var sessionID = UUID()

    init(openSession: @escaping OpenSession = openSessionToDaemon) { self.openSession = openSession }

    var approval: HelperApproval { daemon.status == .enabled ? .granted : .needed }

    func requestApproval() throws {
        guard daemon.status != .enabled, daemon.status != .requiresApproval else { return }
        do { try daemon.register() } catch where daemon.status == .requiresApproval {}
    }

    func openApprovalSettings() {
        if !NSWorkspace.shared.open(BackgroundActivitySettingsRow.url) { SMAppService.openSystemSettingsLoginItems() }
    }

    func registerApprovedHelperAgain() throws { try daemon.register() }

    func attachApp(settings: NonstopSettings) async throws {
        _ = try await reply(to: .attachApp(settings))
        // 답을 받은 직후 도우미가 끝났으면 다시 연결하게 함
        guard session != nil else { throw HelperConnectionError.notConnected }
        isAppAttached = true
    }

    func send(_ command: NonstopCommand) async throws { _ = try await reply(to: .command(command)) }

    func reportConnectedWiFi(networkName: String?) async throws { _ = try await reply(to: .reportConnectedWiFi(networkName: networkName)) }

    func reportExternalDisplay(isConnected: Bool) async throws { _ = try await reply(to: .reportExternalDisplay(isConnected: isConnected)) }

    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?) async throws {
        guard let app = ProcessIdentity.running(getpid()) else { throw HelperConnectionError.notConnected }
        _ = try await reply(to: .reportSlowedProcesses(slowedProcesses, app: app))
    }

    func loadHistory() async throws -> [HistoryEntry] {
        guard case .history(let entries) = try await reply(to: .readHistory) else { throw HelperConnectionError.notConnected }
        return entries
    }

    func clearHistory() async throws { _ = try await reply(to: .clearHistory) }

    private func reply(to request: HelperRequest) async throws -> HelperReply {
        let result: Result<HelperReply, any Error> = await withCheckedContinuation { continuation in
            do {
                try currentSession().send(request) { continuation.resume(returning: $0) }
            } catch {
                continuation.resume(returning: .failure(error))
            }
        }
        switch result {
        case .success(.failed(let failure)):
            TroubleshootingLog.shared.note(.helper, "요청을 거절함: \(failure.logText)")
            throw failure
        case .success(let reply): return reply
        case .failure(let error):
            TroubleshootingLog.shared.note(.helper, "요청을 보내지 못함: \(error.logText)")
            throw HelperConnectionError.notConnected
        }
    }

    private func currentSession() throws -> XPCSession {
        if let session { return session }
        let id = UUID()
        let newSession = try openSession(
            { [weak self] message in
                let status = try? message.decode(as: NonstopStatus.self)
                MainActor.assumeIsolated { if let self, let status, self.sessionID == id { self.onStatusChange(status) } }
                return nil
            },
            { [weak self] _ in MainActor.assumeIsolated { self?.sessionDidEnd(id: id) } }
        )
        session = newSession
        sessionID = id
        return newSession
    }

    private func sessionDidEnd(id: UUID) {
        guard session != nil, sessionID == id else { return }
        session = nil
        isAppAttached = false
        onDisconnect()
    }

    nonisolated static func openSessionToDaemon(receiveMessage: @escaping ReceiveMessage, receiveCancellation: @escaping ReceiveCancellation) throws -> XPCSession {
        try XPCSession(
            machService: NonstopBundleIdentifier.helper,
            targetQueue: .main,
            options: .privileged,
            requirement: .isFromSameTeam(andMatchesSigningIdentifier: NonstopBundleIdentifier.helper),
            incomingMessageHandler: receiveMessage,
            cancellationHandler: receiveCancellation
        )
    }
}
