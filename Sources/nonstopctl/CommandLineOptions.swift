import NonstopCore
import Foundation

struct CommandLineOptions {
    private static let flags: Set<String> = ["--json"]
    private var values: [String: String] = [:]
    private var enabledFlags: Set<String> = []

    init(_ arguments: ArraySlice<String>) throws(CommandLineUsageError) {
        var remaining = arguments
        while let name = remaining.popFirst() {
            guard name.hasPrefix("--") else { throw .unknownOption(name) }
            if Self.flags.contains(name) {
                enabledFlags.insert(name)
            } else {
                guard let value = remaining.popFirst(), !value.isEmpty, !value.hasPrefix("--") else { throw .missingValue(name) }
                values[name] = value
            }
        }
    }

    mutating func takeFlag(_ name: String) -> Bool { enabledFlags.remove(name) != nil }

    mutating func takeValue(_ name: String) -> String? { values.removeValue(forKey: name) }

    mutating func takeRequiredValue(_ name: String) throws(CommandLineUsageError) -> String {
        guard let value = takeValue(name) else { throw .missingOption(name) }
        return value
    }

    mutating func takeEndDate(now: Date, calendar: Calendar) throws(CommandLineUsageError) -> Date {
        switch (takeValue("--for"), takeValue("--until")) {
        case (let length?, nil):
            // 숫자만 쓰면 분인지 시간인지 알 수 없음
            guard Double(length) == nil, let minutes = DurationText.minutes(typed: length) else { throw .unreadableValue("--for", length) }
            return now + TimeInterval(minutes * 60)
        case (nil, let endTime?):
            guard let endDate = Self.endDate(from: endTime, now: now, calendar: calendar) else { throw .unreadableValue("--until", endTime) }
            return endDate
        case (nil, nil): throw .missingOption(String(localized: "--for 또는 --until"))
        case (.some, .some): throw .conflictingOptions("--for", "--until")
        }
    }

    func rejectRemaining() throws(CommandLineUsageError) {
        if let name = values.keys.sorted().first ?? enabledFlags.sorted().first { throw .unknownOption(name) }
    }

    // 오전과 오후를 헷갈리지 않도록 시각은 24시간제로만 읽음
    private static func endDate(from text: String, now: Date, calendar: Calendar) -> Date? {
        if let date = try? Date(text, strategy: .iso8601) { return date }
        guard let match = text.wholeMatch(of: /(\d{1,2}):(\d{2})/), let hour = Int(match.1), let minute = Int(match.2), hour < 24, minute < 60 else { return nil }
        return ClockTime(hour: hour, minute: minute).nextDate(after: now, calendar: calendar)
    }
}
