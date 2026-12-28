import Foundation

public enum DurationText {
    public static func hoursAndMinutes(_ totalMinutes: Int) -> String {
        let hours = totalMinutes / 60, minutes = totalMinutes % 60
        return [hours > 0 ? "\(hours)시간" : nil, minutes > 0 ? "\(minutes)분" : nil].compactMap(\.self).joined(separator: " ")
    }

    // "3", "1.5시간", "90분", "1시간 반", "1:30", "2h30m"을 분으로 읽음. 숫자만 있으면 시간
    public static func minutes(typed text: String) -> Int? {
        let text = text.trimmingCharacters(in: .whitespaces)
        let minutes: Double
        if let match = text.wholeMatch(of: /(\d{1,4}):(\d{1,2})/), let hours = Double(match.1), let extraMinutes = Double(match.2) {
            minutes = hours * 60 + extraMinutes
        } else if let match = text.wholeMatch(of: /\d{1,4}(?:\.\d+)?/), let hours = Double(match.0) {
            minutes = hours * 60
        } else if let match = text.wholeMatch(of: /(?:(\d{1,4}(?:\.\d+)?)\s*(?:시간|h))?\s*(반)?\s*(?:(\d{1,5})\s*(?:분|m))?/) {
            minutes = (match.1.flatMap { Double($0) } ?? 0) * 60 + (match.2 == nil ? 0 : 30) + (match.3.flatMap { Double($0) } ?? 0)
        } else {
            return nil
        }
        let wholeMinutes = Int(minutes.rounded())
        return wholeMinutes > 0 ? wholeMinutes : nil
    }
}
