import AppKit
import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct PanelDurationClickTests {
    private let helper = FakeHelperConnection()
    private let model: AppModel
    private let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 308, height: 250), styleMask: [.borderless], backing: .buffered, defer: false)

    init() {
        model = makeModelWithTemporarySettings(helper: helper)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: MenuBarPanelView(model: model, openSettings: {}, openApprovalSettings: {}).frame(width: LayoutMetrics.panelWidth))
        window.layoutIfNeeded()
    }

    private func durationControl() throws -> NSSegmentedControl {
        func segmentedControl(in view: NSView) -> NSSegmentedControl? { (view as? NSSegmentedControl) ?? view.subviews.lazy.compactMap(segmentedControl).first }
        return try #require(segmentedControl(in: window.contentView!))
    }

    private func click(_ segment: Int) async throws {
        let control = try durationControl()
        control.selectedSegment = segment
        control.sendAction(control.action, to: control.target)
        await finishPendingTasks()
    }

    private func finishPendingTasks() async {
        for _ in 0..<20 { await Task.yield() }
        window.layoutIfNeeded()
    }

    private func show(_ reasons: [KeepAwakeReason]) async throws {
        try await helper.attachApp(settings: model.settings)
        helper.status.keepAwakeReasons = reasons
        helper.onStatusChange(helper.status)
        await finishPendingTasks()
    }

    @Test func clickingTheSelectedDurationTurnsOnAndStartsOver() async throws {
        #expect(try durationControl().selectedSegment == 0)
        try await click(0)
        #expect(helper.sentCommands == [.turnOn(.indefinite)])
        try await click(1)
        try await click(1)
        #expect(helper.sentCommands.suffix(2) == [.turnOn(.minutes(120)), .turnOn(.minutes(120))])
    }

    @Test func nothingIsSelectedWhenOnlyAnAgentTurnedOn() async throws {
        try await show([KeepAwakeReason(.requestedByAgent(name: "Claude", note: nil), endsAt: .now + 3600)])
        #expect(try durationControl().selectedSegment == -1)
        try await click(0)
        #expect(helper.sentCommands == [.turnOn(.indefinite)])
        #expect(try durationControl().selectedSegment == 0)
    }

    @Test func removingTheDurationInUseShowsItsEndAsCustom() async throws {
        model.turnOn(for: .minutes(120))
        await finishPendingTasks()
        let endDate = try #require(model.status.keepAwakeReasons.first?.endsAt)
        model.changeSettings { $0.panelDurations = [.indefinite] }
        await finishPendingTasks()
        #expect(model.isCustomEndSelected)
        #expect(model.customEndDate(at: .now) == endDate)
    }

    @Test(.savesPicturesOnly) func statusTextSnapshots() async throws {
        let end = Calendar.current.date(bySettingHour: 22, minute: 50, second: 0, of: .now + 86400)!
        let agent = KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드"), endsAt: end), user = KeepAwakeReason(.turnedOnByUser, endsAt: end)
        func save(_ name: String) throws { try saveSnapshot("panel-\(name)", MenuBarPanelView(model: model, openSettings: {}, openApprovalSettings: {}).frame(width: LayoutMetrics.panelWidth).environment(\.controlActiveState, .key)) }
        model.selectedDuration = .minutes(120)
        try await show([user])
        try save("two-hours")
        try await show([agent])
        try save("agent-only")
        helper.status.isKeptOnDespiteLowBattery = true
        try await show([user])
        try save("two-hours-low-battery")
    }
}
