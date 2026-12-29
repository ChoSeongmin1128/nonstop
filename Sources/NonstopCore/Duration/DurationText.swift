import Foundation

public enum DurationText {
    public static func hoursAndMinutes(_ totalMinutes: Int, locale: Locale = .current) -> String {
        guard totalMinutes > 0 else { return "" }
        let hasHoursAndMinutes = totalMinutes > 60 && !totalMinutes.isMultiple(of: 60)
        // 영어의 "1 hour, 30 minutes"는 패널에 들어가지 않아, 시간과 분을 함께 쓸 때는 "1h 30m"으로 줄임
        let style = Duration.UnitsFormatStyle.units(allowed: [.hours, .minutes], width: hasHoursAndMinutes ? .narrow : .wide).locale(locale)
        let text = Duration.seconds(totalMinutes * 60).formatted(style)
        // 천 단위 구분 기호는 다시 읽을 때 소수점과 헷갈림
        return locale.groupingSeparator.map { text.replacing($0, with: "") } ?? text
    }

    // "3", "1.5시간", "90분", "1시간 반", "1:30", "2h30m", "2 hours", "1時間30分", "1小时30分钟"을 분으로 읽음. 숫자만 있으면 시간
    public static func minutes(typed text: String) -> Int? {
        let text = text.normalizedTypedText.replacing("个半小时", with: "小时半").replacing("个小时", with: "小时")
        let minutes: Double
        if let match = text.wholeMatch(of: /(\d{1,4}):(\d{1,2})/), let hours = Double(match.1), let extraMinutes = Double(match.2) {
            minutes = hours * 60 + extraMinutes
        } else if let match = text.wholeMatch(of: /\d{1,4}(?:\.\d+)?/), let hours = Double(match.0) {
            minutes = hours * 60
        } else if let match = text.wholeMatch(of: /(?:(\d{1,4}(?:\.\d+)?)\s*(?:시간|時間|小时|hours?|hrs?|h))?,?\s*(반|半)?\s*(?:(\d{1,5})\s*(?:분|分钟|分|minutes?|mins?|m))?/) {
            minutes = (match.1.flatMap { Double($0) } ?? 0) * 60 + (match.2 == nil ? 0 : 30) + (match.3.flatMap { Double($0) } ?? 0)
        } else {
            return nil
        }
        let wholeMinutes = Int(minutes.rounded())
        return wholeMinutes > 0 ? wholeMinutes : nil
    }
}
