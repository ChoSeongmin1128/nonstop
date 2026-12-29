import NonstopCore
import Foundation
import Testing
@testable import Nonstop

@MainActor
struct HelperAttachmentTests {
    private let helper = FakeHelperConnection()

    private func makeModel(longestWaitBeforeQuitting: Duration = .seconds(5)) -> AppModel {
        AppModel(settingsFileStore: SettingsFileStore(url: makeTemporaryTestFolder().appending(path: "settings.json")), helper: helper, reattachInterval: .milliseconds(10), longestWaitBeforeQuitting: longestWaitBeforeQuitting)
    }

    private func waitUntil(_ isSatisfied: () -> Bool) async throws {
        let deadline = Date.now + 5
        while !isSatisfied(), Date.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test func statusSentByTheHelperIsShown() async throws {
        let model = makeModel()
        model.keepAttachedToHelper()
        try await waitUntil { helper.isAppAttached }
        #expect(helper.attachedSettings == [model.settings])
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.powerAdapterConnected)]
        helper.onStatusChange(status)
        #expect(model.status == status)
    }

    @Test func doesNotAttachWithoutApproval() async throws {
        helper.approval = .needed
        let model = makeModel()
        model.keepAttachedToHelper()
        try await Task.sleep(for: .milliseconds(50))
        #expect(helper.attachedSettings.isEmpty)
        #expect(model.errorMessage == nil)
    }

    @Test func approvedButMissingHelperIsRegisteredAgainWithoutShowingAnError() async throws {
        helper.canAttachApp = false
        helper.registeringAgainMakesHelperAvailable = true
        let model = makeModel()
        model.keepAttachedToHelper()
        try await waitUntil { helper.isAppAttached }
        #expect(helper.isAppAttached)
        #expect(helper.registeredAgainCount == 1)
        #expect(model.errorMessage == nil)
    }

    @Test func helperThatNeverAnswersIsRegisteredAgainOnlyOnce() async throws {
        helper.canAttachApp = false
        let model = makeModel()
        model.keepAttachedToHelper()
        try await waitUntil { model.errorMessage != nil }
        try await Task.sleep(for: .milliseconds(50))
        #expect(model.errorMessage == HelperConnectionError.notConnected.localizedDescription)
        #expect(helper.registeredAgainCount == 1)
    }

    @Test func losingTheHelperShowsOffAndAttachesAgainWithTheWiFiName() async throws {
        let model = makeModel()
        model.turnOn(for: .indefinite)
        try await waitUntil { model.status.isOn }
        model.reportConnectedWiFi(networkName: "Office")
        try await waitUntil { helper.reportedNetworkNames == ["Office"] }
        helper.canAttachApp = false
        helper.disconnect()
        #expect(!model.status.isOn)
        try await waitUntil { model.errorMessage != nil }
        #expect(model.errorMessage == HelperConnectionError.notConnected.localizedDescription)
        helper.canAttachApp = true
        try await waitUntil { helper.isAppAttached && model.errorMessage == nil }
        #expect(helper.attachedSettings.count == 2)
        #expect(helper.reportedNetworkNames == ["Office", "Office"])
        #expect(model.errorMessage == nil)
    }

    @Test func keepsOnWhenTheHelperRestarts() async throws {
        let model = makeModel()
        model.keepAttachedToHelper()
        try await waitUntil { helper.isAppAttached }
        let agentRequest = AgentKeepAwakeRequest(agentName: "Claude", note: "빌드", endsAt: .now + 3600), screenRequest = AgentScreenRequest(agentName: "Codex", endsAt: .now + 600)
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser), KeepAwakeReason(.powerAdapterConnected), KeepAwakeReason(.requestedByAgent(name: "Claude", note: "빌드"), endsAt: agentRequest.endsAt)]
        status.screenRequests = [screenRequest]
        helper.onStatusChange(status)
        helper.disconnect()
        try await waitUntil { helper.sentCommands.count == 3 }
        #expect(helper.sentCommands == [.turnOn(.indefinite), .turnOnForAgent(agentRequest), .turnScreenOnForAgent(screenRequest)])
        helper.sentCommands = []
        helper.onStatusChange(NonstopStatus())
        helper.disconnect()
        try await waitUntil { !helper.sentCommands.isEmpty }
        #expect(helper.sentCommands == [.turnOff])
    }

    @Test func losingTheHelperDoesNotLookLikeOpeningTheLid() async throws {
        let model = makeModel()
        model.keepAttachedToHelper()
        try await waitUntil { helper.isAppAttached }
        var status = NonstopStatus()
        status.isLidClosed = true
        status.isPowerAdapterConnected = true
        helper.onStatusChange(status)
        helper.canAttachApp = false
        helper.disconnect()
        #expect(model.status.isLidClosed)
        #expect(model.status.isPowerAdapterConnected)
    }

    @Test func losingTheHelperBeforeTheFirstStatusDoesNotTurnOff() async throws {
        let model = makeModel()
        helper.onDisconnect()
        try await waitUntil { helper.isAppAttached }
        try await Task.sleep(for: .milliseconds(50))
        #expect(helper.sentCommands.isEmpty)
        #expect(!model.status.isOn)
    }

    @Test func turningOffWhileTheHelperIsAwayIsNotUndone() async throws {
        let model = makeModel()
        model.turnOn(for: .indefinite)
        try await waitUntil { model.status.isOn }
        helper.canAttachApp = false
        helper.disconnect()
        model.turnOff()
        helper.sentCommands = []
        helper.canAttachApp = true
        try await waitUntil { helper.isAppAttached }
        try await Task.sleep(for: .milliseconds(50))
        #expect(!helper.sentCommands.contains(.turnOn(.indefinite)))
    }

    @Test func externalDisplayIsReportedWhenItChangesAndWhenAttaching() async throws {
        let model = makeModel()
        model.reportExternalDisplay(isConnected: true)
        #expect(helper.reportedExternalDisplays.isEmpty)
        model.keepAttachedToHelper()
        try await waitUntil { helper.reportedExternalDisplays == [true] }
        model.reportExternalDisplay(isConnected: false)
        try await waitUntil { helper.reportedExternalDisplays == [true, false] }
        #expect(helper.reportedExternalDisplays == [true, false])
    }

    @Test func slowedProcessesAreReportedAgainToARestartedHelper() async throws {
        let model = makeModel(), slowed = SlowedProcesses(beganAt: .now, identities: [ProcessIdentity(pid: 10, startMicrosecondsSince1970: 1)])
        var isReported: [Bool] = []
        model.reportSlowedProcesses(slowed) { isReported.append($0) }
        #expect(isReported == [false])
        model.keepAttachedToHelper()
        try await waitUntil { helper.reportedSlowedProcesses == [slowed] }
        model.reportSlowedProcesses(nil) { isReported.append($0) }
        try await waitUntil { isReported == [false, true] }
        model.reportSlowedProcesses(slowed) { isReported.append($0) }
        try await waitUntil { isReported == [false, true, true] }
        helper.disconnect()
        try await waitUntil { helper.reportedSlowedProcesses.count == 4 }
        #expect(helper.reportedSlowedProcesses == [slowed, nil, slowed, slowed])
    }

    @Test func unreadableSettingsAreSetAsideAndNewOnesAreSaved() throws {
        let folder = makeTemporaryTestFolder(), store = SettingsFileStore(url: folder.appending(path: "settings.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{ \"screenMode\": \"unknown\" }".utf8).write(to: store.url)
        let model = AppModel(settingsFileStore: store, helper: helper)
        #expect(model.errorMessage != nil)
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "settings-unreadable.json").path))
        model.changeSettings { $0.screenMode = .keepDisplayOn }
        #expect(try store.load().screenMode == .keepDisplayOn)
    }

    @Test func resettingKeepsHowLongHistoryIsKept() {
        let model = makeModel()
        model.changeSettings { $0.historyRetention = .forever; $0.screenMode = .keepDisplayOn }
        model.resetSettings()
        #expect(model.settings.historyRetention == .forever)
        #expect(model.settings.screenMode == .darkenWhenUnused)
    }

    @Test func failingToChangeTheSleepSettingIsShownUntilItIsResolved() {
        let model = makeModel()
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]
        status.sleepSettingFailure = .couldNotTurnOn
        helper.onStatusChange(status)
        #expect(!model.status.isOn)
        #expect(model.errorMessage == SleepSettingFailure.couldNotTurnOn.message)
        status.sleepSettingFailure = nil
        helper.onStatusChange(status)
        #expect(model.status.isOn)
        #expect(model.errorMessage == nil)
    }

    @Test func quittingWaitsForTurningOffButNotForever() async throws {
        let model = makeModel(longestWaitBeforeQuitting: .milliseconds(50))
        await model.turnOffBeforeQuitting()
        #expect(helper.sentCommands == [.turnOff])
        helper.repliesToCommands = false
        let start = ContinuousClock.now
        await model.turnOffBeforeQuitting()
        #expect(start.duration(to: .now) < .seconds(5))
    }

    @Test func keepingOnIsOfferedOnlyAboveHalfThePercent() {
        let model = makeModel()
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]
        status.automaticOffReason = .lowBattery
        for (batteryPercent, canKeepOn) in [(20, true), (11, true), (10, false), (3, false), (nil, false)] as [(Int?, Bool)] {
            status.batteryPercent = batteryPercent
            helper.onStatusChange(status)
            #expect(model.canKeepOnDespiteLowBattery == canKeepOn)
        }
    }
}
