import Foundation
import Testing
@testable import NonstopCore

struct TypedTextTests {
    private let now = december2026(28, 18, 0)

    @Test(arguments: [
        ("10", december2026(28, 22, 0)), ("오전 10", december2026(29, 10, 0)), ("10:30", december2026(28, 22, 30)), ("1030", december2026(28, 22, 30)),
        ("9:34", december2026(28, 21, 34)), ("5:34", december2026(29, 5, 34)), ("오후 5:00", december2026(29, 17, 0)), ("6:00", december2026(29, 6, 0)),
        ("7시 30분", december2026(28, 19, 30)), ("12", december2026(29, 0, 0)), ("22:00", december2026(28, 22, 0)), ("0:15", december2026(29, 0, 15)), ("9 PM", december2026(28, 21, 0)),
    ])
    func endTimeIsTheNextOccurrence(typed: String, expected: Date) {
        #expect(EndTimeText.nextDate(typed: typed, after: now, calendar: seoul, locale: koreanLocale) == expected)
    }

    @Test func hourIsNotAmbiguousOnA24HourClock() {
        let twentyFourHourLocale = Locale(identifier: "ko_KR@hours=h23")
        #expect(EndTimeText.nextDate(typed: "10", after: now, calendar: seoul, locale: twentyFourHourLocale) == december2026(29, 10, 0))
    }

    @Test(arguments: ["", "가나", "25", "10:75", "10:30:20", "-3"])
    func unreadableEndTimeIsRejected(typed: String) {
        #expect(EndTimeText.nextDate(typed: typed, after: now, calendar: seoul, locale: koreanLocale) == nil)
    }

    @Test(arguments: [("3", 180), ("1.5", 90), ("90분", 90), ("1시간 30분", 90), ("1시간 반", 90), ("1:20", 80), ("2h30m", 150), ("40시간 34분", 2434), ("3 시간", 180)])
    func durationIsReadAsMinutes(typed: String, expected: Int) {
        #expect(DurationText.minutes(typed: typed) == expected)
    }

    @Test(arguments: ["", "0", "abc", "시간", "-1"])
    func unreadableDurationIsRejected(typed: String) {
        #expect(DurationText.minutes(typed: typed) == nil)
    }
}
