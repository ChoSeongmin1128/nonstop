import AppKit
import IOKit.pwr_mgt
import NonstopCore

@MainActor
final class MacScreenControl: ScreenControl {
    // CGEventTypes.h의 kCGAnyInputEventType
    private static let anyInput = CGEventType(rawValue: ~0)!

    private let mouseMonitor = RealMouseMonitor()
    private let backlightController = BacklightController()
    private var keepDisplaysOnAssertion: IOPMAssertionID?

    // 지난번에 되돌리지 못하고 끝난 밝기를 되돌림
    init() { restoreLeftoverBrightness() }

    var hasExternalDisplay: Bool { OnlineDisplays.hasExternalDisplay }

    var timeSinceLastKeyPress: TimeInterval {
        [CGEventType.keyDown, .flagsChanged].map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min()!
    }

    var timeSinceLastInput: TimeInterval { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: Self.anyInput) }

    var areDisplaysAsleep: Bool {
        let displays = OnlineDisplays.all()
        return !displays.isEmpty && displays.allSatisfy { CGDisplayIsAsleep($0) != 0 }
    }

    // CGSession.h에 없는 키이고, 잠기지 않았으면 값이 없음
    var isScreenLocked: Bool { (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool == true }

    var isAnotherAppShowingVideoOrMeeting: Bool { Self.keepDisplaysOnRequestsOfOtherApps().contains(where: \.isForVideoOrMeeting) }

    static func keepDisplaysOnRequestsOfOtherApps() -> [KeepDisplaysOnRequest] {
        var assertionsByProcess: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&assertionsByProcess) == kIOReturnSuccess, let assertions = assertionsByProcess?.takeRetainedValue() as? [Int: [[String: Any]]] else { return [] }
        return assertions.filter { $0.key != Int(getpid()) }.flatMap { pid, assertions in
            assertions.filter { assertion in
                let type = assertion[kIOPMAssertionTypeKey] as? String, level = assertion[kIOPMAssertionLevelKey] as? Int
                return level == kIOPMAssertionLevelOn && [kIOPMAssertPreventUserIdleDisplaySleep, kIOPMAssertionTypeNoDisplaySleep].contains(type)
            }.map { KeepDisplaysOnRequest(executablePath: ProcessSpeed.executablePath(of: pid_t(pid)), reason: $0[kIOPMAssertionNameKey] as? String ?? "") }
        }
    }

    func startWatchingMouse(onUse: @escaping @MainActor () -> Void) { mouseMonitor.start(onUse: onUse) }

    func stopWatchingMouse() { mouseMonitor.stop() }

    func setDisplaysKeptOn(_ areKeptOn: Bool) {
        if areKeptOn, keepDisplaysOnAssertion == nil {
            var assertion = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), "Nonstop" as CFString, &assertion)
            if result == kIOReturnSuccess { keepDisplaysOnAssertion = assertion } else { TroubleshootingLog.shared.note(.screen, "화면 켬 요청 실패 \(result)") }
        } else if !areKeptOn, let assertion = keepDisplaysOnAssertion {
            IOPMAssertionRelease(assertion)
            keepDisplaysOnAssertion = nil
        }
    }

    func wakeDisplays() {
        var assertion = IOPMAssertionID(0)
        let result = IOPMAssertionDeclareUserActivity("Nonstop" as CFString, kIOPMUserActiveLocal, &assertion)
        if result != kIOReturnSuccess { TroubleshootingLog.shared.note(.screen, "화면을 켜지 못함 \(result)") }
    }

    // 감마를 0으로 하면 사람에게는 검게 보이지만 화면 캡처는 그대로임. 앱이 끝나면 macOS가 감마를 되돌림
    func darkenDisplays(_ darkening: UnusedScreenSettings.Darkening) {
        backlightController.darken(darkening)
        for display in OnlineDisplays.all() {
            let result = CGSetDisplayTransferByFormula(display, 0, 0, 1, 0, 0, 1, 0, 0, 1)
            if result != .success { TroubleshootingLog.shared.note(.screen, "화면 \(display)을 검게 하지 못함 \(result.rawValue)") }
        }
    }

    func restoreDisplays() {
        CGDisplayRestoreColorSyncSettings()
        backlightController.restore()
    }

    func waitUntilDisplaysAreRestored() async { await backlightController.waitUntilFinished() }

    func restoreLeftoverBrightness() { backlightController.restore() }

    func lockScreen() -> Bool {
        guard let lockScreenImmediately = PrivateFrameworkFunction.lockScreenImmediately else {
            TroubleshootingLog.shared.note(.screen, "화면을 잠그는 함수가 없음")
            return false
        }
        let result = lockScreenImmediately()
        TroubleshootingLog.shared.note(.screen, result == 0 ? "화면을 잠금" : "화면 잠금 실패 \(result)")
        return result == 0
    }
}
