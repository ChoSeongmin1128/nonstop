import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

struct ScheduledWakeDecisionTests {
    private let morning = ClockTime(hour: 6, minute: 30)

    private func scenario(_ scheduledWakes: [ScheduledWake]) -> KeepAwakeScenario {
        var settings = NonstopSettings()
        settings.scheduledWakes = scheduledWakes
        return KeepAwakeScenario(settings: settings)
    }

    @Test func nearestTwoWakesAcrossWeekdays() {
        let monday = december2026(28, 18, 0)
        func dates(_ scheduledWakes: [ScheduledWake], after now: Date = monday) -> [Date] {
            UpcomingWake.nearest(2, in: scheduledWakes, after: now, calendar: seoul).map(\.date)
        }
        #expect(dates([ScheduledWake(time: morning, weekdays: Weekday.workdays)]) == [december2026(29, 6, 30), december2026(30, 6, 30)])
        #expect(dates([ScheduledWake(time: morning, weekdays: [.monday])], after: december2026(21, 6, 29)) == [december2026(21, 6, 30), december2026(28, 6, 30)])
        #expect(dates([ScheduledWake(time: morning, weekdays: [.monday])], after: december2026(21, 6, 30)).first == december2026(28, 6, 30))
        let saturday = ScheduledWake(time: ClockTime(hour: 9, minute: 0), weekdays: [.saturday])
        #expect(dates([saturday, ScheduledWake(time: morning, weekdays: [.friday])], after: december2026(24, 12, 0)) == [december2026(25, 6, 30), december2026(26, 9, 0)])
        #expect(dates([ScheduledWake(time: morning, weekdays: Weekday.workdays, isEnabled: false), ScheduledWake(time: morning, weekdays: [])]).isEmpty)
    }

    @Test func turnsOnAtTheScheduledTimeForTheConfiguredMinutes() throws {
        var scenario = scenario([ScheduledWake(time: morning, weekdays: Weekday.workdays)])
        try scenario.changeSettings { $0.durationAfterScheduledWake = .minutes(45) }
        #expect(scenario.decision.nextDecisionDate == december2026(29, 6, 30))
        scenario.now = december2026(29, 6, 30)
        scenario.decide()
        #expect(scenario.status.keepAwakeReasons == [KeepAwakeReason(.scheduledWake(morning), endsAt: december2026(29, 7, 15))])
        #expect(scenario.decision.hasJustWokenOnSchedule)
        #expect(scenario.decision.scheduledWakeResults.map(\.event) == [.wokeOnSchedule(morning, succeeded: true)])
        #expect(scenario.decision.upcomingWakes.map(\.date) == [december2026(30, 6, 30), december2026(31, 6, 30)])
        scenario.decide()
        #expect(scenario.decision.scheduledWakeResults.isEmpty)
        scenario.pass(minutes: 45)
        #expect(!scenario.isOn)
    }

    @Test func indefiniteDurationKeepsOnUntilTurnedOffOrLimited() throws {
        var scenario = scenario([ScheduledWake(time: morning, weekdays: Weekday.workdays)])
        try scenario.changeSettings { $0.durationAfterScheduledWake = .indefinite }
        scenario.now = december2026(29, 6, 30)
        scenario.decide()
        #expect(scenario.status.keepAwakeReasons == [KeepAwakeReason(.scheduledWake(morning))])
        scenario.pass(minutes: 600)
        #expect(scenario.isOn)
        scenario.conditions.batteryPercent = 20
        scenario.decide()
        #expect(scenario.status.automaticOffReason == .lowBattery)
    }

    @Test(arguments: [(60.0, true), (61.0, false)])
    func wakeLaterThanTheToleranceIsAFailure(secondsLate: Double, succeeds: Bool) {
        var scenario = scenario([ScheduledWake(time: morning, weekdays: Weekday.workdays)])
        scenario.now = december2026(29, 6, 30).addingTimeInterval(secondsLate)
        scenario.decide()
        #expect(scenario.decision.scheduledWakeResults.map(\.event) == [.wokeOnSchedule(morning, succeeded: succeeds)])
        #expect(scenario.decision.scheduledWakeResults.map(\.date) == [december2026(29, 6, 30)])
        #expect(scenario.isOn == succeeds)
    }

    @Test func onlyReservedWakesAreReportedAfterALongSleep() {
        var scenario = scenario([ScheduledWake(time: morning, weekdays: Weekday.workdays)])
        scenario.now = december2026(31, 12, 0)
        scenario.decide()
        #expect(scenario.decision.scheduledWakeResults.map(\.date) == [december2026(29, 6, 30), december2026(30, 6, 30)])
    }

    @Test func scheduledWakeRespectsLowBattery() {
        var scenario = scenario([ScheduledWake(time: morning, weekdays: Weekday.workdays)])
        scenario.now = december2026(29, 6, 30)
        scenario.changeConditions { $0.batteryPercent = 15 }
        #expect(!scenario.isOn)
        #expect(scenario.status.automaticOffReason == .lowBattery)
    }
}
