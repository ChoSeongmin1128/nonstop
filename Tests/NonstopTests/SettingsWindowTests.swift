import AppKit
import NonstopCore
import Observation
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
@Observable
private final class FakeWiFiNetworkAccess: WiFiNetworkAccess {
    var locationPermission: LocationPermission
    var networkNameWhenAllowed: String?
    var permissionRequestCount = 0

    init(_ locationPermission: LocationPermission, networkNameWhenAllowed: String? = "Office") {
        self.locationPermission = locationPermission
        self.networkNameWhenAllowed = networkNameWhenAllowed
    }

    var connectedNetworkName: String? { locationPermission == .allowed ? networkNameWhenAllowed : nil }
    func requestLocationPermission() { permissionRequestCount += 1 }
    func openLocationPermissionSettings() {}
}

private let tenOClock = KeepAwakeDuration.untilClockTime(ClockTime(hour: 10, minute: 0))
private let weekdayMorning = ScheduledWake(id: "weekday", time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)
private let weekendMorning = ScheduledWake(id: "weekend", time: ClockTime(hour: 9, minute: 0), weekdays: Weekday.weekend, isEnabled: false)

@MainActor
struct LowBatteryPercentInputTests {
    @Test(arguments: [("20", 20), (" 35 ", 35), ("50%", 50), ("1", 1), ("99", 99)])
    func acceptsWholeNumbersInRange(typedText: String, percent: Int) {
        #expect(LowBatteryPercentDraft.percent(fromTypedText: typedText) == percent)
    }

    @Test(arguments: ["", " ", "abc", "0", "100", "-5", "12.5", "99999999999999999999", "이십"])
    func rejectsEverythingElse(typedText: String) {
        #expect(LowBatteryPercentDraft.percent(fromTypedText: typedText) == nil)
    }

    @Test func draggingReportsOnePercentToSaveWhenReleased() {
        var draft = LowBatteryPercentDraft(percent: 20)
        draft.startDragging()
        #expect([21.2, 30.7, 44.6].compactMap { draft.moveSlider(to: $0) }.isEmpty)
        #expect(draft.percent == 45)
        #expect(draft.finishDragging() == 45)
        #expect(draft.moveSlider(to: 46) == 46)
    }
}

@MainActor
struct PanelDurationSettingTests {
    @Test func sameDurationIsNotAddedTwice() {
        var settings = NonstopSettings()
        settings.addPanelDuration(HoursAndMinutesDraft(hoursText: "", minutesText: "120").duration!)
        settings.addPanelDuration(tenOClock)
        settings.addPanelDuration(tenOClock)
        #expect(settings.panelDurations == [.indefinite, .minutes(120), tenOClock])
    }

    @Test func durationsStayInOrder() {
        var settings = NonstopSettings()
        settings.addPanelDuration(tenOClock)
        settings.addPanelDuration(.untilClockTime(ClockTime(hour: 7, minute: 0)))
        settings.addPanelDuration(.minutes(30))
        #expect(settings.panelDurations == [.indefinite, .minutes(30), .minutes(120), .untilClockTime(ClockTime(hour: 7, minute: 0)), tenOClock])
    }

    @Test func indefiniteCannotBeRemoved() {
        var settings = NonstopSettings()
        settings.removePanelDuration(.indefinite)
        settings.removePanelDuration(.minutes(120))
        #expect(settings.panelDurations == [.indefinite])
    }

    @Test func hoursAndMinutesInput() {
        #expect(HoursAndMinutesDraft(hoursText: "1", minutesText: "30").duration == .minutes(90))
        #expect(HoursAndMinutesDraft(hoursText: "3").duration == .minutes(180))
        for (hoursText, minutesText) in [("", ""), ("0", "0"), ("a", "10"), ("-1", "90"), ("99999999999", "")] {
            #expect(HoursAndMinutesDraft(hoursText: hoursText, minutesText: minutesText).duration == nil)
        }
        let longest = HoursAndMinutesDraft(hoursText: "2147483647", minutesText: "2147483647").duration
        #expect(longest?.endDate(startingAt: .now) != nil)
    }

