import Foundation

public struct ClockTime: Codable, Hashable, Comparable, Sendable {
    public var hour: Int
    public var minute: Int

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    public static func < (left: ClockTime, right: ClockTime) -> Bool {
        (left.hour, left.minute) < (right.hour, right.minute)
    }

    public func nextDate(after now: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, second: 0), matchingPolicy: .nextTime)!
    }

    public func displayText(calendar: Calendar = .current, locale: Locale = .current) -> String {
        let startOfToday = calendar.startOfDay(for: .now)
        let todayAtThisTime = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: startOfToday) ?? startOfToday
        return EndTimeText.timeOfDay(todayAtThisTime, calendar: calendar, locale: locale)
    }
}
