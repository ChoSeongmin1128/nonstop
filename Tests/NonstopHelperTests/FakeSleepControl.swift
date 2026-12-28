@testable import NonstopHelperKit

@MainActor
final class FakeSleepControl: SystemSleepControl {
    var isSleepDisabled: Bool? = false
    var ignoresChanges = false
    var sleepRequestCount = 0
    var writtenValues: [Bool] = []
    var onWrite: (Bool) -> Void = { _ in }

    func setSleepDisabled(_ isDisabled: Bool) {
        writtenValues.append(isDisabled)
        onWrite(isDisabled)
        if !ignoresChanges { isSleepDisabled = isDisabled }
    }

    func requestSleep() { sleepRequestCount += 1 }
}