    @Test func endTimeCaption() {
        #expect(tenOClock.panelCaption == "다음에 돌아오는 \(ClockTime(hour: 10, minute: 0).displayText())까지")
        #expect(KeepAwakeDuration.minutes(120).panelCaption == nil)
    }
}

@MainActor
struct WiFiNetworkNameEntryTests {
    @Test func firstUseAsksForPermissionThenFillsInTheConnectedNetwork() {
        let wifiNetworkAccess = FakeWiFiNetworkAccess(.notRequested)
        let entry = WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess)
        #expect(wifiNetworkAccess.permissionRequestCount == 0)
        entry.startEditing()
        #expect(wifiNetworkAccess.permissionRequestCount == 1)
        #expect(entry.isEditing && entry.typedText.isEmpty)
        wifiNetworkAccess.locationPermission = .allowed
        entry.fillInConnectedNetworkIfEmpty()
        #expect(entry.networkName == "Office")
    }

    @Test func permissionResultKeepsWhatWasTyped() {
        let wifiNetworkAccess = FakeWiFiNetworkAccess(.notRequested)
        let entry = WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess)
        entry.startEditing()
        entry.typedText = " Home "
        wifiNetworkAccess.locationPermission = .allowed
        entry.fillInConnectedNetworkIfEmpty()
        #expect(entry.networkName == "Home")
    }

    @Test(arguments: [(LocationPermission.allowed, "Office"), (.denied, "")])
    func decidedPermissionIsNotRequestedAgain(locationPermission: LocationPermission, filledInName: String) {
        let wifiNetworkAccess = FakeWiFiNetworkAccess(locationPermission)
        let entry = WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess)
        entry.startEditing()
        #expect(wifiNetworkAccess.permissionRequestCount == 0)
        #expect(entry.networkName == filledInName)
    }

    @Test func sameNetworkIsNotAddedTwice() {
        var settings = NonstopSettings()
        settings.addWiFiAutoOnRule(for: "Office")
        settings.addWiFiAutoOnRule(for: "Office")
        settings.addWiFiAutoOnRule(for: "")
        #expect(settings.wifiAutoOnRules.map(\.networkName) == ["Office"])
    }
}

@MainActor
struct ScheduledWakeDraftTests {
    @Test func wakeWithoutWeekdaysIsNotSaved() {
        var settings = NonstopSettings()
        var draft = ScheduledWakeDraft(newWakeAt: ClockTime(hour: 6, minute: 30))
        #expect(!draft.canSave)
        draft.save(to: &settings)
        #expect(settings.scheduledWakes.isEmpty)
        draft.weekdays = [.monday]
        draft.save(to: &settings)
        #expect(settings.scheduledWakes.map(\.weekdays) == [[.monday]])
    }

    @Test func editingKeepsTheSwitchAndSortsByTime() {
        var settings = NonstopSettings()
        settings.scheduledWakes = [weekdayMorning, weekendMorning]
        var draft = ScheduledWakeDraft(editing: weekendMorning)
        draft.time = ClockTime(hour: 5, minute: 0)
        draft.save(to: &settings)
        #expect(settings.scheduledWakes.map(\.id) == ["weekend", "weekday"])
        #expect(settings.scheduledWakes[0].isEnabled == false)
    }
}

@MainActor
struct HistoryTextTests {
    @Test func entriesAreGroupedByDayNewestFirst() {
        let entries = [(27, 5, 2), (28, 0, 10), (27, 22, 41), (26, 9, 0)].map { HistoryEntry(date: december2026($0, $1, $2), event: .turnedOff(nil)) }
        let days = HistoryDay.newestFirst(from: entries, now: december2026(28, 2, 0), calendar: seoul, locale: koreanLocale)
        #expect(days.map(\.title) == ["오늘", "어제", "12월 26일 토요일"])
        #expect(days[1].entries.map(\.date) == [december2026(27, 22, 41), december2026(27, 5, 2)])
    }

