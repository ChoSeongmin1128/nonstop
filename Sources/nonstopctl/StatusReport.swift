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
    let reasons: [Reason]
    let batteryPercent: Int?
    let isPowerAdapterConnected: Bool
    let isLidClosed: Bool
    let screenRequests: [Reason]

    init(_ status: NonstopStatus) {
        isOn = status.isOn
        automaticOffReason = status.automaticOffReason
        reasons = status.keepAwakeReasons.map { reason in
            if case .requestedByAgent(let name, let note) = reason.trigger { return Reason(title: note ?? name, agent: name, endsAt: reason.endsAt) }
            return Reason(title: reason.title, agent: nil, endsAt: reason.endsAt)
        }
        batteryPercent = status.batteryPercent
        isPowerAdapterConnected = status.isPowerAdapterConnected
        isLidClosed = status.isLidClosed
        screenRequests = status.screenRequests.map { Reason(title: $0.note ?? $0.agentName, agent: $0.agentName, endsAt: $0.endsAt) }
    }

    func json() throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return String(decoding: try encoder.encode(self), as: UTF8.self)
    }

    func text(timeZone: TimeZone = .current) -> String {
        let firstLine = isOn ? "켜짐" : ["꺼짐", automaticOffReason?.title].compactMap(\.self).joined(separator: ", ")
        let style = Date.VerbatimFormatStyle(format: "\(month: .twoDigits)-\(day: .twoDigits) \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", timeZone: timeZone, calendar: Calendar(identifier: .gregorian))
        func line(_ reason: Reason) -> String {
            let name = [reason.agent, reason.agent == reason.title ? nil : reason.title].compactMap(\.self).joined(separator: ", ")
            return "- \(name), \(reason.endsAt.map { "\($0.formatted(style))까지" } ?? "무기한")"
        }
        let screenLines = screenRequests.isEmpty ? [] : ["화면 켬"] + screenRequests.map(line)
        return ([firstLine] + reasons.map(line) + screenLines).joined(separator: "\n")
    }
}
