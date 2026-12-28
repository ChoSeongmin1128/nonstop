import Foundation

public struct HelperExecutable {
    private let url: URL
    private let fileNumberAtLaunch: Int?

    public init(url: URL) {
        self.url = url
        fileNumberAtLaunch = Self.fileNumber(of: url)
    }

    public var isReplaced: Bool { Self.fileNumber(of: url) != fileNumberAtLaunch }

    private static func fileNumber(of url: URL) -> Int? {
        try? FileManager.default.attributesOfItem(atPath: url.path)[.systemFileNumber] as? Int
    }
}
