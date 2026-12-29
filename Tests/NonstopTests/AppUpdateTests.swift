import Foundation
import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct AppUpdateTests {
    private let appUpdate = AppUpdate()

    @Test func downloadedVersionWaitsUntilTheUserInstallsIt() {
        var installCount = 0
        appUpdate.didStartDownloading(version: "0.2.0")
        #expect(appUpdate.versionReadyToInstall == nil)
        appUpdate.didBecomeReady(version: "0.2.0") { installCount += 1 }
        #expect(appUpdate.versionReadyToInstall == "0.2.0")
        #expect(installCount == 0)
        appUpdate.startInstalling()
        appUpdate.startInstalling()
        #expect(installCount == 1)
        #expect(appUpdate.progress == .installing)
    }

    @Test func onlyACheckByTheUserReportsNothingNewOrAFailure() {
        appUpdate.didFindNothing()
        #expect(appUpdate.progress == .notStarted)
        appUpdate.didFail(message: "offline")
        #expect(appUpdate.progress == .notStarted)
        appUpdate.userDidStartCheck()
        appUpdate.didFindNothing()
        appUpdate.didEnd()
        #expect(appUpdate.progress == .upToDate)
        appUpdate.userDidStartCheck()
        appUpdate.didFail(message: "offline")
        appUpdate.didEnd()
        #expect(appUpdate.progress == .failed(message: "offline"))
        appUpdate.didFindNothing()
        #expect(appUpdate.progress == .notStarted)
    }

    @Test func endingWhileDownloadingGoesBackToTheStart() {
        appUpdate.didStartDownloading(version: "0.2.0")
        appUpdate.didEnd()
        #expect(appUpdate.progress == .notStarted)
    }

    @Test(.savesPicturesOnly) func updateSnapshots() throws {
        let model = makeModelWithTemporarySettings()
        model.appUpdate.connect(checksAutomatically: true, checkForUpdates: {}, onChecksAutomaticallyChange: { _ in })
        model.appUpdate.userDidStartCheck()
        model.appUpdate.didFindNothing()
        func section() -> some View { SettingsForm { UpdateSection(appUpdate: model.appUpdate, canInstall: true, currentVersion: "0.1.0") }.frame(width: 560) }
        try saveSnapshot("update-section-up-to-date", section())
        model.appUpdate.didBecomeReady(version: "0.2.0") {}
        try saveSnapshot("update-section-ready", section())
        try saveSnapshot("panel-update-ready", MenuBarPanelView(model: model, openSettings: {}, openApprovalSettings: {}).frame(width: LayoutMetrics.panelWidth).environment(\.controlActiveState, .key))
    }

    @Test func automaticCheckSettingIsPassedOnOnlyWhenItChanges() {
        var changes: [Bool] = []
        appUpdate.connect(checksAutomatically: true, checkForUpdates: {}, onChecksAutomaticallyChange: { changes.append($0) })
        appUpdate.checksAutomatically = true
        appUpdate.checksAutomatically = false
        #expect(changes == [false])
    }
}

@MainActor
struct RelaunchTests {
    private let helper = FakeHelperConnection()
    private let folder = makeTemporaryTestFolder()

    private func launch(at now: Date) -> AppModel {
        AppModel(settingsFileStore: SettingsFileStore(url: folder.appending(path: "settings.json")), helper: helper, now: { now })
    }

    private func finishPendingTasks() async { for _ in 0..<20 { await Task.yield() } }

    @Test(arguments: [(minutesUntilRelaunch: 1.0, resumes: true), (11.0, false)])
    func whatWasOnContinuesAfterAnUpdateButNotMuchLater(minutesUntilRelaunch: Double, resumes: Bool) async throws {
        let start = Date.now
        let model = launch(at: start)
        model.turnOn(for: .minutes(120))
        await finishPendingTasks()
        let endDate = try #require(model.status.keepAwakeReasons.first?.endsAt)
        model.saveStateBeforeRelaunching()

        helper.isAppAttached = false
        helper.status = NonstopStatus()
        helper.sentCommands = []
        let relaunched = launch(at: start + minutesUntilRelaunch * 60)
        relaunched.keepAttachedToHelper()
        await finishPendingTasks()
        #expect(helper.sentCommands == (resumes ? [.turnOff, .turnOn(.untilDate(endDate))] : []))
        #expect(relaunched.shownDuration == (resumes ? .minutes(120) : .indefinite))

        helper.isAppAttached = false
        helper.sentCommands = []
        launch(at: start + 120).keepAttachedToHelper()
        await finishPendingTasks()
        #expect(helper.sentCommands.isEmpty)
    }

    @Test(arguments: [
        (isLidClosed: false, hasExternalDisplay: false, isPowerAdapterConnected: false, canRelaunch: true),
        (true, true, true, true), (true, false, true, false), (true, true, false, false),
    ])
    func updatingWaitsWhileTheMacWouldSleep(isLidClosed: Bool, hasExternalDisplay: Bool, isPowerAdapterConnected: Bool, canRelaunch: Bool) {
        let model = launch(at: .now)
        model.reportExternalDisplay(isConnected: hasExternalDisplay)
        var status = NonstopStatus()
        status.isLidClosed = isLidClosed
        status.isPowerAdapterConnected = isPowerAdapterConnected
        helper.onStatusChange(status)
        #expect(model.staysAwakeWhileRelaunching == canRelaunch)
    }
}
