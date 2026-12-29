import Foundation
import NonstopCore
import os

// 업데이트하느라 앱이 다시 열려도 켜 둔 것과 고른 시간이 이어지게, 끝나기 전에 적어 두고 다음에 열 때 한 번 읽음
struct StateBeforeRelaunchFile {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "StateBeforeRelaunchFile")

    struct State: Codable, Equatable {
        var date: Date
        var commandsToRequestAgain: [NonstopCommand]
        var selectedDuration: KeepAwakeDuration
    }

    // 설치하지 못하고 끝난 뒤 한참 있다가 연 것이면 이어 가지 않음
    static let longestTimeToRelaunch: TimeInterval = 10 * 60

    let url: URL

    func save(_ state: State) {
        do {
            // 설정을 한 번도 바꾸지 않았으면 폴더가 아직 없음
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: url, options: .atomic)
        } catch {
            Self.logger.error("다시 열기 전 상태를 적지 못함: \(error)")
        }
    }

    func takeRecentState(now: Date) -> State? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        try? FileManager.default.removeItem(at: url)
        guard let state = try? JSONDecoder().decode(State.self, from: data) else { return nil }
        return (0...Self.longestTimeToRelaunch).contains(now.timeIntervalSince(state.date)) ? state : nil
    }
}
