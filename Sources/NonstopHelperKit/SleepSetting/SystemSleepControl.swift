@MainActor
public protocol SystemSleepControl {
    var isSleepDisabled: Bool? { get }
    func setSleepDisabled(_ isDisabled: Bool)
    func requestSleep()
}
