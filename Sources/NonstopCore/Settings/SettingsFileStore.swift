import Foundation

public struct SettingsFileStore: Sendable {
    public let url: URL

    public init(url: URL = .applicationSupportDirectory.appending(path: "Nonstop/settings.json")) { self.url = url }

    public func load() throws -> NonstopSettings {
        guard FileManager.default.fileExists(atPath: url.path) else { return NonstopSettings() }
        return try JSONDecoder().decode(NonstopSettings.self, from: Data(contentsOf: url))
    }

    public func save(_ settings: NonstopSettings) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(settings).write(to: url, options: .atomic)
    }
}
