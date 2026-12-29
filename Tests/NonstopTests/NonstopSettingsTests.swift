import Foundation
import Testing
@testable import NonstopCore

struct NonstopSettingsTests {
    @Test func batteryLimitStaysInRange() {
        var cutoff = LowBatteryCutoff()
        cutoff.percent = 0
        #expect(cutoff.percent == 1)
        cutoff.percent = 150
        #expect(cutoff.percent == 99)
        cutoff.percent = 30
        #expect(cutoff.extendedPercent == 15)
    }

    @Test func fileRoundTripAndMissingKeys() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "settings.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = SettingsFileStore(url: url)
        #expect(try store.load() == NonstopSettings())
        var settings = NonstopSettings()
        settings.panelDurations.append(.untilClockTime(ClockTime(hour: 10, minute: 0)))
        settings.wifiAutoOnRules = [WiFiAutoOnRule(networkName: "Office")]
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        try store.save(settings)
        #expect(try store.load() == settings)
        try Data(#"{"turnsOffWhenOverheated":false}"#.utf8).write(to: url)
        var expected = NonstopSettings()
        expected.turnsOffWhenOverheated = false
        #expect(try store.load() == expected)
    }

    @Test func screenTurnsBlackWithoutLockingByDefault() {
        let settings = NonstopSettings()
        #expect(settings.screenMode == .darkenWhenUnused)
        #expect(settings.unusedScreen.minutesUntilDark == 10)
        #expect(settings.unusedScreen.darkening == .black)
        #expect(settings.unusedScreen.minutesFromDarkUntilLock == nil)
        #expect(!settings.locksWhenLidOpens)
    }

    @Test func appsNeverSlowedByDefaultCanBeRemovedAndStayRemoved() throws {
        var settings = NonstopSettings()
        #expect(settings.identifiersOfAppsNeverSlowed == AppsNeverSlowedByDefault.identifiers)
        #expect(settings.identifiersOfAppsNeverSlowed.isSuperset(of: ["com.t3tools.t3code", "com.carriez.rustdesk", "io.tailscale.ipn.macsys", "tv.parsec.www"]))
        settings.neverSlowsAppChosenByUser = ["com.carriez.rustdesk": false, "com.apple.Notes": false, "com.figma.Desktop": true]
        let loaded = try JSONDecoder().decode(NonstopSettings.self, from: JSONEncoder().encode(settings))
        #expect(loaded.identifiersOfAppsNeverSlowed == AppsNeverSlowedByDefault.identifiers.subtracting(["com.carriez.rustdesk"]).union(["com.figma.Desktop"]))
        // 나중 버전에서 처음 값에 앱이 더해진 때
        #expect(loaded.identifiersOfAppsNeverSlowed(byDefault: ["com.apple.Notes", "com.apple.mail"]) == ["com.apple.mail", "com.figma.Desktop"])
    }

    @Test func weekdaysText() {
        let time = ClockTime(hour: 6, minute: 30)
        #expect(ScheduledWake(time: time, weekdays: Set(Weekday.allCases)).weekdaysText() == "매일")
        #expect(ScheduledWake(time: time, weekdays: Weekday.workdays).weekdaysText() == "평일")
        #expect(ScheduledWake(time: time, weekdays: Weekday.weekend).weekdaysText() == "주말")
        #expect(ScheduledWake(time: time, weekdays: [.sunday, .monday, .wednesday]).weekdaysText(locale: koreanLocale) == "월, 수, 일")
    }
}