    @Test func dayInAnotherYearShowsTheYear() {
        let nextYear = seoul.date(byAdding: .day, value: 10, to: december2026(28, 2, 0))!
        let entry = HistoryEntry(date: december2026(27, 5, 2), event: .turnedOff(nil))
        #expect(HistoryDay.newestFirst(from: [entry], now: nextYear, calendar: seoul, locale: koreanLocale).map(\.title) == ["2026년 12월 27일 일요일"])
    }

    @Test func entryTexts() {
        let date = december2026(27, 5, 2)
        func texts(_ event: HistoryEntry.Event) -> [String?] {
            let entry = HistoryEntry(date: date, event: event)
            return [entry.title, entry.detailText(calendar: seoul, locale: koreanLocale)]
        }
        #expect(texts(.turnedOn(KeepAwakeReason(.turnedOnByUser, endsAt: date.addingTimeInterval(7200)))) == ["켜짐", "수동, 2시간"])
        #expect(texts(.turnedOn(KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드")))) == ["켜짐", "Claude, 야간 빌드"])
        #expect(texts(.turnedOff(.lowBattery)) == ["꺼짐", "배터리 부족"])
        #expect(texts(.turnedOff(nil)) == ["꺼짐", nil])
        #expect(texts(.wokeOnSchedule(ClockTime(hour: 6, minute: 30), succeeded: true)) == ["깨우기", "오전 6:30 예약"])
        #expect(texts(.wokeOnSchedule(ClockTime(hour: 6, minute: 30), succeeded: false)) == ["깨우기 실패", "오전 6:30 예약"])
        #expect(texts(.sleptDespiteBeingOn) == ["잠자기", "Nonstop 켜짐"])
    }
}

@MainActor
@Suite(.serialized)
struct SettingsWindowTests {
    private let model = makeModelWithTemporarySettings()
    private let window: NSWindow
    private let tabViewController: SettingsTabViewController

    init() throws {
        window = SettingsWindowController(model: model, wifiNetworkAccess: FakeWiFiNetworkAccess(.notRequested)).window
        tabViewController = try #require(window.contentViewController as? SettingsTabViewController)
    }

    private var windowFitsSelectedTab: Bool {
        guard let contentHeight = tabViewController.contentHeights[tabViewController.selectedTab] else { return false }
        return (0..<1).contains(window.contentLayoutRect.height - contentHeight)
    }

    private func waitForLayout() { RunLoop.main.run(until: .now + 0.3) }

    private func waitUntil(_ isSatisfied: () -> Bool) {
        let deadline = Date.now + 5
        while !isSatisfied(), Date.now < deadline { RunLoop.main.run(until: .now + 0.05) }
    }

    private func select(_ tab: SettingsTab) {
        tabViewController.selectedTab = tab
        waitForLayout()
    }

    @Test func contentFillsTheWindowFromTheStart() throws {
        let contentSize = try #require(window.contentView).frame.size
        #expect(contentSize == window.contentLayoutRect.size)
        waitForLayout()
        #expect(window.contentView?.frame.size == contentSize)
        #expect(windowFitsSelectedTab)
    }

    @Test func windowTitleAndHeightFollowTheSelectedTab() {
        #expect(!window.isVisible)
        waitUntil { windowFitsSelectedTab }
        #expect(windowFitsSelectedTab)
        #expect(window.toolbar?.items.map(\.label) == ["일반", "시간", "화면", "배터리", "자동화", "깨우기", "기록"])
        let windowTop = window.frame.maxY
        for tab in SettingsTab.allCases {
            select(tab)
            waitUntil { windowFitsSelectedTab }
            #expect(window.title == tab.title)
            #expect(windowFitsSelectedTab)
            #expect(window.frame.maxY == windowTop)
        }
    }

