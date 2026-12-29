import Foundation
import Testing
@testable import Nonstop

struct InstallationTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "nonstop-installation-\(UUID().uuidString)")
    private let applicationsFolders = [URL(filePath: "/Applications"), URL(filePath: "/Users/someone/Applications")]

    @Test(arguments: [
        ("/Volumes/Nonstop/Nonstop.app", true, true, true),
        ("/Volumes/Nonstop/Nonstop.app", true, false, true),
        ("/Users/someone/Downloads/Nonstop.app", false, true, true),
        // 개발할 때 만든 앱은 그 자리에서 엶
        ("/Users/someone/nonstop/.work/build/Nonstop.app", false, false, false),
        ("/Applications/Nonstop.app", false, false, false),
        // 내려받은 표시가 남은 채 옮긴 앱
        ("/Applications/Nonstop.app", false, true, false),
        ("/Users/someone/Applications/Nonstop.app", false, true, false),
        ("/Applications Backup/Nonstop.app", false, true, true)
    ])
    func movesOnlyWhenOpenedOutsideTheApplicationsFolder(path: String, isOnReadOnlyVolume: Bool, isRunFromTemporaryCopy: Bool, shouldMove: Bool) {
        let location = RunningAppLocation(originalURL: URL(filePath: path), isOnReadOnlyVolume: isOnReadOnlyVolume, isRunFromTemporaryCopy: isRunFromTemporaryCopy)
        #expect(location.shouldMove(applicationsFolders: applicationsFolders) == shouldMove)
    }

    @Test func installsACopyWithoutTheQuarantineMark() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = try makeApp(in: "disk", build: 2)
        let mark = "0083;00000000;Safari;"
        for url in [source, source.appending(path: "Contents/Info.plist")] { #expect(setxattr(url.path, "com.apple.quarantine", mark, mark.utf8.count, 0, 0) == 0) }
        let installer = ApplicationsFolderInstaller(source: source, applicationsFolder: try makeFolder("Applications"))
        #expect(installer.nextStep(runningApp: nil) == .offerToMove)
        try installer.install()
        for url in [installer.destination, installer.destination.appending(path: "Contents/Info.plist")] { #expect(getxattr(url.path, "com.apple.quarantine", nil, 0, 0, 0) == -1) }
        #expect(FileManager.default.fileExists(atPath: source.path))
        #expect(installer.nextStep(runningApp: nil) == .openInstalledApp)
    }

    @Test(arguments: [(1, ApplicationsFolderInstaller.Step.offerToMove), (2, .openInstalledApp), (3, .openInstalledApp)])
    func opensTheInstalledAppUnlessItIsOlder(installedBuild: Int, step: ApplicationsFolderInstaller.Step) throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try makeApp(in: "Applications", build: installedBuild)
        #expect(ApplicationsFolderInstaller(source: try makeApp(in: "disk", build: 2), applicationsFolder: folder.appending(path: "Applications")).nextStep(runningApp: nil) == step)
    }

    @Test(arguments: [1, 2, 3]) func neverRunsTwoAppsTogether(installedBuild: Int) throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let installed = try makeApp(in: "Applications", build: installedBuild)
        let installer = ApplicationsFolderInstaller(source: try makeApp(in: "disk", build: 2), applicationsFolder: folder.appending(path: "Applications"))
        #expect(installer.nextStep(runningApp: installed) == .showRunningApp(installed))
    }

    @Test func keepsTheInstalledAppWhenCopyingFails() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let installed = try makeApp(in: "Applications", build: 1)
        let installer = ApplicationsFolderInstaller(source: folder.appending(path: "disk/Nonstop.app"), applicationsFolder: folder.appending(path: "Applications"))
        #expect(throws: (any Error).self) { try installer.install() }
        #expect(FileManager.default.fileExists(atPath: installed.path))
    }

    @Test func onlyTheFirstOpeningIsFirst() throws {
        let name = "nonstop-first-opening-\(UUID().uuidString)", defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(FirstOpening(defaults: defaults).takeIsFirst())
        #expect(!FirstOpening(defaults: defaults).takeIsFirst())
    }

    @Test func peopleUpdatingFromTheFirstVersionHaveAlreadyOpenedIt() throws {
        let name = "nonstop-first-opening-\(UUID().uuidString)", defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(true, forKey: "SUHasLaunchedBefore")
        #expect(!FirstOpening(defaults: defaults).takeIsFirst())
    }

    private func makeFolder(_ name: String) throws -> URL {
        let url = folder.appending(path: name)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func makeApp(in name: String, build: Int) throws -> URL {
        let app = try makeFolder(name).appending(path: "Nonstop.app")
        try FileManager.default.createDirectory(at: app.appending(path: "Contents"), withIntermediateDirectories: true)
        try (["CFBundleVersion": "\(build)"] as NSDictionary).write(to: app.appending(path: "Contents/Info.plist"))
        return app
    }
}
