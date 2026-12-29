import Foundation

public struct SettingsFileStore: Sendable {
    public let url: URL

    public init(url: URL = .applicationSupportDirectory.appending(path: "Nonstop/settings.json")) { self.url = url }

    public func load() throws -> NonstopSettings {
        guard FileManager.default.fileExists(atPath: url.path) else { return NonstopSettings() }
        return try JSONDecoder().decode(NonstopSettings.self, from: Data(contentsOf: url))
    }

    // 읽지 못한 설정도 잃지 않도록 옆에 남기고, 새 설정은 원래 자리에 저장함
    public func setAsideUnreadableFile() {
        let unreadableFileURL = url.deletingLastPathComponent().appending(path: "settings-unreadable.json")
        try? FileManager.default.removeItem(at: unreadableFileURL)
        try? FileManager.default.moveItem(at: url, to: unreadableFileURL)
    }

    public func save(_ settings: NonstopSettings) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(settings).write(to: url, options: .atomic)
    }
}
