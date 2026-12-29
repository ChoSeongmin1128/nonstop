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

    private struct Progress {
        var restoreNumber = 0
        // 저장한 값을 한 번 보낸 뒤에 달라진 밝기는 사용자가 바꾼 것일 수 있음
        var monitorsSentSavedBrightness: Set<String> = []
        var monitorsNotComingBack: Set<String> = []
    }

    private let file: BrightnessFile
    private let backlights: ConnectedBacklights
    private let timing: RestoreTiming
    private let log: TroubleshootingLog
    private let progress = OSAllocatedUnfairLock(initialState: Progress())
    private var latestWork: Task<Void, Never>?
    private var isDarkeningWanted = false

    init(file: BrightnessFile = BrightnessFile(), backlights: ConnectedBacklights = ConnectedBacklights(), timing: RestoreTiming = RestoreTiming(), log: TroubleshootingLog = .shared) {
        self.file = file
        self.backlights = backlights
        self.timing = timing
        self.log = log
    }

    // 되돌리는 중이면 끝난 뒤에 낮춤. 켜지는 중인 모니터를 다시 끄면 켜지지 않거나 엉뚱한 밝기를 저장할 수 있음
    func darken(_ darkening: UnusedScreenSettings.Darkening) {
        isDarkeningWanted = true
        let restoreNumber = progress.withLock(\.restoreNumber)
        addWork { [self] in await lowerBacklights(darkening) { [progress] in progress.withLock(\.restoreNumber) == restoreNumber } }
    }

    func restore() {
        isDarkeningWanted = false
        let restoreNumber = endEarlierRestore()
        addWork { [self] in await raiseBacklightsUntilTheyStay { [progress] in progress.withLock(\.restoreNumber) == restoreNumber } }
    }

    // 껐던 모니터의 값은 끝까지 확인하지 못했으면 남겨 두고 다음에 열 때 이어서 되돌림
    func waitUntilFinished() async {
        endEarlierRestore()
        await latestWork?.value
        await forgetMonitorsThatWereOnlyDimmed()
        let left = file.load()
        if !left.isEmpty { log.note(.monitor, "다음에 이어서 되돌릴 값을 남김: \(left.logText)") }
    }

    @discardableResult
    private func endEarlierRestore() -> Int {
        progress.withLock {
            $0.restoreNumber += 1
            return $0.restoreNumber
        }
    }

    private func addWork(_ work: @escaping @Sendable () async -> Void) {
        latestWork = Task.detached { [latestWork] in
            await latestWork?.value
            await work()
        }
    }

    private nonisolated func lowerBacklights(_ darkening: UnusedScreenSettings.Darkening, isStillWanted: @Sendable () -> Bool) async {
        guard isStillWanted() else { return log.note(.monitor, "낮추기 전에 되돌리게 되어 낮추지 않음") }
        progress.withLock { $0.monitorsSentSavedBrightness = [] }
        var brightness = file.load()
        if let display = backlights.litBuiltInDisplay(), let level = BuiltInDisplay.level(of: display), level > 0 {
            brightness.builtInDisplay = brightness.builtInDisplay ?? level
            guard file.save(brightness) else { return log.note(.monitor, "밝기를 저장하지 못해 낮추지 않음") }
            BuiltInDisplay.setLevel(0, of: display)
        }
        for monitor in backlights.externalMonitors() {
            if progress.withLock(\.monitorsNotComingBack).contains(monitor.id) {
                log.note(.monitor, "\(monitor.logName) 앞서 되돌아오지 않아 건드리지 않음")
                continue
            }
            guard let value = await monitor.value(of: .brightness) else {
                log.note(.monitor, "\(monitor.logName) 밝기를 읽지 못해 낮추지 않음")
                continue
            }
            // 전원을 읽을 수 없는 모니터는 끄기 명령도 받지 않는 것으로 보고 밝기를 낮춤
            let turnsOff = if darkening == .monitorOff { await monitor.value(of: .power) != nil } else { false }
            guard isStillWanted() else { return log.note(.monitor, "낮추는 중에 되돌리게 되어 멈춤") }
            let savedEarlier = brightness.externalMonitors[monitor.id]
            brightness.externalMonitors[monitor.id] = savedEarlier ?? value
            brightness.turnedOffMonitors = brightness.turnedOffMonitors ?? []
            if turnsOff { brightness.turnedOffMonitors?.insert(monitor.id) }
            guard file.save(brightness) else { return log.note(.monitor, "밝기를 저장하지 못해 낮추지 않음") }
            if turnsOff {
                // 끄면 불도 꺼지므로 밝기는 건드리지 않음. 0으로 낮춘 밝기는 다시 켜진 뒤에도 남을 수 있음
                monitor.turnOff()
                log.note(.monitor, "\(monitor.logName)에 끄기 명령을 보냄")
            } else if await !monitor.setValue(0, of: .brightness) {
                log.note(.monitor, "\(monitor.logName) 밝기가 낮아진 것을 확인하지 못함")
            }
            log.note(.monitor, "\(monitor.logName) 어둡게 함. 그 전 밝기 \(value), 되돌릴 값 \(savedEarlier ?? value)\(savedEarlier == nil ? "" : "(전에 저장한 값)")")
        }
    }

    private nonisolated func raiseBacklightsUntilTheyStay(isStillWanted: @Sendable () -> Bool) async {
        raiseBuiltInBacklight()
        var numberOfRightChecks: [String: Int] = [:]
        for attempt in 1...timing.numberOfAttempts {
            let isRight = await raiseExternalBacklights(attempt: attempt)
            await restoreColorsLeftBlack()
            numberOfRightChecks = Dictionary(uniqueKeysWithValues: isRight.map { id, isRight in (id, isRight ? numberOfRightChecks[id, default: 0] + 1 : 0) })
            let settledMonitors = Set(numberOfRightChecks.filter { $0.value >= timing.numberOfRightChecksInARow }.keys)
            forget(settledMonitors)
            if settledMonitors.count == isRight.count {
                if !isRight.isEmpty { log.note(.monitor, "되돌리기를 끝냄(\(attempt)번째). \(await backlights.currentLogText())") }
                return
            }
            try? await Task.sleep(for: timing.pauseBetweenAttempts)
            guard isStillWanted() else { return log.note(.monitor, "되돌리기를 다 확인하기 전에 멈춤(\(attempt)번째)") }
        }
        let monitorsNotComingBack = Set(numberOfRightChecks.keys)
        progress.withLock { $0.monitorsNotComingBack.formUnion(monitorsNotComingBack) }
        log.note(.monitor, "되돌아오지 않음. \(await backlights.currentLogText())")
    }

    private nonisolated func raiseBuiltInBacklight() {
        var brightness = file.load()
        guard let level = brightness.builtInDisplay, let display = backlights.litBuiltInDisplay() else { return }
        BuiltInDisplay.setLevel(level, of: display)
        brightness.builtInDisplay = nil
        file.save(brightness)
    }

    // 돌려주는 값은 저장한 밝기가 있는 모니터마다 이미 맞았는지임. 같은 모델 두 대는 구분되지 않을 수 있어 모두 맞아야 맞은 것으로 봄
    private nonisolated func raiseExternalBacklights(attempt: Int) async -> [String: Bool] {
        let brightness = file.load()
        var isRightByMonitor: [String: Bool] = [:]
        for monitor in backlights.externalMonitors() {
            guard let savedValue = brightness.externalMonitors[monitor.id] else { continue }
            let wasTurnedOff = brightness.wasTurnedOff(monitor.id)
            let powerBefore = attempt == 1 && wasTurnedOff ? await monitor.value(of: .power) : nil
            // 켜졌다고 답하면서 켜지지 않았을 수 있으므로 답과 상관없이 보냄
            let isOn = wasTurnedOff ? await monitor.setValue(ExternalMonitor.PowerValue.on, of: .power) : true
            let value = await monitor.value(of: .brightness)
            let mayBeChosenByUser = !wasTurnedOff && progress.withLock(\.monitorsSentSavedBrightness).contains(monitor.id) && value ?? 0 > 0
            let isBrightnessRight = value == savedValue || mayBeChosenByUser
            let isRestored = if isBrightnessRight { true } else { await monitor.setValue(savedValue, of: .brightness) }
            if isRestored { progress.withLock { [id = monitor.id] in _ = $0.monitorsSentSavedBrightness.insert(id) } }
            isRightByMonitor[monitor.id] = isOn && isBrightnessRight && isRightByMonitor[monitor.id] ?? true
            // 맞는 동안에는 되풀이해 적지 않음
            if attempt == 1 || !isBrightnessRight || !isOn {
                log.note(.monitor, "\(monitor.logName) 되돌리기 \(attempt)번째. 밝기 \(value.logText), 되돌릴 값 \(savedValue)\(isRestored ? "" : "(확인하지 못함)"). 화면 \(backlights.displayLogText())")
                if wasTurnedOff { log.note(.monitor, "\(monitor.logName) 켜기 명령을 보냄. 전원 \(attempt == 1 ? "\(powerBefore.logText) -> " : "")\(isOn ? "1" : "확인하지 못함")") }
            }
        }
        return isRightByMonitor
    }

    // 다시 어둡게 하는 것과 겹치지 않게 메인에서 확인하고 되돌림
    private func restoreColorsLeftBlack() {
        guard !isDarkeningWanted, backlights.hasBlackDisplay() else { return }
        log.note(.screen, "색이 아직 검어서 다시 되돌림. 화면 \(backlights.displayLogText())")
        backlights.restoreColors()
    }

    private nonisolated func forget(_ monitorIDs: Set<String>) {
        guard !monitorIDs.isEmpty else { return }
        progress.withLock { $0.monitorsNotComingBack.subtract(monitorIDs) }
        var brightness = file.load()
        monitorIDs.forEach { brightness.forget($0) }
        file.save(brightness)
    }

    private nonisolated func forgetMonitorsThatWereOnlyDimmed() async {
        let brightness = file.load()
        guard !brightness.isEmpty else { return }
        var stillDark: Set<String> = [], restored: Set<String> = []
        for monitor in backlights.externalMonitors() where !brightness.wasTurnedOff(monitor.id) {
            guard let savedValue = brightness.externalMonitors[monitor.id] else { continue }
            if let value = await monitor.value(of: .brightness), value > 0 || savedValue == 0 { restored.insert(monitor.id) } else { stillDark.insert(monitor.id) }
        }
        forget(restored.subtracting(stillDark))
    }
}
