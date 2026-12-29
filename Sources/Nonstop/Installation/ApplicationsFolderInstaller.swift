import AppKit
import NonstopCore

// DMG 안에서 바로 연 앱을 응용 프로그램 폴더에 복사하고 그 앱을 엶
struct ApplicationsFolderInstaller {
    enum Step: Equatable {
        case showRunningApp(URL), openInstalledApp, offerToMove
    }

    let source: URL
    let destination: URL

    init(source: URL, applicationsFolder: URL = URL(filePath: "/Applications")) {
        self.source = source
        destination = applicationsFolder.appending(path: "Nonstop.app")
    }

    // 이미 켜져 있으면 둘이 함께 실행되지 않게 그것을 보여 줌. 꺼져 있고 설치한 것이 같거나 더 새로우면 묻지 않고 그것을 엶
    func nextStep(runningApp: URL?) -> Step {
        if let runningApp { return .showRunningApp(runningApp) }
        guard let installedBuild = Self.buildNumber(of: destination), let sourceBuild = Self.buildNumber(of: source) else { return .offerToMove }
        return installedBuild >= sourceBuild ? .openInstalledApp : .offerToMove
    }

    func install() throws {
        let files = FileManager.default
        // 복사하다 실패해도 설치된 앱이 남게, 다 복사한 뒤에 바꿈
        let temporaryFolder = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destination, create: true)
        defer { try? files.removeItem(at: temporaryFolder) }
        let copy = temporaryFolder.appending(path: destination.lastPathComponent)
        try files.copyItem(at: source, to: copy)
        Self.removeQuarantine(from: copy)
        if files.fileExists(atPath: destination.path) { try files.trashItem(at: destination, resultingItemURL: nil) }
        try files.moveItem(at: copy, to: destination)
    }

    @MainActor
    static var otherRunningApp: URL? {
        NSRunningApplication.runningApplications(withBundleIdentifier: NonstopBundleIdentifier.app).first { $0 != .current }?.bundleURL
    }

    @MainActor
    static func show(runningApp: URL) async throws {
        _ = try await NSWorkspace.shared.openApplication(at: runningApp, configuration: NSWorkspace.OpenConfiguration())
    }

    @MainActor
    func openInstalledApp() async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = [FirstOpening.showsPanelArgument]
        // 식별자가 같은 이 앱이 아직 실행 중이므로, 없으면 새로 열지 않고 이 앱을 앞으로 가져옴
        configuration.createsNewApplicationInstance = true
        _ = try await NSWorkspace.shared.openApplication(at: destination, configuration: configuration)
    }

    private static func buildNumber(of app: URL) -> Int? {
        guard let information = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")) else { return nil }
        return (information["CFBundleVersion"] as? String).flatMap(Int.init)
    }

    // 이 앱을 열 때 이미 확인을 받았음. 남겨 두면 옮긴 앱을 열 때 한 번 더 묻고 임시 자리에서 실행됨
    private static func removeQuarantine(from app: URL) {
        let contents = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        for url in [app] + contents { removexattr(url.path, "com.apple.quarantine", XATTR_NOFOLLOW) }
    }
}
