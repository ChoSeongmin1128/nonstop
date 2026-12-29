import Foundation

public struct ScheduledWake: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var time: ClockTime
    public var weekdays: Set<Weekday>
    public var isEnabled: Bool

    public init(id: String = UUID().uuidString, time: ClockTime, weekdays: Set<Weekday>, isEnabled: Bool = true) {
        self.id = id
        self.time = time
        self.weekdays = weekdays
        self.isEnabled = isEnabled
    }

    public func weekdaysText(locale: Locale = .current) -> String {
        switch weekdays {
        case Set(Weekday.allCases): String(localized: "매일")
        case Weekday.workdays: String(localized: "평일")
        case Weekday.weekend: String(localized: "주말")
        default: Weekday.allCases.filter(weekdays.contains).map { $0.shortName(locale: locale) }.listText
        }
    }
}
