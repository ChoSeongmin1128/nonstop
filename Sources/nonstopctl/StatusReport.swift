import NonstopCore
import Foundation

struct StatusReport: Encodable, Equatable {
    struct Reason: Encodable, Equatable {
        let title: String
        let agent: String?
        let endsAt: Date?
    }

    let isOn: Bool
    let automaticOffReason: AutomaticOffReason?
    let sleepSettingFailure: SleepSettingFailure?
    let reasons: [Reason]
    let batteryPercent: Int?
    let isPowerAdapterConnected: Bool
    let isLidClosed: Bool
    let isSavingBattery: Bool
    let screenRequests: [Reason]

    init(_ status: NonstopStatus) {
        isOn = status.isOn
        automaticOffReason = status.automaticOffReason
        sleepSettingFailure = status.sleepSettingFailure
        reasons = status.keepAwakeReasons.map { reason in
            if case .requestedByAgent(let name, let note) = reason.trigger { return Reason(title: note ?? name, agent: name, endsAt: reason.endsAt) }
            return Reason(title: reason.title, agent: nil, endsAt: reason.endsAt)
        }
        batteryPercent = status.batteryPercent
        isPowerAdapterConnected = status.isPowerAdapterConnected
        isLidClosed = status.isLidClosed
        isSavingBattery = status.isSavingBattery
        screenRequests = status.screenRequests.map { Reason(title: $0.note ?? $0.agentName, agent: $0.agentName, endsAt: $0.endsAt) }
    }

    func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }

    func text(timeZone: TimeZone = .current, now: Date = .now) -> String {
        let firstLine = isOn ? String(localized: "켜짐") : automaticOffReason.map { String(localized: "꺼짐, \($0.title)") } ?? String(localized: "꺼짐")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let style = Date.VerbatimFormatStyle(format: "\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", timeZone: timeZone, calendar: calendar)
        func line(_ reason: Reason) -> String {
            let name = [reason.agent, reason.agent == reason.title ? nil : reason.title].compactMap(\.self).listText
            guard let endsAt = reason.endsAt else { return String(localized: "- \(name), 무기한") }
            let year = calendar.component(.year, from: endsAt)
            let end = (year == calendar.component(.year, from: now) ? "" : "\(year)-") + endsAt.formatted(style)
            return String(localized: "- \(name), \(end)까지")
        }
        let batterySavingLines = isSavingBattery ? [String(localized: "배터리 절약 중")] : []
        let screenLines = screenRequests.isEmpty ? [] : [String(localized: "화면 켬")] + screenRequests.map(line)
        return ([firstLine] + reasons.map(line) + batterySavingLines + screenLines).joined(separator: "\n")
    }
}
