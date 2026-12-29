import Foundation

// 앱이 DMG 안에서 열렸는지 알아봄. 내려받은 앱을 옮기지 않고 열면 macOS가 임시 자리에서 실행하므로 원래 자리를 찾아서 봄
struct RunningAppLocation: Equatable {
    var originalURL: URL
    var isOnReadOnlyVolume: Bool
    var isRunFromTemporaryCopy: Bool

    static var current: RunningAppLocation {
        let runningURL = Bundle.main.bundleURL
        let originalURL = PrivateFrameworkFunction.originalLocationOfTemporaryCopy?(runningURL as CFURL, nil)?.takeRetainedValue() as URL? ?? runningURL
        return RunningAppLocation(
            originalURL: originalURL,
            isOnReadOnlyVolume: (try? originalURL.resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly ?? false,
            isRunFromTemporaryCopy: originalURL.standardizedFileURL != runningURL.standardizedFileURL
        )
    }

    func shouldMove(applicationsFolders: [URL] = FileManager.default.urls(for: .applicationDirectory, in: .allDomainsMask)) -> Bool {
        let isInApplicationsFolder = applicationsFolders.contains { originalURL.standardizedFileURL.path.hasPrefix($0.standardizedFileURL.path + "/") }
        return !isInApplicationsFolder && (isOnReadOnlyVolume || isRunFromTemporaryCopy)
    }
}
