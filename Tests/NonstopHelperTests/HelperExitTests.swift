import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

@MainActor
struct HelperExitTests {
    @Test func exitsAfterTheAppIsGone() async throws {
        let helper = HelperFixture()
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.controller.exitWhenIdle()
        try await Task.sleep(for: .milliseconds(120))
        #expect(helper.exitCount == 0)
        helper.controller.clientDidDisconnect(sessionID: helper.appSessionID)
        #expect(helper.sleepControl.isSleepDisabled == false)
        try await waitUntil { helper.exitCount == 1 }
        #expect(helper.exitCount == 1)
    }

    @Test func doesNotExitWhileTheSleepSettingIsNotRestored() async throws {
        let helper = HelperFixture()
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.sleepControl.ignoresChanges = true
        helper.controller.clientDidDisconnect(sessionID: helper.appSessionID)
        try await Task.sleep(for: .milliseconds(150))
        #expect(helper.exitCount == 0)
        helper.sleepControl.ignoresChanges = false
        helper.controller.updateKeepingAwake()
        try await waitUntil { helper.exitCount == 1 }
        #expect(helper.exitCount == 1)
        #expect(helper.sleepControl.isSleepDisabled == false)
    }

    @Test func replacedHelperExitsInsteadOfServingTheNewApp() {
        let helper = HelperFixture()
        helper.isHelperReplaced = true
        helper.attachApp()
        #expect(helper.exitCount == 1)
        #expect(helper.receivedStatuses.isEmpty)
    }

    @Test func executableIsReplacedWhenAnotherFileTakesItsPath() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopHelperTests/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "NonstopHelper"), newURL = folder.appending(path: "New")
        try Data("old".utf8).write(to: url)
        let executable = HelperExecutable(url: url)
        #expect(!executable.isReplaced)
        try Data("new".utf8).write(to: newURL)
        _ = try FileManager.default.replaceItemAt(url, withItemAt: newURL)
        #expect(executable.isReplaced)
    }
}
