import NonstopCore

// 모니터 명령은 느리고 순서가 중요하므로, 요청한 순서대로 한 번에 하나씩 뒤에서 함
@MainActor
final class BacklightController {
    private let file: BrightnessFile
    private var latestWork: Task<Void, Never>?

    init(file: BrightnessFile = BrightnessFile()) { self.file = file }

    func darken(_ darkening: UnusedScreenSettings.Darkening) { addWork { [file] in await Self.lowerBacklights(darkening, savingTo: file) } }

    func restore() { addWork { [file] in await Self.raiseBacklights(savedIn: file) } }

    func waitUntilFinished() async { await latestWork?.value }

    private func addWork(_ work: @escaping @Sendable () async -> Void) {
        latestWork = Task.detached { [latestWork] in
            await latestWork?.value
            await work()
        }
    }

    private nonisolated static func lowerBacklights(_ darkening: UnusedScreenSettings.Darkening, savingTo file: BrightnessFile) async {
        var brightness = file.load()
        if let display = BuiltInDisplay.litDisplay, let level = BuiltInDisplay.level(of: display), level > 0 {
            brightness.builtInDisplay = brightness.builtInDisplay ?? level
            file.save(brightness)
            BuiltInDisplay.setLevel(0, of: display)
        }
        for monitor in ExternalMonitor.connectedMonitors() {
            guard let value = await monitor.value(of: .brightness) else { continue }
            if brightness.externalMonitors[monitor.id] == nil {
                brightness.externalMonitors[monitor.id] = value
                file.save(brightness)
            }
            await monitor.setValue(0, of: .brightness)
            if darkening == .monitorOff { monitor.turnOff() }
        }
    }

    private nonisolated static func raiseBacklights(savedIn file: BrightnessFile) async {
        var brightness = file.load()
        guard !brightness.isEmpty else { return }
        if let level = brightness.builtInDisplay, let display = BuiltInDisplay.litDisplay {
            BuiltInDisplay.setLevel(level, of: display)
            brightness.builtInDisplay = nil
        }
        for monitor in ExternalMonitor.connectedMonitors() {
            guard let value = brightness.externalMonitors[monitor.id] else { continue }
            await monitor.setValue(ExternalMonitor.PowerValue.on, of: .power)
            if await monitor.setValue(value, of: .brightness) { brightness.externalMonitors[monitor.id] = nil }
        }
        // 뽑아 둔 모니터의 값은 다시 연결할 때를 위해 남김
        file.save(brightness)
    }
}
