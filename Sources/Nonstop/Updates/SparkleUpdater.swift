import NonstopCore
import Sparkle
import os

// Sparkle의 창을 띄우지 않고, 찾은 버전을 바로 받아 둔 뒤 설치만 사용자가 누를 때까지 미룸
@MainActor
final class SparkleUpdater: NSObject {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "SparkleUpdater")

    private let appUpdate: AppUpdate
    private let willRelaunch: () -> Void
    private var versionBeingDownloaded = ""
    private var updater: SPUUpdater?

    init(appUpdate: AppUpdate, willRelaunch: @escaping () -> Void) {
        self.appUpdate = appUpdate
        self.willRelaunch = willRelaunch
    }

    func start(for bundle: Bundle = .main) {
        guard bundle.object(forInfoDictionaryKey: "SUPublicEDKey") != nil else { return }
        let updater = SPUUpdater(hostBundle: bundle, applicationBundle: bundle, userDriver: self, delegate: self)
        do { try updater.start() } catch { return Self.logger.error("업데이트를 시작하지 못함: \(error)") }
        self.updater = updater
        appUpdate.connect(
            checksAutomatically: updater.automaticallyChecksForUpdates,
            checkForUpdates: { updater.checkForUpdates() },
            onChecksAutomaticallyChange: { updater.automaticallyChecksForUpdates = $0 }
        )
    }
}

extension SparkleUpdater: @MainActor SPUUpdaterDelegate {
    func updaterWillRelaunchApplication(_ updater: SPUUpdater) { willRelaunch() }
}

extension SparkleUpdater: @MainActor SPUUserDriver {
    // Info.plist의 SUEnableAutomaticChecks로 정하므로 묻지 않음
    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) { appUpdate.userDidStartCheck() }

    func showUpdateFound(with appcastItem: SUAppcastItem, state: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        versionBeingDownloaded = appcastItem.displayVersionString
        if appcastItem.isInformationOnlyUpdate {
            reply(.dismiss)
        } else if state.stage == .installing {
            // 지난번에 받아 둔 것. 여기서 답하면 바로 설치됨
            showReady(toInstallAndRelaunch: reply)
        } else {
            appUpdate.didStartDownloading(version: versionBeingDownloaded)
            reply(.install)
        }
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        appUpdate.didBecomeReady(version: versionBeingDownloaded) { reply(.install) }
    }

    func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        appUpdate.didFindNothing()
        acknowledgement()
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        Self.logger.error("업데이트 실패: \(error)")
        appUpdate.didFail(message: error.localizedDescription)
        acknowledgement()
    }

    func dismissUpdateInstallation() { appUpdate.didEnd() }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) { acknowledgement() }

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {}
    func showDownloadInitiated(cancellation: @escaping () -> Void) {}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {}
    func showDownloadDidReceiveData(ofLength length: UInt64) {}
    func showDownloadDidStartExtractingUpdate() {}
    func showExtractionReceivedProgress(_ progress: Double) {}
    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {}
}
