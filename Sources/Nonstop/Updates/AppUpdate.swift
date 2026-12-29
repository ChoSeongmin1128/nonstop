import Observation

// 새 버전을 찾아 받아 두고, 사용자가 누르면 설치하는 과정의 지금 상태
@MainActor
@Observable
final class AppUpdate {
    enum Progress: Equatable {
        case notStarted
        case checking
        case upToDate
        case downloading(version: String)
        case readyToInstall(version: String)
        case installing
        case failed(message: String)
    }

    private(set) var progress = Progress.notStarted
    // 개발용으로 만든 앱처럼 업데이트를 받을 수 없으면 nil임
    private(set) var checkForUpdates: (() -> Void)?
    var checksAutomatically = false { didSet { if checksAutomatically != oldValue { onChecksAutomaticallyChange(checksAutomatically) } } }

    @ObservationIgnored private var onChecksAutomaticallyChange: (Bool) -> Void = { _ in }
    @ObservationIgnored private var install: (() -> Void)?
    @ObservationIgnored private var isCheckedByUser = false

    var versionReadyToInstall: String? { if case .readyToInstall(let version) = progress { version } else { nil } }

    func connect(checksAutomatically: Bool, checkForUpdates: @escaping () -> Void, onChecksAutomaticallyChange: @escaping (Bool) -> Void) {
        self.checksAutomatically = checksAutomatically
        self.checkForUpdates = checkForUpdates
        self.onChecksAutomaticallyChange = onChecksAutomaticallyChange
    }

    func userDidStartCheck() {
        isCheckedByUser = true
        progress = .checking
    }

    func didStartDownloading(version: String) { progress = .downloading(version: version) }

    func didBecomeReady(version: String, install: @escaping () -> Void) {
        self.install = install
        progress = .readyToInstall(version: version)
    }

    func didFindNothing() { finish(.upToDate) }

    func didFail(message: String) { finish(.failed(message: message)) }

    func didEnd() {
        install = nil
        switch progress {
        case .checking, .downloading, .readyToInstall, .installing: progress = .notStarted
        case .notStarted, .upToDate, .failed: break
        }
        isCheckedByUser = false
    }

    func startInstalling() {
        guard let install else { return }
        self.install = nil
        progress = .installing
        install()
    }

    // 저절로 확인한 결과는 새 버전이 있을 때만 알림
    private func finish(_ result: Progress) {
        progress = isCheckedByUser ? result : .notStarted
        isCheckedByUser = false
    }
}
