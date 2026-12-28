import Foundation

public enum EndTimeText {
    public static func timeOfDay(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        date.formatted(style(Date.FormatStyle(date: .omitted, time: .shortened), calendar, locale))
    }

    public static func dayAndTime(_ end: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        "\(day(of: end, now: now, calendar: calendar, locale: locale)) \(timeOfDay(end, calendar: calendar, locale: locale))까지"
    }

    public static func day(of end: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let daysFromToday = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).day
        return switch daysFromToday {
        case 0: "오늘"
        case 1: "내일"
        default: end.formatted(style(Date.FormatStyle().month().day(), calendar, locale))
        }
    }

    private static func style(_ base: Date.FormatStyle, _ calendar: Calendar, _ locale: Locale) -> Date.FormatStyle {
        var style = base
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        style.locale = locale
        return style
    }
}
