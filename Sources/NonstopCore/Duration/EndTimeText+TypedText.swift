import Foundation

extension EndTimeText {
    // 중국어 12시간제에서 macOS는 上午와 下午 대신 하루를 더 잘게 나눈 말을 씀
    private static let firstHourOfHalfDay: [Substring: Int] = [
        "오전": 0, "am": 0, "a.m.": 0, "午前": 0, "上午": 0, "凌晨": 0, "清晨": 0, "早上": 0,
        "오후": 12, "pm": 12, "p.m.": 12, "午後": 12, "下午": 12, "中午": 12, "晚上": 12,
    ]

    // "10", "오전 10", "10:30", "10시 30분", "1030", "10:30 PM", "午後10時30分", "晚上10:30"을 앞으로 처음 돌아오는 그 시각으로 읽음
    public static func nextDate(typed text: String, after now: Date, calendar: Calendar = .current, locale: Locale = .current) -> Date? {
        let pattern = /(오전|오후|am|pm|午前|午後|上午|下午|凌晨|清晨|早上|中午|晚上)?\s*(\d{1,2})(?:\s*[:.시時时点]\s*(\d{1,2})?\s*[분分]?|(\d{2}))?\s*(am|pm|a\.m\.|p\.m\.)?/
        guard let match = text.normalizedTypedText.wholeMatch(of: pattern),
              let hour = Int(match.2), hour <= 24,
              let minute = Int(match.3 ?? match.4 ?? "0"), minute < 60
        else { return nil }
        let isMidnightCalledNight = match.1 == "晚上" && hour % 12 == 0
        let halfOfDay = isMidnightCalledNight ? 0 : (match.1 ?? match.5).flatMap { firstHourOfHalfDay[$0] }
        let isAmbiguous = halfOfDay == nil && (1...12).contains(hour) && usesTwelveHourClock(locale)
        let hours = isAmbiguous ? [hour % 12, hour % 12 + 12] : [halfOfDay.map { hour % 12 + $0 } ?? hour % 24]
        return hours.map { ClockTime(hour: $0, minute: minute).nextDate(after: now, calendar: calendar) }.min()
    }

    // a는 오전과 오후, B는 凌晨처럼 하루를 더 잘게 나눈 말의 자리
    private static func usesTwelveHourClock(_ locale: Locale) -> Bool {
        DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: locale)?.contains { "aB".contains($0) } ?? false
    }
}
