import NonstopCore
import Foundation

struct UpcomingWake: Hashable {
    var date: Date
    var time: ClockTime

    static func nearest(_ maximumCount: Int, in scheduledWakes: [ScheduledWake], after now: Date, calendar: Calendar) -> [UpcomingWake] {
        let upcomingWakes = scheduledWakes.filter(\.isEnabled).flatMap { wake in
            wake.weekdays.flatMap { weekday in
                nextDates(maximumCount, at: wake.time, on: weekday, after: now, calendar: calendar).map { UpcomingWake(date: $0, time: wake.time) }
            }
        }
        return Array(Set(upcomingWakes).sorted { $0.date < $1.date }.prefix(maximumCount))
    }

    private static func nextDates(_ count: Int, at time: ClockTime, on weekday: Weekday, after now: Date, calendar: Calendar) -> [Date] {
        let timeOnWeekday = DateComponents(hour: time.hour, minute: time.minute, second: 0, weekday: weekday.rawValue)
        var dates: [Date] = []
        while dates.count < count, let date = calendar.nextDate(after: dates.last ?? now, matching: timeOnWeekday, matchingPolicy: .nextTime) {
            dates.append(date)
        }
        return dates
    }
}
