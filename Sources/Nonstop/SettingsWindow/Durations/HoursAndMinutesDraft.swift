import NonstopCore
import Foundation

struct HoursAndMinutesDraft: Equatable {
    var hoursText = ""
    var minutesText = ""

    var duration: KeepAwakeDuration? {
        guard let hours = Self.number(in: hoursText), let minutes = Self.number(in: minutesText), hours + minutes > 0 else { return nil }
        return .minutes(hours * 60 + minutes)
    }

    private static func number(in text: String) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces)
        if digits.isEmpty { return 0 }
        // Int32 안의 값만 받아야 초로 바꿀 때 Int를 넘지 않음
        guard let number = Int32(digits), number >= 0 else { return nil }
        return Int(number)
    }
}
