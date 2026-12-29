import Foundation
import Testing
@testable import NonstopCore

struct KeepAwakeDurationTests {
    @Test func clockTimeMeansTheNextOccurrence() {
        let ten = KeepAwakeDuration.untilClockTime(ClockTime(hour: 10, minute: 0))
        #expect(ten.endDate(startingAt: december2026(28, 1, 50), calendar: seoul) == december2026(28, 10, 0))
        #expect(ten.endDate(startingAt: december2026(28, 10, 0), calendar: seoul) == december2026(29, 10, 0))
        #expect(ten.endDate(startingAt: december2026(28, 18, 0), calendar: seoul) == december2026(29, 10, 0))
    }

    @Test func endTextNamesTheDay() {
        let now = december2026(28, 18, 0)
        #expect(EndTimeText.dayAndTime(december2026(28, 20, 0), now: now, calendar: seoul, locale: koreanLocale) == "오늘 오후 8:00")
        #expect(EndTimeText.dayAndTime(december2026(29, 10, 0), now: now, calendar: seoul, locale: koreanLocale) == "내일 오전 10:00")
        #expect(EndTimeText.dayAndTime(december2026(31, 10, 0), now: now, calendar: seoul, locale: koreanLocale) == "12월 31일 오전 10:00")
    }

    @Test func timeFollowsTheClockStyleOfTheLocale() {
        let day = Locale(identifier: "ko_KR@hours=h23")
        #expect(EndTimeText.timeOfDay(december2026(28, 20, 0), calendar: seoul, locale: day) == "20:00")
    }

    @Test func titles() {
        #expect(KeepAwakeDuration.minutes(120).title(locale: koreanLocale) == "2시간")
        #expect(KeepAwakeDuration.minutes(90).title(locale: koreanLocale) == "1시간 30분")
        #expect(KeepAwakeDuration.minutes(30).title(locale: koreanLocale) == "30분")
    }
}
