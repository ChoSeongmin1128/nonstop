import NonstopCore
import Foundation

struct HistoryDay: Identifiable {
    let startOfDay: Date
    let title: String
    let entries: [HistoryEntry]

    var id: Date { startOfDay }

    static func newestFirst(from entries: [HistoryEntry], now: Date, calendar: Calendar = .current, locale: Locale = .current) -> [HistoryDay] {
        Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
            .sorted { $0.key > $1.key }
            .map { startOfDay, entries in
                HistoryDay(
                    startOfDay: startOfDay,
                    title: title(for: startOfDay, now: now, calendar: calendar, locale: locale),
                    entries: entries.sorted { $0.date > $1.date }
                )
            }
    }

    private static func title(for startOfDay: Date, now: Date, calendar: Calendar, locale: Locale) -> String {
        switch calendar.dateComponents([.day], from: startOfDay, to: calendar.startOfDay(for: now)).day {
        case 0: return String(localized: "오늘")
        case 1: return String(localized: "어제")
        default:
            var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).month(.wide).day().weekday(.wide)
            if !calendar.isDate(startOfDay, equalTo: now, toGranularity: .year) { style = style.year() }
            return startOfDay.formatted(style)
        }
    }
}
