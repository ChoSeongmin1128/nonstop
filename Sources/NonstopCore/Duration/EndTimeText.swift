import Foundation

public enum EndTimeText {
    public static func timeOfDay(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        date.formatted(style(Date.FormatStyle(date: .omitted, time: .shortened), calendar, locale))
    }

    public static func dayAndTime(_ end: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        String(localized: "\(dayInSentence(of: end, now: now, calendar: calendar, locale: locale)) \(timeOfDay(end, calendar: calendar, locale: locale))", comment: "끝나는 날과 시각. 문장 안에 들어감. 예: 내일 오전 10:00")
    }

    public static func day(of end: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch daysFromToday(to: end, now: now, calendar: calendar) {
        case 0: String(localized: "오늘")
        case 1: String(localized: "내일")
        default: monthAndDay(end, calendar, locale)
        }
    }

    // 영어처럼 문장 안에서 첫 글자를 소문자로 쓰는 언어가 있어 따로 둠
    public static func dayInSentence(of end: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch daysFromToday(to: end, now: now, calendar: calendar) {
        case 0: String(localized: "오늘(문장 안)", defaultValue: "오늘")
        case 1: String(localized: "내일(문장 안)", defaultValue: "내일")
        default: monthAndDay(end, calendar, locale)
        }
    }

    private static func daysFromToday(to end: Date, now: Date, calendar: Calendar) -> Int? {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).day
    }

    private static func monthAndDay(_ date: Date, _ calendar: Calendar, _ locale: Locale) -> String {
        date.formatted(style(Date.FormatStyle().month().day(), calendar, locale))
    }

    private static func style(_ base: Date.FormatStyle, _ calendar: Calendar, _ locale: Locale) -> Date.FormatStyle {
        var style = base
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        style.locale = locale
        return style
    }
}