    @Test(arguments: SettingsTab.allCases)
    func contentIsNotSqueezedWhenTheWindowIsSlightlyShorter(tab: SettingsTab) throws {
        select(tab)
        waitUntil { windowFitsSelectedTab }
        let contentHeight = try #require(tabViewController.contentHeights[tab])
        // 처음 줄인 높이는 창이 되돌릴 수 있어 두 번 줄임
        for missingHeight in [1.0, 2.0] {
            window.setContentSize(CGSize(width: SettingsTabContent.width, height: contentHeight.rounded(.down) - missingHeight))
            waitForLayout()
        }
        #expect(window.contentLayoutRect.height < contentHeight)
        #expect(tabViewController.contentHeights[tab] == contentHeight)
    }

    @Test(.savesPicturesOnly, arguments: ScreenMode.allCases)
    func screenModesTabInTheRealWindow(mode: ScreenMode) throws {
        model.changeSettings { $0.screenMode = mode }
        select(.screenModes)
        for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            window.appearance = NSAppearance(named: appearance)
            waitForLayout()
            try saveBitmap("settings-window-\(mode)-\(suffix)", of: try #require(window.contentView?.superview))
        }
    }

    @Test func windowGrowsWithItsContentUpToTheLimit() {
        select(.scheduledWakes)
        waitUntil { windowFitsSelectedTab }
        let emptyHeight = window.frame.height
        model.changeSettings { $0.scheduledWakes = [weekdayMorning] }
        waitUntil { window.frame.height > emptyHeight && windowFitsSelectedTab }
        #expect(window.frame.height > emptyHeight)
        #expect(windowFitsSelectedTab)
        model.changeSettings { $0.scheduledWakes = (0..<40).map { ScheduledWake(time: ClockTime(hour: 6, minute: $0), weekdays: Weekday.workdays) } }
        waitUntil { window.contentLayoutRect.height == SettingsFormMetrics.maximumHeight }
        #expect(window.contentLayoutRect.height == SettingsFormMetrics.maximumHeight)
    }

