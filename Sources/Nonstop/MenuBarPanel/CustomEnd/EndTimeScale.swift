import NonstopCore
import Foundation

struct EndTimeScale {
    struct Mark: Identifiable {
        let date: Date
        let label: String
        let isMidnight: Bool
        var id: Date { date }
    }

    static let length: TimeInterval = 24 * 60 * 60
    static let step: TimeInterval = 30 * 60
    private static let hoursBetweenMarks = 6

    let now: Date
    var calendar = Calendar.current
    var locale = Locale.current

    func fraction(of date: Date) -> Double { min(max(date.timeIntervalSince(now) / Self.length, 0), 1) }

    func endDate(atFraction fraction: Double) -> Date { nearestSelectableDate(to: now + fraction * Self.length) }

    func endDate(steppingFrom date: Date, by direction: Int) -> Date {
        let stepBelow = alignedToStep(date, rounding: .down)
        let isBetweenSteps = stepBelow != date
        let target = direction > 0 ? stepBelow + Self.step : isBetweenSteps ? stepBelow : date - Self.step
        return nearestSelectableDate(to: target)
    }

    var marks: [Mark] {
        let startOfToday = calendar.startOfDay(for: now)
        return stride(from: Self.hoursBetweenMarks, through: 48, by: Self.hoursBetweenMarks).compactMap { hoursFromMidnight in
            guard let day = calendar.date(byAdding: .day, value: hoursFromMidnight / 24, to: startOfToday),
                  let date = calendar.date(bySettingHour: hoursFromMidnight % 24, minute: 0, second: 0, of: day),
                  date > now, date < now + Self.length
            else { return nil }
            return Mark(date: date, label: label(for: date, hour: hoursFromMidnight % 24), isMidnight: hoursFromMidnight % 24 == 0)
        }
    }

    private func label(for date: Date, hour: Int) -> String {
        switch hour {
        case 0: return EndTimeText.day(of: date, now: now, calendar: calendar, locale: locale)
        case 12: return String(localized: "정오")
        default:
            var style = Date.FormatStyle().hour()
            style.calendar = calendar
            style.timeZone = calendar.timeZone
            style.locale = locale
            return date.formatted(style)
        }
    }

    private func nearestSelectableDate(to date: Date) -> Date {
        let earliest = alignedToStep(now, rounding: .down) + Self.step
        let latest = alignedToStep(now + Self.length, rounding: .down)
        return min(max(alignedToStep(date, rounding: .toNearestOrAwayFromZero), earliest), latest)
    }

    // 시차가 30분 단위인 지역에서도 벽시계의 정각과 30분에 맞춤
    private func alignedToStep(_ date: Date, rounding: FloatingPointRoundingRule) -> Date {
        let offset = TimeInterval(calendar.timeZone.secondsFromGMT(for: date))
        let wallClockSeconds = date.timeIntervalSinceReferenceDate + offset
        return Date(timeIntervalSinceReferenceDate: (wallClockSeconds / Self.step).rounded(rounding) * Self.step - offset)
    }
}
