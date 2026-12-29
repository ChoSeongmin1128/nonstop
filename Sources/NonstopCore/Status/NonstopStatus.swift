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
    public var savesBatteryWhileOn = false
    // 에이전트 이름마다, 켜 둔 명령을 실행한 프로세스들
    public var callingProcessesOfAgents: [String: [ProcessIdentity]] = [:]

    public init() {}

    public var isOn: Bool { !keepAwakeReasons.isEmpty && automaticOffReason == nil && sleepSettingFailure != .couldNotTurnOn }

    public var isSavingBattery: Bool { isOn && savesBatteryWhileOn }

    public func canBeKeptOnDespiteLowBattery(_ cutoff: LowBatteryCutoff) -> Bool {
        guard automaticOffReason == .lowBattery, let batteryPercent else { return false }
        return batteryPercent > cutoff.extendedPercent
    }

    public var withoutNetworkNames: NonstopStatus {
        var status = self
        for index in status.keepAwakeReasons.indices {
            if case .wifiConnected = status.keepAwakeReasons[index].trigger { status.keepAwakeReasons[index].trigger = .wifiConnected(networkName: "") }
        }
        return status
    }

    public var lastEndingReason: KeepAwakeReason? {
        keepAwakeReasons.max { left, right in
            let leftEnd = left.endsAt ?? .distantFuture, rightEnd = right.endsAt ?? .distantFuture
            // 끝나는 때가 같으면, 조건이 풀려도 꺼지지 않는 수동을 우선함
            return leftEnd == rightEnd ? right.trigger == .turnedOnByUser && left.trigger != .turnedOnByUser : leftEnd < rightEnd
        }
    }

    public var hasEndTimeChosenByUser: Bool { keepAwakeReasons.contains { $0.trigger == .turnedOnByUser && $0.endsAt != nil } }

    // 어댑터로 켜진 것은 빼도 사용자가 켠 것으로 바뀌어 이어지지만, Wi-Fi로 켜진 것은 연결이 끊기면 꺼짐
    public var staysOnUntilTurnedOff: Bool {
        keepAwakeReasons.contains { reason in
            if case .wifiConnected = reason.trigger { false } else { reason.endsAt == nil }
        }
    }

    public func summaryText(lowBatteryCutoff: LowBatteryCutoff, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        if let automaticOffReason { return String(localized: "꺼짐, \(automaticOffReason.title)") }
        guard isOn, let reason = lastEndingReason else { return String(localized: "꺼짐") }
        let isTurnedOnByUser = reason.trigger == .turnedOnByUser
        let end = reason.endsAt.map { EndTimeText.dayAndTime($0, now: now, calendar: calendar, locale: locale) }
        return switch (end, isKeptOnDespiteLowBattery) {
        case (let end?, true): String(localized: "켜짐, \(end) 또는 배터리 \(lowBatteryCutoff.extendedPercent)%까지")
        case (nil, true): String(localized: "켜짐, 배터리 \(lowBatteryCutoff.extendedPercent)%까지")
        case (let end?, false): isTurnedOnByUser ? String(localized: "켜짐, \(end)까지") : String(localized: "켜짐, \(end)까지, \(reason.nameOfWhatTurnedOn)")
        case (nil, false): isTurnedOnByUser ? String(localized: "켜짐, 무기한") : String(localized: "켜짐, \(reason.title)")
        }
    }
}
