import NonstopCore
import Foundation
@testable import NonstopHelperKit

@MainActor
final class HelperFixture {
    let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopHelperTests/\(UUID().uuidString)")
    let powerConditionReader = FakePowerConditionReader()
    let sleepControl = FakeSleepControl()
    let wakeControl = FakeWakeControl()
    let markFile: TurnedOnByNonstopMarkFile
    let historyFile: HistoryFile
    let appSessionID = UUID()
    var now = december2026(28, 18, 0)
    var receivedStatuses: [NonstopStatus] = []
    var isHelperReplaced = false
    private(set) var exitCount = 0
    private(set) lazy var controller = makeController()

    init() {
        markFile = TurnedOnByNonstopMarkFile(url: folder.appending(path: "turned-on-by-nonstop"))
        historyFile = HistoryFile(url: folder.appending(path: "history.json"))
    }

    var events: [HistoryEntry.Event] { controller.history.map(\.event) }

    func makeController() -> KeepAwakeController {
        KeepAwakeController(
            powerConditionReader: powerConditionReader,
            sleepControl: sleepControl,
            wakeControl: wakeControl,
            markFile: markFile,
            historyFile: historyFile,
            lidClosedSleepDelay: .milliseconds(20),
            idleTimeBeforeExit: .milliseconds(40),
            isHelperReplaced: { [weak self] in self?.isHelperReplaced ?? false },
            exitHelper: { [weak self] in self?.exitCount += 1 },
            now: { [weak self] in self?.now ?? .now },
            calendar: { seoul }
        )
    }

    func attachApp(settings: NonstopSettings = NonstopSettings()) {
        controller.attachApp(sessionID: appSessionID, settings: settings) { [weak self] in self?.receivedStatuses.append($0) }
    }

    func changeConditions(_ change: (inout PowerConditions) -> Void) {
        change(&powerConditionReader.conditions)
        controller.updateKeepingAwake()
    }
}

@MainActor
func waitUntil(_ isSatisfied: () -> Bool) async throws {
    let deadline = Date.now + 5
    while !isSatisfied(), Date.now < deadline { try await Task.sleep(for: .milliseconds(5)) }
}
