import Foundation
import IOKit.ps
import notify

public struct SystemPowerConditionReader: PowerConditionReader {
    public init() {}

    public func readPowerConditions() -> PowerConditions {
        var conditions = PowerConditions()
        if let powerSources = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() {
            conditions.isPowerAdapterConnected = IOPSGetProvidingPowerSourceType(powerSources)?.takeUnretainedValue() as String? == kIOPSACPowerValue
            conditions.batteryPercent = Self.internalBatteryPercent(in: powerSources)
        }
        conditions.isLidClosed = RootPowerDomain.boolProperty("AppleClamshellState")
        conditions.closedLidCausesSleep = RootPowerDomain.boolProperty("AppleClamshellCausesSleep")
        conditions.thermalPressureLevel = Self.thermalPressureLevel()
        conditions.isLowPowerModeOn = ProcessInfo.processInfo.isLowPowerModeEnabled
        return conditions
    }

    private static func internalBatteryPercent(in powerSources: CFTypeRef) -> Int? {
        let sources = IOPSCopyPowerSourcesList(powerSources)?.takeRetainedValue() as? [CFTypeRef] ?? []
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(powerSources, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let currentCapacity = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximumCapacity = description[kIOPSMaxCapacityKey] as? Int, maximumCapacity > 0
            else { continue }
            return currentCapacity * 100 / maximumCapacity
        }
        return nil
    }

    private static func thermalPressureLevel() -> Int? {
        var token = NOTIFY_TOKEN_INVALID
        guard notify_register_check(kOSThermalNotificationPressureLevelName, &token) == NOTIFY_STATUS_OK else { return nil }
        defer { notify_cancel(token) }
        var level: UInt64 = 0
        return notify_get_state(token, &level) == NOTIFY_STATUS_OK ? Int(level) : nil
    }
}
