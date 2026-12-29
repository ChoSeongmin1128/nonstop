import Foundation
@testable import Nonstop
import os
import Testing

// 껐다 켠 모니터가 맞다고 답한 뒤에 다른 밝기로 돌아가는 것을 흉내 냄(DELL U2723QE, 2026-12-29)
private final class FakeMonitor: DimmableMonitor, Sendable {
    struct State {
        var brightness = 70
        var isOn = true
        var brightnessAfterWaking: Int?
        var numberOfReadsUntilItChanges = 0
        var ignoresBrightness = false
        var commands: [String] = []
    }

    let id: String
    let state = OSAllocatedUnfairLock(initialState: State())
    var current: State { state.withLock { $0 } }

    init(id: String = "dell") { self.id = id }

    func value(of feature: ExternalMonitor.Feature) async -> Int? {
        state.withLock { state in
            guard feature == .brightness else { return state.isOn ? 1 : 4 }
            defer {
                if state.isOn, let brightness = state.brightnessAfterWaking {
                    if state.numberOfReadsUntilItChanges == 0 {
                        state.brightness = brightness
                        state.brightnessAfterWaking = nil
                    }
                    state.numberOfReadsUntilItChanges -= 1
                }
            }
            return state.brightness
        }
    }

    func setValue(_ value: Int, of feature: ExternalMonitor.Feature) async -> Bool {
        state.withLock { state in
            if feature == .brightness { if !state.ignoresBrightness { state.brightness = value } } else { state.isOn = value == ExternalMonitor.PowerValue.on }
            state.commands.append(feature == .brightness ? "밝기 \(value)" : "켬")
            return feature == .power || state.brightness == value
        }
    }

    func turnOff() {
        state.withLock {
            $0.isOn = false
            $0.commands.append("끔")
        }
    }
}

@MainActor
struct BacklightControllerTests {
    private let monitor = FakeMonitor()
    private let isBlack = OSAllocatedUnfairLock(initialState: false)
    private let file = BrightnessFile(url: makeTemporaryTestFolder().appending(path: "brightness.json"))

