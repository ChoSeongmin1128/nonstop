@testable import NonstopHelperKit

@MainActor
final class FakePowerConditionReader: PowerConditionReader {
    var conditions = PowerConditions()

    init() {
        conditions.batteryPercent = 80
        conditions.isLidClosed = false
        conditions.closedLidCausesSleep = true
        conditions.thermalPressureLevel = 0
    }

    func readPowerConditions() -> PowerConditions { conditions }
}
