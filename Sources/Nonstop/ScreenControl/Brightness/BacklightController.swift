import NonstopCore
import os

// 모니터 명령은 느리고 순서가 중요하므로, 요청한 순서대로 한 번에 하나씩 뒤에서 함
@MainActor
final class BacklightController {
    struct RestoreTiming {
        // 방금 켜진 모니터는 명령을 놓치거나, 맞다고 답한 뒤에 다른 밝기로 돌아갈 수 있음. 잇달아 맞을 때까지 다시 보냄
        var numberOfAttempts = 10
        var numberOfRightChecksInARow = 5
        var pauseBetweenAttempts = Duration.seconds(2)
    }

    private enum RestoreState { case nothingToRestore, alreadyRight, changed }

    private nonisolated static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "BacklightController")

    private let file: BrightnessFile
    private let backlights: ConnectedBacklights
    private let timing: RestoreTiming
    private var latestWork: Task<Void, Never>?
    private let latestRestoreNumber = OSAllocatedUnfairLock(initialState: 0)

    init(file: BrightnessFile = BrightnessFile(), backlights: ConnectedBacklights = ConnectedBacklights(), timing: RestoreTiming = RestoreTiming()) {
        self.file = file
        self.backlights = backlights
        self.timing = timing
    }

    // 되돌리는 중이면 끝난 뒤에 낮춤. 켜지는 중인 모니터를 다시 끄면 켜지지 않거나 엉뚱한 밝기를 저장할 수 있음
    func darken(_ darkening: UnusedScreenSettings.Darkening) {
        let restoreNumber = latestRestoreNumber.withLock { $0 }
        addWork { [file, backlights, latestRestoreNumber] in
            guard latestRestoreNumber.withLock({ $0 }) == restoreNumber else { return }
            await Self.lowerBacklights(darkening, of: backlights, savingTo: file)
        }
    }

    func restore() {
        let restoreNumber = endEarlierRestore()
        addWork { [file, backlights, timing, latestRestoreNumber] in
            var numberOfRightChecks = 0
            for _ in 1...timing.numberOfAttempts {
                switch await Self.raiseBacklights(of: backlights, savedIn: file) {
                case .nothingToRestore: return
                case .alreadyRight: numberOfRightChecks += 1
                case .changed: numberOfRightChecks = 0
                }
                if numberOfRightChecks == timing.numberOfRightChecksInARow { return await Self.forgetConnectedMonitors(of: backlights, savedIn: file) }
                try? await Task.sleep(for: timing.pauseBetweenAttempts)
                if latestRestoreNumber.withLock({ $0 }) != restoreNumber { return }
            }
            Self.logger.error("모니터의 밝기가 되돌아오지 않음")
        }
    }

    // 껐던 모니터의 값은 끝까지 확인하지 못했으면 남겨 두고 다음에 열 때 이어서 되돌림
    func waitUntilFinished() async {
        endEarlierRestore()
        await latestWork?.value
        await Self.forgetMonitorsThatWereOnlyDimmed(of: backlights, savedIn: file)
    }

    @discardableResult
    private func endEarlierRestore() -> Int {
        latestRestoreNumber.withLock {
            $0 += 1
            return $0
        }
    }

    private func addWork(_ work: @escaping @Sendable () async -> Void) {
        latestWork = Task.detached { [latestWork] in
            await latestWork?.value
            await work()
        }
    }

    private nonisolated static func lowerBacklights(_ darkening: UnusedScreenSettings.Darkening, of backlights: ConnectedBacklights, savingTo file: BrightnessFile) async {
        var brightness = file.load()
        var turnedOffMonitors = brightness.turnedOffMonitors ?? []
        if let display = backlights.litBuiltInDisplay(), let level = BuiltInDisplay.level(of: display), level > 0 {
            brightness.builtInDisplay = brightness.builtInDisplay ?? level
            guard file.save(brightness) else { return logger.error("밝기를 저장하지 못해 낮추지 않음") }
            BuiltInDisplay.setLevel(0, of: display)
        }
        for monitor in backlights.externalMonitors() {
            guard let value = await monitor.value(of: .brightness) else { continue }
            brightness.externalMonitors[monitor.id] = brightness.externalMonitors[monitor.id] ?? value
            if darkening == .monitorOff { turnedOffMonitors.insert(monitor.id) }
            brightness.turnedOffMonitors = turnedOffMonitors
            guard file.save(brightness) else { return logger.error("밝기를 저장하지 못해 낮추지 않음") }
            await monitor.setValue(0, of: .brightness)
            if darkening == .monitorOff { monitor.turnOff() }
        }
    }

    private nonisolated static func raiseBacklights(of backlights: ConnectedBacklights, savedIn file: BrightnessFile) async -> RestoreState {
        var brightness = file.load()
        if let level = brightness.builtInDisplay, let display = backlights.litBuiltInDisplay() {
            BuiltInDisplay.setLevel(level, of: display)
            brightness.builtInDisplay = nil
            file.save(brightness)
        }
        var state = RestoreState.nothingToRestore
        for monitor in backlights.externalMonitors() {
            guard let value = brightness.externalMonitors[monitor.id] else { continue }
            if state == .nothingToRestore { state = .alreadyRight }
            let wasTurnedOff = brightness.wasTurnedOff(monitor.id)
            // 켜졌다고 답하면서 켜지지 않았을 수 있으므로 답과 상관없이 보냄
            if wasTurnedOff, await !monitor.setValue(ExternalMonitor.PowerValue.on, of: .power) { state = .changed }
            let current = await monitor.value(of: .brightness)
            // 끄지 않은 모니터의 밝기를 사용자가 막 바꿨으면 그대로 둠
            let isRight = wasTurnedOff ? current == value : current.map { $0 > 0 || value == 0 } == true
            if !isRight {
                state = .changed
                await monitor.setValue(value, of: .brightness)
            }
        }
        return state
    }

    // 뽑아 둔 모니터의 값은 다시 연결할 때를 위해 남김
    private nonisolated static func forgetConnectedMonitors(of backlights: ConnectedBacklights, savedIn file: BrightnessFile) async {
        var brightness = file.load()
        for monitor in backlights.externalMonitors() { brightness.forget(monitor.id) }
        file.save(brightness)
    }

    private nonisolated static func forgetMonitorsThatWereOnlyDimmed(of backlights: ConnectedBacklights, savedIn file: BrightnessFile) async {
        var brightness = file.load()
        guard !brightness.isEmpty else { return }
        var stillDark: Set<String> = [], restored: Set<String> = []
        for monitor in backlights.externalMonitors() where brightness.externalMonitors[monitor.id] != nil && !brightness.wasTurnedOff(monitor.id) {
            if let value = await monitor.value(of: .brightness), value > 0 || brightness.externalMonitors[monitor.id] == 0 { restored.insert(monitor.id) } else { stillDark.insert(monitor.id) }
        }
        for id in restored.subtracting(stillDark) { brightness.forget(id) }
        file.save(brightness)
    }
}
