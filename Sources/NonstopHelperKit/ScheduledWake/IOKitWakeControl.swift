import NonstopCore
import Foundation
import IOKit.pwr_mgt
import os

public struct IOKitWakeControl: SystemWakeControl {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "IOKitWakeControl")

    public init() {}

    public var datesReservedByNonstop: Set<Date> {
        let events = IOPMCopyScheduledPowerEvents()?.takeRetainedValue() as? [[String: Any]] ?? []
        return Set(events.compactMap { event in
            guard event[kIOPMPowerEventAppNameKey] as? String == NonstopBundleIdentifier.helper else { return nil }
            return event[kIOPMPowerEventTimeKey] as? Date
        })
    }

    public func reserveWake(at date: Date) -> Bool {
        let result = IOPMSchedulePowerEvent(date as CFDate, NonstopBundleIdentifier.helper as CFString, kIOPMAutoWake as CFString)
        if result != kIOReturnSuccess { Self.logger.error("깨우기를 예약하지 못함 \(result)") }
        return result == kIOReturnSuccess
    }

    public func cancelWake(at date: Date) {
        let result = IOPMCancelScheduledPowerEvent(date as CFDate, NonstopBundleIdentifier.helper as CFString, kIOPMAutoWake as CFString)
        if result != kIOReturnSuccess { Self.logger.error("깨우기 예약을 취소하지 못함 \(result)") }
    }

    public func reportUserActivity() {
        var assertionID = IOPMAssertionID(kIOPMNullAssertionID)
        let result = IOPMAssertionDeclareUserActivity("Nonstop scheduled wake" as CFString, kIOPMUserActiveLocal, &assertionID)
        if result != kIOReturnSuccess { Self.logger.error("사용자 활동을 알리지 못함 \(result)") }
    }
}
