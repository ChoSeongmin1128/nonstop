import Foundation
import NonstopCore
import Testing
@testable import NonstopHelperKit

// 앱이 되돌리지 못하고 끝난 뒤 도우미가 하는 일
@MainActor
struct SlowedProcessRestorerTests {
    private let helper = HelperFixture()
    private let beganAt = december2026(28, 18, 0)
    private var processControl: FakeProcessControl { helper.processControl }

    private func startSlowed(_ pid: pid_t, _ path: String = "/Applications/Drawing.app/Contents/MacOS/Drawing", userID: uid_t = getuid(), at date: Date? = nil) -> ProcessIdentity {
        let identity = processControl.start(pid, path, userID: userID, at: date)
        processControl.change(pid) { $0.isSlowed = true }
        return identity
    }

    private func report(_ identities: Set<ProcessIdentity>) throws {
        try helper.controller.reportSlowedProcesses(SlowedProcesses(beganAt: beganAt, identities: identities), ofUser: getuid())
    }

    private func disconnectApp() { helper.controller.clientDidDisconnect(sessionID: helper.appSessionID) }

    @Test func restoresOnlyWhatTheAppSlowedForItsUser() throws {
        helper.attachApp()
        let app = startSlowed(10), ofAnotherUser = startSlowed(11, userID: getuid() + 1), ofRoot = startSlowed(12, userID: 0)
        _ = startSlowed(13)
        let ended = startSlowed(14)
        processControl.end(14)
        _ = startSlowed(14)
        // 느려진 앱이 새로 띄운 것과, macOS가 스스로 느리게 한 것
        processControl.start(15, "/usr/bin/python3", parent: 10, at: beganAt + 60)
        _ = startSlowed(16, "/Applications/Drawing.app/Contents/PlugIns/Thumbnail.appex/Contents/MacOS/Thumbnail")
        try report([app, ofAnotherUser, ofRoot, ended])
        disconnectApp()
        #expect(processControl.slowedPIDs == [11, 12, 13, 14, 16])
    }

    @Test func childrenStartedWhileRestoringAreRestored() throws {
        helper.attachApp()
        let app = startSlowed(10), another = startSlowed(11)
        var hasStarted = false
        processControl.onChange = { [processControl, beganAt] process in
            guard !hasStarted, let parent = [10, 11].first(where: { $0 != process.pid }) else { return }
            hasStarted = true
            processControl.start(12, "/usr/bin/python3", parent: parent, at: beganAt + 60)
        }
        try report([app, another])
        disconnectApp()
        #expect(hasStarted && processControl.slowedPIDs.isEmpty)
    }

    @Test func leavesItToAnAppThatIsAttachedAgain() throws {
        helper.attachApp()
        try report([startSlowed(10)])
        let newSessionID = UUID()
        helper.controller.attachApp(sessionID: newSessionID, settings: NonstopSettings()) { _ in }
        disconnectApp()
        #expect(processControl.slowedPIDs == [10])
        helper.controller.clientDidDisconnect(sessionID: newSessionID)
        #expect(processControl.slowedPIDs.isEmpty)
    }

    @Test func doesNothingAfterTheAppRestored() throws {
        helper.attachApp()
        try report([startSlowed(10)])
        try helper.controller.reportSlowedProcesses(nil, ofUser: getuid())
        disconnectApp()
        #expect(processControl.changeCount == 0)
    }

    @Test func restoresBeforeTheHelperExits() async throws {
        helper.attachApp()
        try report([startSlowed(10)])
        helper.controller.turnOffAndExit()
        #expect(processControl.slowedPIDs.isEmpty && helper.exitCount == 1)
    }

    @Test func aCommandLineToolThatDisconnectsRestoresNothing() throws {
        helper.attachApp()
        try report([startSlowed(10)])
        helper.controller.clientDidDisconnect(sessionID: UUID())
        #expect(processControl.slowedPIDs == [10])
    }
}
