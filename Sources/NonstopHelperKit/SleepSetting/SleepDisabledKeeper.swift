import NonstopCore
import os

@MainActor
struct SleepDisabledKeeper {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "SleepDisabledKeeper")

    let sleepControl: any SystemSleepControl
    let markFile: TurnedOnByNonstopMarkFile
    // 켜 둔 동안 표시 파일이 지워져도 되돌릴 수 있게 함
    private var hasTurnedOn = false

    init(sleepControl: any SystemSleepControl, markFile: TurnedOnByNonstopMarkFile) {
        self.sleepControl = sleepControl
        self.markFile = markFile
    }

    var isTurnedOnByNonstop: Bool { hasTurnedOn || markFile.exists }

    mutating func turnOn() -> SleepSettingFailure? {
        guard let isSleepDisabled = sleepControl.isSleepDisabled else { return .couldNotTurnOn }
        // 표시 없이 이미 켜져 있으면 다른 앱이 켠 것이므로 그대로 둠
        if isSleepDisabled, !hasTurnedOn || markFile.exists { return nil }
        do {
            try markFile.create()
        } catch {
            Self.logger.error("켬 표시를 남기지 못함: \(error.logText, privacy: .public)")
            return .couldNotTurnOn
        }
        hasTurnedOn = true
        if isSleepDisabled || sleepControl.setSleepDisabled(true) { return nil }
        _ = restore()
        return .couldNotTurnOn
    }

    mutating func restore() -> SleepSettingFailure? {
        guard isTurnedOnByNonstop else { return nil }
        // 부팅 직후에는 저장된 1이 아직 적용되지 않아 0으로 읽힐 수 있으므로 읽은 값과 관계없이 0을 씀
        // 0을 쓰지 못했으면 읽은 값이 0이어도 저장된 1이 나중에 적용될 수 있음
        guard sleepControl.setSleepDisabled(false) else { return .couldNotRestore }
        do {
            if markFile.exists { try markFile.remove() }
            hasTurnedOn = false
            return nil
        } catch {
            Self.logger.error("켬 표시를 지우지 못함: \(error.logText, privacy: .public)")
            return .couldNotRestore
        }
    }
}
