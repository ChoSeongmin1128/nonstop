import Foundation

public struct NonstopStatus: Codable, Hashable, Sendable {
    public var keepAwakeReasons: [KeepAwakeReason] = []
    public var automaticOffReason: AutomaticOffReason?
    public var sleepSettingFailure: SleepSettingFailure?
    public var isKeptOnDespiteLowBattery = false
    public var batteryPercent: Int?
    public var isPowerAdapterConnected = false
    public var isLidClosed = false
    public var screenRequests: [AgentScreenRequest] = []

    public init() {}

    public var isOn: Bool { !keepAwakeReasons.isEmpty && automaticOffReason == nil && sleepSettingFailure != .couldNotTurnOn }

    public func canBeKeptOnDespiteLowBattery(_ cutoff: LowBatteryCutoff) -> Bool {
        guard automaticOffReason == .lowBattery, let batteryPercent else { return false }
        return batteryPercent > cutoff.extendedPercent
    }

    public var lastEndingReason: KeepAwakeReason? {
        keepAwakeReasons.max { left, right in
            let leftEnd = left.endsAt ?? .distantFuture, rightEnd = right.endsAt ?? .distantFuture
            // 끝나는 때가 같으면, 조건이 풀려도 꺼지지 않는 수동을 우선함
            return leftEnd == rightEnd ? right.trigger == .turnedOnByUser && left.trigger != .turnedOnByUser : leftEnd < rightEnd
        }
    }

    public func summaryText(lowBatteryCutoff: LowBatteryCutoff, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if let automaticOffReason { return "꺼짐, \(automaticOffReason.title)" }
        guard isOn, let reason = lastEndingReason else { return "꺼짐" }
        if isKeptOnDespiteLowBattery { return "켜짐, 배터리 \(lowBatteryCutoff.extendedPercent)%까지" }
        if let endsAt = reason.endsAt { return "켜짐, " + EndTimeText.dayAndTime(endsAt, now: now, calendar: calendar, locale: locale) }
        return reason.trigger == .turnedOnByUser ? "켜짐, 무기한" : "켜짐, \(reason.title)"
    }
}
