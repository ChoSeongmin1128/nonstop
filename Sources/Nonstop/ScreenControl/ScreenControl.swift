import Foundation
import NonstopCore

@MainActor
protocol ScreenControl: AnyObject {
    var hasExternalDisplay: Bool { get }
    var timeSinceLastKeyPress: TimeInterval { get }
    // 잠겨 있어도 알 수 있지만, 에이전트가 만든 입력과 가르지 못함
    var timeSinceLastInput: TimeInterval { get }
    var areDisplaysAsleep: Bool { get }
    var isScreenLocked: Bool { get }
    // 영상, 회의처럼 화면을 켜 두라고 요청한 다른 앱이 있음
    var areDisplaysKeptOnByAnotherApp: Bool { get }
    func startWatchingMouse(onUse: @escaping @MainActor () -> Void)
    func stopWatchingMouse()
    func setDisplaysKeptOn(_ areKeptOn: Bool)
    func wakeDisplays()
    func darkenDisplays(_ darkening: UnusedScreenSettings.Darkening)
    func restoreDisplays()
    func waitUntilDisplaysAreRestored() async
    // 어두운 동안 뽑았던 모니터는 낮춘 밝기 그대로 다시 연결됨
    func restoreLeftoverBrightness()
    // 돌려주는 값은 잠갔는지임
    func lockScreen() -> Bool
}