    private func makeController(log: TroubleshootingLog = TroubleshootingLog(), monitors: (@Sendable () -> [any DimmableMonitor])? = nil) -> BacklightController {
        let monitor = monitor, isBlack = isBlack
        return BacklightController(
            file: file,
            backlights: ConnectedBacklights(
                litBuiltInDisplay: { nil }, externalMonitors: monitors ?? { [monitor] }, hasBlackDisplay: { isBlack.withLock { $0 } },
                restoreColors: { isBlack.withLock { $0 = false } }, displayLogText: { "감마 \(isBlack.withLock { $0 } ? 0 : 1)" }
            ),
            timing: BacklightController.RestoreTiming(pauseBetweenAttempts: .milliseconds(1)), log: log
        )
    }

    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<2000 where !condition() { try await Task.sleep(for: .milliseconds(1)) }
        #expect(condition())
    }

    @Test(arguments: [0, 75]) func brightnessThatChangesAfterTheMonitorWakesIsRestoredAgain(brightnessAfterWaking: Int) async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        monitor.state.withLock {
            $0.brightnessAfterWaking = brightnessAfterWaking
            $0.numberOfReadsUntilItChanges = 2
        }
        controller.restore()
        try await waitUntil { file.load().isEmpty }
        #expect(monitor.current.brightness == 70)
        #expect(monitor.current.isOn)
    }

    @Test func monitorIsNotTurnedOffAgainWhileItIsWaking() async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        controller.restore()
        controller.darken(.monitorOff)
        try await waitUntil { monitor.current.commands.last == "끔" && monitor.current.commands.count > 3 }
        // 끈 것 사이에 켜기 명령이 다섯 번 넘게 있으면 끝까지 확인한 것임
        let commands = monitor.current.commands
        #expect(commands.filter { $0 == "끔" }.count == 2)
        #expect(commands.filter { $0 == "켬" }.count >= 5)
        #expect(file.load().externalMonitors == ["dell": 70])
    }

    @Test func darkeningIsSkippedWhenTheMacIsUsedBeforeItStarts() async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        controller.restore()
        controller.darken(.monitorOff)
        controller.restore()
        try await waitUntil { file.load().isEmpty && monitor.current.isOn }
        await controller.waitUntilFinished()
        #expect(monitor.current.isOn)
        #expect(monitor.current.brightness == 70)
    }

    @Test func quittingBeforeTheMonitorSettlesLeavesTheBrightnessForTheNextLaunch() async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        controller.restore()
        await controller.waitUntilFinished()
        #expect(monitor.current.isOn)
        #expect(file.load().externalMonitors == ["dell": 70])
        // 종료한 뒤에 모니터가 0으로 돌아감
        monitor.state.withLock { $0.brightness = 0 }
        makeController().restore()
        try await waitUntil { file.load().isEmpty }
        #expect(monitor.current.brightness == 70)
    }

    @Test func quittingWithABlackScreenLeavesNothingBehind() async throws {
        let controller = makeController()
        controller.darken(.black)
        try await waitUntil { monitor.current.brightness == 0 }
        controller.restore()
        await controller.waitUntilFinished()
        #expect(monitor.current.brightness == 70)
        #expect(file.load().isEmpty)
    }

    @Test func brightnessChosenByTheUserRightAfterABlackScreenIsKept() async throws {
        let controller = makeController()
        controller.darken(.black)
        try await waitUntil { monitor.current.brightness == 0 }
        controller.restore()
        try await waitUntil { monitor.current.brightness == 70 }
        monitor.state.withLock { $0.brightness = 40 }
        try await waitUntil { file.load().isEmpty }
        #expect(monitor.current.brightness == 40)
    }

    @Test func savedBrightnessIsSentAfterABlackScreenEvenIfTheMonitorAnswersAnotherOne() async throws {
        let controller = makeController()
        controller.darken(.black)
        try await waitUntil { monitor.current.brightness == 0 }
        monitor.state.withLock { $0.brightness = 75 }
        controller.restore()
        try await waitUntil { file.load().isEmpty }
        #expect(monitor.current.brightness == 70)
    }

    @Test func turningOffLeavesTheBrightnessAlone() async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        #expect(monitor.current.commands == ["끔"])
        #expect(file.load().externalMonitors == ["dell": 70])
    }

    @Test func brightnessOfAMonitorConnectedWhileAnotherIsRestoredIsKept() async throws {
        let monitor = monitor, other = FakeMonitor(id: "other"), isOtherConnected = OSAllocatedUnfairLock(initialState: false)
        file.save(BrightnessBeforeDarkening(externalMonitors: ["dell": 70, "other": 50], turnedOffMonitors: ["dell", "other"]))
        other.state.withLock { $0.ignoresBrightness = true }
        // 다섯 번째로 확인할 때 연결됨
        let controller = makeController { isOtherConnected.withLock { $0 } ? [monitor, other] : [monitor] }
        controller.restore()
        try await waitUntil { monitor.current.commands.count >= 4 }
        isOtherConnected.withLock { $0 = true }
        try await waitUntil { file.load().externalMonitors["dell"] == nil }
        #expect(file.load().externalMonitors == ["other": 50])
    }

    @Test func monitorThatDoesNotComeBackIsNotTurnedOffAgain() async throws {
        let controller = makeController()
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        monitor.state.withLock {
            $0.brightness = 0
            $0.ignoresBrightness = true
        }
        controller.restore()
        controller.darken(.monitorOff)
        await controller.waitUntilFinished()
        controller.darken(.monitorOff)
        controller.restore()
        await controller.waitUntilFinished()
        #expect(monitor.current.commands.filter { $0 == "끔" }.count == 1)
        #expect(file.load().externalMonitors == ["dell": 70])
    }

    @Test func colorsLeftBlackAreRestoredAgainUnlessTheScreenIsDarkenedAgain() async throws {
        let controller = makeController()
        controller.darken(.black)
        try await waitUntil { monitor.current.brightness == 0 }
        isBlack.withLock { $0 = true }
        controller.restore()
        try await waitUntil { file.load().isEmpty }
        #expect(!isBlack.withLock { $0 })
        controller.darken(.black)
        try await waitUntil { monitor.current.brightness == 0 }
        controller.restore()
        isBlack.withLock { $0 = true }
        controller.darken(.black)
        try await waitUntil { file.load().externalMonitors == ["dell": 70] && monitor.current.commands.last == "밝기 0" }
        #expect(isBlack.withLock { $0 })
    }

    // 2026-12-29 20:31처럼 화면이 보이지 않을 때, 기록만 보고 밝기 때문인지 색 때문인지 가를 수 있어야 함
    @Test(arguments: [(brightnessAfterWaking: 0, isLeftBlack: false), (70, true)]) func logTellsWhyTheScreenCannotBeSeen(brightnessAfterWaking: Int, isLeftBlack: Bool) async throws {
        let folder = makeTemporaryTestFolder(), log = TroubleshootingLog()
        log.startWriting(to: folder, keepingDays: nil)
        let controller = makeController(log: log)
        controller.darken(.monitorOff)
        try await waitUntil { !monitor.current.isOn }
        isBlack.withLock { $0 = isLeftBlack }
        monitor.state.withLock {
            $0.brightnessAfterWaking = brightnessAfterWaking
            $0.numberOfReadsUntilItChanges = 2
        }
        controller.restore()
        try await waitUntil { file.load().isEmpty }
        await controller.waitUntilFinished()
        let name = try #require(FileManager.default.contentsOfDirectory(atPath: folder.path).first)
        let text = try String(contentsOf: folder.appending(path: name), encoding: .utf8)
        #expect(text.contains("전원 4 -> 1"))
        #expect(text.contains("밝기 0, 되돌릴 값 70") == !isLeftBlack)
        #expect(text.contains("색이 아직 검어서 다시 되돌림. 화면 감마 0") == isLeftBlack)
        #expect(text.contains(/되돌리기를 끝냄.*밝기 70 전원 1, 화면 감마 1/))
    }
}
