@MainActor
public protocol SystemSleepControl {
    var isSleepDisabled: Bool? { get }
    // 돌려주는 값은 설정을 바꿨는지임
    func setSleepDisabled(_ isDisabled: Bool) -> Bool
    func requestSleep()
}
