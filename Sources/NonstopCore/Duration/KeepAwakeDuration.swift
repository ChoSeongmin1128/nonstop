import Foundation

public enum KeepAwakeDuration: Codable, Hashable, Sendable {
    case indefinite
    case minutes(Int)
    case untilClockTime(ClockTime)
    case untilDate(Date)

    public func endDate(startingAt start: Date, calendar: Calendar = .current) -> Date? {
        switch self {
        case .indefinite: nil
        case .minutes(let minutes): start.addingTimeInterval(TimeInterval(minutes * 60))
        case .untilClockTime(let time): time.nextDate(after: start, calendar: calendar)
        case .untilDate(let date): date
        }
    }

    public func title(calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch self {
        case .indefinite: String(localized: "무기한")
        case .minutes(let minutes): DurationText.hoursAndMinutes(minutes, locale: locale)
        case .untilClockTime(let time): time.displayText(calendar: calendar, locale: locale)
        case .untilDate(let date): EndTimeText.timeOfDay(date, calendar: calendar, locale: locale)
        }
    }
}
