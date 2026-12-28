import NonstopCore
import Foundation
import Testing
@testable import Nonstop

@MainActor
struct HelperAttachmentTests {
    private let helper = FakeHelperConnection()

    private func makeModel(longestWaitBeforeQuitting: Duration = .seconds(5)) -> AppModel {
        let settingsURL = FileManager.default.temporaryDirectory.appending(path: "NonstopTests/\(UUID().uuidString)/settings.json")
        return AppModel(settingsFileStore: SettingsFileStore(url: settingsURL), helper: helper, reattachInterval: .milliseconds(10), longestWaitBeforeQuitting: longestWaitBeforeQuitting)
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
