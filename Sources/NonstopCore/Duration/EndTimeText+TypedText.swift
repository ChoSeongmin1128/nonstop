import Foundation

extension EndTimeText {
    // "10", "오전 10", "10:30", "10시 30분", "1030"을 앞으로 처음 돌아오는 그 시각으로 읽음
    public static func nextDate(typed text: String, after now: Date, calendar: Calendar = .current, locale: Locale = .current) -> Date? {
        let pattern = /(?i)(오전|오후|am|pm)?\s*(\d{1,2})(?:\s*[:시]\s*(\d{1,2})?\s*분?|(\d{2}))?\s*(am|pm)?/
        guard let match = text.trimmingCharacters(in: .whitespaces).wholeMatch(of: pattern),
              let hour = Int(match.2), hour <= 24,
              let minute = Int(match.3 ?? match.4 ?? "0"), minute < 60
        else { return nil }
        let halfOfDay = (match.1 ?? match.5).map { ["오후", "pm"].contains($0.lowercased()) ? 12 : 0 }
        let isAmbiguous = halfOfDay == nil && (1...12).contains(hour) && usesTwelveHourClock(locale)
        let hours = isAmbiguous ? [hour % 12, hour % 12 + 12] : [halfOfDay.map { hour % 12 + $0 } ?? hour % 24]
        return hours.map { ClockTime(hour: $0, minute: minute).nextDate(after: now, calendar: calendar) }.min()
    }

    private static func usesTwelveHourClock(_ locale: Locale) -> Bool {
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale)?.contains("a") ?? false
    }
}
