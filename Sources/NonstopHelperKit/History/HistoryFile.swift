import NonstopCore
import Foundation
import os

@MainActor
public final class HistoryFile {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "HistoryFile")

    private let url: URL
    private var canOverwriteFile = true
    private(set) lazy var entries = loadEntries()

    public init(url: URL) { self.url = url }

    func add(_ newEntries: [HistoryEntry], keepingLast retention: HistoryRetention?, now: Date) {
        var keptEntries = entries + newEntries
        if let numberOfDays = retention?.numberOfDays {
            let oldestKeptDate = now.addingTimeInterval(-TimeInterval(numberOfDays) * 24 * 60 * 60)
            keptEntries.removeAll { $0.date < oldestKeptDate }
        }
        if keptEntries != entries { replaceEntries(with: keptEntries) }
    }

    func removeAll() { replaceEntries(with: []) }

    private func replaceEntries(with newEntries: [HistoryEntry]) {
        entries = newEntries
        guard canOverwriteFile else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(newEntries).write(to: url, options: .atomic)
        } catch {
            Self.logger.error("기록을 저장하지 못함: \(error.logText, privacy: .public)")
        }
    }

    private func loadEntries() -> [HistoryEntry] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            return try JSONDecoder().decode([HistoryEntry].self, from: Data(contentsOf: url))
        } catch {
            Self.logger.error("기록을 읽지 못함: \(error.logText, privacy: .public)")
            moveUnreadableFileAside()
            return []
        }
    }

    private func moveUnreadableFileAside() {
        let name = url.deletingPathExtension().lastPathComponent
        let asideURL = url.deletingLastPathComponent().appending(path: "\(name)-unreadable-\(UUID().uuidString).json")
        do {
            try FileManager.default.moveItem(at: url, to: asideURL)
        } catch {
            Self.logger.error("읽지 못한 기록을 옮기지 못함: \(error.logText, privacy: .public)")
            canOverwriteFile = false
        }
    }
}
