import NonstopCore
import os

// 모니터 명령은 느리고 순서가 중요하므로, 요청한 순서대로 한 번에 하나씩 뒤에서 함
@MainActor
final class BacklightController {
    // 방금 깨어난 모니터는 몇 초 동안 명령을 놓칠 수 있음
    private nonisolated static let numberOfRestoreAttempts = 5
    private nonisolated static let pauseBetweenRestoreAttempts = Duration.seconds(2)
    private nonisolated static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "BacklightController")

    private let file: BrightnessFile
    private var latestWork: Task<Void, Never>?
    private let latestRequestNumber = OSAllocatedUnfairLock(initialState: 0)

    init(file: BrightnessFile = BrightnessFile()) { self.file = file }

    func darken(_ darkening: UnusedScreenSettings.Darkening) {
        endRetries()
        addWork { [file] in await Self.lowerBacklights(darkening, savingTo: file) }
    }

    func restore() {
        let requestNumber = endRetries()
        addWork { [file, latestRequestNumber] in
            for attempt in 1...Self.numberOfRestoreAttempts {
                if await Self.raiseBacklights(savedIn: file) || attempt == Self.numberOfRestoreAttempts { return }
                try? await Task.sleep(for: Self.pauseBetweenRestoreAttempts)
                if latestRequestNumber.withLock({ $0 }) != requestNumber { return }
            }
        }
    }

    func waitUntilFinished() async {
        endRetries()
        await latestWork?.value
    }

    @discardableResult
    private func endRetries() -> Int {
        latestRequestNumber.withLock {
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

    private nonisolated static func lowerBacklights(_ darkening: UnusedScreenSettings.Darkening, savingTo file: BrightnessFile) async {
        var brightness = file.load()
        var turnedOffMonitors = brightness.turnedOffMonitors ?? []
        if let display = BuiltInDisplay.litDisplay, let level = BuiltInDisplay.level(of: display), level > 0 {
            brightness.builtInDisplay = brightness.builtInDisplay ?? level
            guard file.save(brightness) else { return logger.error("밝기를 저장하지 못해 낮추지 않음") }
            BuiltInDisplay.setLevel(0, of: display)
        }
        for monitor in ExternalMonitor.connectedMonitors() {
            guard let value = await monitor.value(of: .brightness) else { continue }
            brightness.externalMonitors[monitor.id] = brightness.externalMonitors[monitor.id] ?? value
            if darkening == .monitorOff { turnedOffMonitors.insert(monitor.id) }
            brightness.turnedOffMonitors = turnedOffMonitors
            guard file.save(brightness) else { return logger.error("밝기를 저장하지 못해 낮추지 않음") }
            await monitor.setValue(0, of: .brightness)
            if darkening == .monitorOff { monitor.turnOff() }
        }
    }

    // 돌려주는 값은 연결된 모니터를 모두 되돌렸는지임
    private nonisolated static func raiseBacklights(savedIn file: BrightnessFile) async -> Bool {
        var brightness = file.load()
        guard !brightness.isEmpty else { return true }
        if let level = brightness.builtInDisplay, let display = BuiltInDisplay.litDisplay {
            BuiltInDisplay.setLevel(level, of: display)
            brightness.builtInDisplay = nil
        }
        // 같은 모델 두 대는 구분되지 않을 수 있어, 모두 되돌린 뒤에 값을 지움
        var restoredMonitors: Set<String> = [], failedMonitors: Set<String> = []
        for monitor in ExternalMonitor.connectedMonitors() {
            guard let value = brightness.externalMonitors[monitor.id] else { continue }
            let wasTurnedOff = brightness.turnedOffMonitors?.contains(monitor.id) ?? true
            var isRestored = true
            if wasTurnedOff { isRestored = await monitor.setValue(ExternalMonitor.PowerValue.on, of: .power) }
            isRestored = await monitor.setValue(value, of: .brightness) && isRestored
            if isRestored { restoredMonitors.insert(monitor.id) } else { failedMonitors.insert(monitor.id) }
        }
        if !failedMonitors.isEmpty { logger.error("되돌리지 못한 모니터 \(failedMonitors.count)대") }
        for id in restoredMonitors.subtracting(failedMonitors) {
            brightness.externalMonitors[id] = nil
            brightness.turnedOffMonitors?.remove(id)
        }
        // 뽑아 둔 모니터의 값은 다시 연결할 때를 위해 남김
        file.save(brightness)
        return failedMonitors.isEmpty
    }
}
