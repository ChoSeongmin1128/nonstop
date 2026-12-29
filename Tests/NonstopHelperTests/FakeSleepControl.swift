@testable import NonstopHelperKit

@MainActor
final class FakeSleepControl: SystemSleepControl {
    var isSleepDisabled: Bool? = false
    var ignoresChanges = false
    var failsToWrite = false
    var sleepRequestCount = 0
    var writtenValues: [Bool] = []
    var onWrite: (Bool) -> Void = { _ in }

    func setSleepDisabled(_ isDisabled: Bool) -> Bool {
        writtenValues.append(isDisabled)
        onWrite(isDisabled)
        if !ignoresChanges { isSleepDisabled = isDisabled }
        return !failsToWrite && isSleepDisabled == isDisabled
    }

    func requestSleep() { sleepRequestCount += 1 }
}
