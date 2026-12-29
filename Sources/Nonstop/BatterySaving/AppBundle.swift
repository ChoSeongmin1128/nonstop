import AppKit

struct AppBundle: Hashable, Sendable {
    var identifier: String
    var name: String
    var path: String

    @MainActor var icon: NSImage { NSWorkspace.shared.icon(forFile: path) }
}

extension AppBundle {
    init(path: String) {
        let name = FileManager.default.displayName(atPath: path)
        self.init(identifier: Bundle(path: path)?.bundleIdentifier ?? path, name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name, path: path)
    }

    @MainActor
    init?(installedWithIdentifier identifier: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier) else { return nil }
        self.init(path: url.path)
    }
}
