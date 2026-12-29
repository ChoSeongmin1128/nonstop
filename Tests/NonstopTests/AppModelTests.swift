import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct AppModelTests {
    private func finishPendingTasks() async { for _ in 0..<20 { await Task.yield() } }

    @Test func turningOnWithoutHelperApprovalAsksFirstThenTurnsOnAfterApproval() async {
        let helper = FakeHelperConnection()
        helper.approval = .needed
        let model = makeModelWithTemporarySettings(helper: helper)
        model.turnOn()
        await finishPendingTasks()
        #expect(model.isShowingApprovalGuide)
        #expect(helper.sentCommands.isEmpty)
        helper.approval = .granted
        model.refreshHelperApproval()
        await finishPendingTasks()
        #expect(!model.isShowingApprovalGuide)
        #expect(helper.sentCommands == [.turnOn(.indefinite)])
        #expect(model.status.isOn)
    }

    @Test func choosingAScreenModeWhileOffTurnsOn() async {
        let helper = FakeHelperConnection()
        let model = makeModelWithTemporarySettings(helper: helper)
        model.selectScreenMode(.keepDisplayOn)
        await finishPendingTasks()
        #expect(model.settings.screenMode == .keepDisplayOn)
        #expect(helper.sentCommands.last == .turnOn(.indefinite))
    }

    @Test func choosingAScreenModeWhileOnKeepsTheEnd() async {
        let helper = FakeHelperConnection()
        let model = makeModelWithTemporarySettings(helper: helper)
        model.turnOn(for: .minutes(120))
        await finishPendingTasks()
        model.selectScreenMode(.keepDisplayOn)
        await finishPendingTasks()
        #expect(helper.sentCommands.filter { if case .turnOn = $0 { true } else { false } }.count == 1)
    }

    @Test func turningOffAnAppNeverSlowedByDefaultIsRemembered() {
        let model = makeModelWithTemporarySettings()
        let neverSlows = model.neverSlowsBinding(AppBundle(identifier: "com.carriez.rustdesk", name: "RustDesk", path: "/Applications/RustDesk.app"))
        #expect(neverSlows.wrappedValue)
        neverSlows.wrappedValue = false
        #expect(!neverSlows.wrappedValue)
        #expect(model.settings.neverSlowsAppChosenByUser == ["com.carriez.rustdesk": false])
        neverSlows.wrappedValue = true
        #expect(neverSlows.wrappedValue)
    }

    @Test func removingTheSelectedDurationFromThePanelSelectsIndefinite() {
        let model = makeModelWithTemporarySettings()
        model.selectedDuration = .minutes(120)
        model.changeSettings { $0.animatesMenuBarIcon = false }
        #expect(model.selectedDuration == .minutes(120))
        model.changeSettings { $0.panelDurations = [.indefinite] }
        #expect(model.selectedDuration == .indefinite)
        model.selectedDuration = .untilClockTime(ClockTime(hour: 9, minute: 15))
        model.resetSettings()
        #expect(model.selectedDuration == .untilClockTime(ClockTime(hour: 9, minute: 15)))
    }

    @Test func unreadableSettingsAreNotOverwritten() throws {
        let url = makeTemporaryTestFolder().appending(path: "settings.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{".utf8).write(to: url)
        let model = AppModel(settingsFileStore: SettingsFileStore(url: url), helper: FakeHelperConnection())
        #expect(model.errorMessage != nil)
        model.changeSettings { $0.animatesMenuBarIcon = false }
        #expect(try Data(contentsOf: url.deletingLastPathComponent().appending(path: "settings-unreadable.json")) == Data("{".utf8))
        model.resetSettings()
        #expect(try SettingsFileStore(url: url).load() == NonstopSettings())
    }

    @Test(.savesPicturesOnly) func screenModeTilesSnapshot() throws {
        try saveSnapshot("screen-mode-tiles", HStack { ForEach(ScreenMode.allCases) { mode in ScreenModeTile(mode: mode, isSelected: mode == .darkenWhenUnused, isActive: true) {} } }.padding().frame(width: 400))
    }
}
