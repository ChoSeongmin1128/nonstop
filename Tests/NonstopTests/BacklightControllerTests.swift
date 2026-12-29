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
        var commands: [String] = []
    }

    let id = "dell"
    let state = OSAllocatedUnfairLock(initialState: State())
    var current: State { state.withLock { $0 } }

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
            if feature == .brightness { state.brightness = value } else { state.isOn = value == ExternalMonitor.PowerValue.on }
            state.commands.append(feature == .brightness ? "밝기 \(value)" : "켬")
        }
        return true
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
    private let file = BrightnessFile(url: makeTemporaryTestFolder().appending(path: "brightness.json"))

    private func makeController(pause: Duration = .milliseconds(1)) -> BacklightController {
        let monitor = monitor
        return BacklightController(
            file: file, backlights: ConnectedBacklights(litBuiltInDisplay: { nil }, externalMonitors: { [monitor] }),
            timing: BacklightController.RestoreTiming(pauseBetweenAttempts: pause)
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
}
