import NonstopCore
import os

@MainActor
struct SleepDisabledKeeper {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "SleepDisabledKeeper")

    let sleepControl: any SystemSleepControl
    let markFile: TurnedOnByNonstopMarkFile

    var isTurnedOnByNonstop: Bool { markFile.exists }

    func turnOn() -> SleepSettingFailure? {
        guard let isSleepDisabled = sleepControl.isSleepDisabled else { return .couldNotTurnOn }
        // 표시 없이 이미 켜져 있으면 다른 앱이 켠 것이므로 그대로 둠
        if isSleepDisabled { return nil }
        do {
            try markFile.create()
        } catch {
            Self.logger.error("켬 표시를 남기지 못함: \(error)")
            return .couldNotTurnOn
        }
        sleepControl.setSleepDisabled(true)
        if sleepControl.isSleepDisabled == true { return nil }
        _ = restore()
        return .couldNotTurnOn
    }

    func restore() -> SleepSettingFailure? {
        guard markFile.exists else { return nil }
        // 부팅 직후에는 저장된 1이 아직 적용되지 않아 0으로 읽힐 수 있으므로 읽은 값과 관계없이 0을 씀
        sleepControl.setSleepDisabled(false)
        guard sleepControl.isSleepDisabled == false else { return .couldNotRestore }
        do {
            try markFile.remove()
            return nil
        } catch {
            Self.logger.error("켬 표시를 지우지 못함: \(error)")
            return .couldNotRestore
        }
    }
}
