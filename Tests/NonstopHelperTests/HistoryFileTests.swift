import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

@MainActor
struct HistoryFileTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopHelperTests/\(UUID().uuidString)")
    private var url: URL { folder.appending(path: "history.json") }
    private let now = december2026(28, 18, 0)

    private func entry(daysAgo: Double) -> HistoryEntry { HistoryEntry(date: now.addingTimeInterval(-daysAgo * 24 * 60 * 60), event: .turnedOff(nil)) }

    @Test func entriesAreSavedAndCleared() {
        let entries = [entry(daysAgo: 1), entry(daysAgo: 0)]
        HistoryFile(url: url).add(entries, keepingLast: .days7, now: now)
        let reopenedFile = HistoryFile(url: url)
        #expect(reopenedFile.entries == entries)
        reopenedFile.removeAll()
        #expect(HistoryFile(url: url).entries.isEmpty)
    }

    @Test func entriesOlderThanTheRetentionAreRemoved() {
        let entries = [entry(daysAgo: 31), entry(daysAgo: 8), entry(daysAgo: 6)]
        let file = HistoryFile(url: url)
        file.add(entries, keepingLast: .forever, now: now)
        #expect(file.entries == entries)
        file.add([], keepingLast: .days30, now: now)
        #expect(file.entries == Array(entries.dropFirst()))
        file.add([], keepingLast: .days7, now: now)
        #expect(HistoryFile(url: url).entries == [entries[2]])
    }

    @Test func unreadableFileIsMovedAside() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: url)
        let file = HistoryFile(url: url)
        file.add([entry(daysAgo: 0)], keepingLast: .days30, now: now)
        #expect(HistoryFile(url: url).entries.count == 1)
        let asideName = try #require(try FileManager.default.contentsOfDirectory(atPath: folder.path).first { $0.contains("unreadable") })
        #expect(try Data(contentsOf: folder.appending(path: asideName)) == Data("{".utf8))
    }
}