    @Test func choosingIndefiniteWhileTypingALengthKeepsIndefinite() throws {
        select(.scheduledWakes)
        type("90분", into: try #require(editableTextField(in: window)))
        model.changeSettings { $0.durationAfterScheduledWake = .indefinite }
        waitUntil { editableTextField(in: window) == nil }
        waitForLayout()
        #expect(model.settings.durationAfterScheduledWake == .indefinite)
    }

    @Test(arguments: [("35", 35), ("abc", 20), ("150", 20), ("0", 20), ("", 20)])
    func percentFieldSavesOnlyValidNumbersWhenEditingEnds(typedText: String, savedPercent: Int) throws {
        let field = try #require(editableTextField(in: window))
        type(typedText, into: field)
        #expect(model.settings.lowBatteryCutoff.percent == 20)
        window.makeFirstResponder(nil)
        waitUntil { field.stringValue == "\(savedPercent)" && model.settings.lowBatteryCutoff.percent == savedPercent }
        #expect(model.settings.lowBatteryCutoff.percent == savedPercent)
        #expect(field.stringValue == "\(savedPercent)")
    }

    @Test(arguments: [("90분", 90), ("3", 180), ("40시간 34분", 2434), ("가나", 120), ("0", 120)])
    func lengthAfterAScheduledWakeAcceptsHoursAndMinutes(typedText: String, savedMinutes: Int) throws {
        select(.scheduledWakes)
        let field = try #require(editableTextField(in: window))
        #expect(field.stringValue == DurationText.hoursAndMinutes(120))
        type(typedText, into: field)
        window.makeFirstResponder(nil)
        waitUntil { model.settings.durationAfterScheduledWake == .minutes(savedMinutes) && field.stringValue == DurationText.hoursAndMinutes(savedMinutes) }
        #expect(model.settings.durationAfterScheduledWake == .minutes(savedMinutes))
        #expect(field.stringValue == DurationText.hoursAndMinutes(savedMinutes))
    }

    @Test func indefiniteLengthAfterAScheduledWakeHasNoFieldToType() {
        model.changeSettings { $0.durationAfterScheduledWake = .indefinite }
        select(.scheduledWakes)
        #expect(editableTextField(in: window) == nil)
    }

    @Test func switchingTabsSavesThePercentBeingTyped() throws {
        type("41", into: try #require(editableTextField(in: window)))
        select(.history)
        waitUntil { model.settings.lowBatteryCutoff.percent == 41 }
        #expect(model.settings.lowBatteryCutoff.percent == 41)
    }

    @Test(arguments: [(#selector(NSResponder.insertNewline(_:)), ["Home"]), (#selector(NSResponder.cancelOperation(_:)), [])])
    func returnAddsAndEscapeCancelsTheNetworkName(keyCommand: Selector, savedNetworkNames: [String]) throws {
        let wifiNetworkAccess = FakeWiFiNetworkAccess(.denied)
        let entry = WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess)
        entry.startEditing()
        window.contentViewController = NSHostingController(rootView: AutomationTab(model: model, wifiNetworkAccess: wifiNetworkAccess, networkNameEntry: entry).frame(width: SettingsTabContent.width))
        waitForLayout()
        let field = try #require(editableTextField(in: window))
        type("Home", into: field)
        (field.currentEditor() as? NSTextView)?.doCommand(by: keyCommand)
        waitUntil { !entry.isEditing }
        #expect(!entry.isEditing)
        #expect(model.settings.wifiAutoOnRules.map(\.networkName) == savedNetworkNames)
    }

    private func editableTextField(in window: NSWindow) -> NSTextField? {
        func search(_ view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable { return field }
            return view.subviews.lazy.compactMap(search).first
        }
        return window.contentView.flatMap(search)
    }

    private func type(_ text: String, into field: NSTextField) {
        window.makeFirstResponder(field)
        let editor = field.currentEditor() as? NSTextView
        editor?.selectAll(nil)
        editor?.insertText(text, replacementRange: editor?.selectedRange() ?? NSRange())
        waitForLayout()
    }
}

@MainActor
struct SettingsTabSnapshotTests {
    private func saveTab(_ name: String, _ tab: SettingsTab, locationPermission: LocationPermission = .allowed, change: (inout NonstopSettings) -> Void = { _ in }) throws {
        let model = makeModelWithTemporarySettings()
        model.changeSettings(change)
        try saveSnapshot("settings-\(name)", SettingsTabContent(tab: tab, model: model, wifiNetworkAccess: FakeWiFiNetworkAccess(locationPermission)))
    }

    @Test(.savesPicturesOnly) func general() throws {
        try saveTab("general", .general)
        try saveTab("general-cutoff-off", .general) { $0.lowBatteryCutoff.isEnabled = false }
    }

    @Test(.savesPicturesOnly) func durations() throws {
        try saveTab("durations", .durations) { $0.addPanelDuration(tenOClock) }
        let model = makeModelWithTemporarySettings()
        for (name, draft) in [("length", PanelDurationDraft.length(HoursAndMinutesDraft(hoursText: "1", minutesText: "30"))), ("duplicate", .length(HoursAndMinutesDraft(hoursText: "2"))), ("end-time", .endTime(ClockTime(hour: 10, minute: 0)))] {
            try saveSnapshot("settings-durations-\(name)", DurationsTab(model: model, draft: draft).frame(width: SettingsTabContent.width))
        }
    }

    @Test(.savesPicturesOnly) func screenModes() throws {
        try saveTab("screen-modes", .screenModes)
        let model = makeModelWithTemporarySettings()
        model.changeSettings { $0.screenMode = .keepDisplayOn }
        try saveSnapshot("settings-screen-modes-keep-on", ScreenModesTab(model: model).frame(width: SettingsTabContent.width))
    }

    @Test(.savesPicturesOnly) func battery() throws {
        func app(_ name: String, _ path: String, _ usage: Double, isUsedByAgent: Bool = false) -> AppUsageList.AppUsage {
            .init(app: AppBundle(identifier: name, name: name, path: path), averageCPUUsage: usage, isUsedByAgent: isUsedByAgent)
        }
        for (name, isOn) in [("battery-off", false), ("battery-on", true)] {
            let model = makeModelWithTemporarySettings()
            model.changeSettings { $0.slowsAppsToSaveBattery = isOn; $0.neverSlowsAppChosenByUser = isOn ? ["Terminal": true] : [:] }
            model.appUsageList.show([
                app("Terminal", "/System/Applications/Utilities/Terminal.app", 1.38, isUsedByAgent: true), app("Mail", "/System/Applications/Mail.app", 0.09),
                app("Notes", "/System/Applications/Notes.app", 0.004), app("Music", "/System/Applications/Music.app", 0.12),
            ])
            try saveSnapshot("settings-\(name)", SettingsTabContent(tab: .battery, model: model, wifiNetworkAccess: FakeWiFiNetworkAccess(.allowed)))
        }
    }

    @Test(.savesPicturesOnly) func automation() throws {
        try saveTab("automation-empty", .automation)
        for (name, permission) in [("allowed", LocationPermission.allowed), ("denied", .denied), ("not-requested", .notRequested)] {
            try saveTab("automation-\(name)", .automation, locationPermission: permission) { $0.addWiFiAutoOnRule(for: "회사") }
        }
        let wifiNetworkAccess = FakeWiFiNetworkAccess(.allowed)
        let entry = WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess)
        entry.startEditing()
        try saveSnapshot("settings-automation-adding", AutomationTab(model: makeModelWithTemporarySettings(), wifiNetworkAccess: wifiNetworkAccess, networkNameEntry: entry).frame(width: SettingsTabContent.width))
    }

    @Test(.savesPicturesOnly) func scheduledWakes() throws {
        try saveTab("scheduled-wakes-empty", .scheduledWakes)
        try saveTab("scheduled-wakes", .scheduledWakes) { $0.scheduledWakes = [weekdayMorning, weekendMorning] }
        try saveTab("scheduled-wakes-indefinite", .scheduledWakes) {
            $0.scheduledWakes = [weekdayMorning, weekendMorning]
            $0.durationAfterScheduledWake = .indefinite
        }
        let model = makeModelWithTemporarySettings()
        model.changeSettings { $0.scheduledWakes = [weekdayMorning, weekendMorning] }
        try saveSnapshot("settings-scheduled-wakes-editing", ScheduledWakesTab(model: model, draft: ScheduledWakeDraft(editing: weekdayMorning)).frame(width: SettingsTabContent.width))
        try saveSnapshot("settings-scheduled-wakes-adding", ScheduledWakesTab(model: model, draft: ScheduledWakeDraft(newWakeAt: ClockTime(hour: 7, minute: 0))).frame(width: SettingsTabContent.width))
    }

    @Test(.savesPicturesOnly) func history() async throws {
        try saveTab("history-empty", .history)
        let helper = FakeHelperConnection()
        let startOfToday = Calendar.current.startOfDay(for: .now)
        func date(daysAgo: Int, hour: Int, minute: Int) -> Date {
            Calendar.current.date(byAdding: DateComponents(day: -daysAgo, hour: hour, minute: minute), to: startOfToday)!
        }
        helper.history = [
            HistoryEntry(date: date(daysAgo: 0, hour: 0, minute: 10), event: .turnedOn(KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드")))),
            HistoryEntry(date: date(daysAgo: 1, hour: 22, minute: 41), event: .turnedOff(.lowBattery)),
            HistoryEntry(date: date(daysAgo: 1, hour: 6, minute: 30), event: .wokeOnSchedule(ClockTime(hour: 6, minute: 30), succeeded: true)),
            HistoryEntry(date: date(daysAgo: 2, hour: 5, minute: 2), event: .turnedOn(KeepAwakeReason(.turnedOnByUser, endsAt: date(daysAgo: 2, hour: 7, minute: 2)))),
        ]
        let model = makeModelWithTemporarySettings(helper: helper)
        await model.loadHistory()
        try saveSnapshot("settings-history", HistoryTab(model: model).frame(width: SettingsTabContent.width))
    }
}
