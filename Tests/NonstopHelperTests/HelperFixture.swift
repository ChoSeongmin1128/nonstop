import NonstopCore
import Foundation
@testable import NonstopHelperKit

@MainActor
final class HelperFixture {
    // 앞서 돌린 시험이 남긴 폴더는 처음 쓸 때 지움
    private static let testFolder: URL = {
        let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopHelperTests")
        try? FileManager.default.removeItem(at: folder)
        return folder
    }()

    let folder = testFolder.appending(path: UUID().uuidString)
    let powerConditionReader = FakePowerConditionReader()
    let sleepControl = FakeSleepControl()
    let wakeControl = FakeWakeControl()
    let processControl: FakeProcessControl
    let markFile: TurnedOnByNonstopMarkFile
    let historyFile: HistoryFile
    let appSessionID = UUID()
    var now = december2026(28, 18, 0)
    var receivedStatuses: [NonstopStatus] = []
    var isHelperReplaced = false
    private(set) var exitCount = 0
    private(set) lazy var controller = makeController()

    init(processControl: FakeProcessControl = FakeProcessControl()) {
        self.processControl = processControl
        markFile = TurnedOnByNonstopMarkFile(url: folder.appending(path: "turned-on-by-nonstop"))
        historyFile = HistoryFile(url: folder.appending(path: "history.json"))
    }

    var events: [HistoryEntry.Event] { controller.history.map(\.event) }

    func makeController() -> KeepAwakeController {
        KeepAwakeController(
            powerConditionReader: powerConditionReader,
            sleepControl: sleepControl,
            wakeControl: wakeControl,
            slowedProcessControl: processControl,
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

    // 도우미가 갑자기 끝나면 macOS가 새로 띄우고, 새 도우미는 남은 표시를 보고 값부터 되돌림
    func restartHelper() {
        controller = makeController()
        controller.updateKeepingAwake()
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
