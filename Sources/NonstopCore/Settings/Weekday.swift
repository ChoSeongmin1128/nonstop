import Foundation

public enum Weekday: Int, Codable, CaseIterable, Sendable {
    case monday = 2, tuesday, wednesday, thursday, friday, saturday
    case sunday = 1

    public static let workdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    public static let weekend: Set<Weekday> = [.saturday, .sunday]

    // 한국어로 월요일, 월, 월. 영어로 Monday, Mon, M
    public func fullName(locale: Locale = .current) -> String { Self.calendar(locale).standaloneWeekdaySymbols[rawValue - 1] }
    public func shortName(locale: Locale = .current) -> String { Self.calendar(locale).shortStandaloneWeekdaySymbols[rawValue - 1] }
    public func initial(locale: Locale = .current) -> String { Self.calendar(locale).veryShortStandaloneWeekdaySymbols[rawValue - 1] }

    private static func calendar(_ locale: Locale) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar
    }
}
