import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct MenuBarPanelTests {
    private let visibleScreenFrame = CGRect(x: 0, y: 60, width: 1920, height: 1109)

    private func panelFrame(menuBarItemX: CGFloat, height: CGFloat = 300, visibleScreenFrame: CGRect? = nil) -> CGRect {
        let visible = visibleScreenFrame ?? self.visibleScreenFrame
        return MenuBarPanelPlacement.panelFrame(
            panelSize: CGSize(width: LayoutMetrics.panelWidth, height: height),
            menuBarItemFrame: CGRect(x: menuBarItemX, y: visible.maxY, width: 38, height: 31),
            visibleScreenFrame: visible
        )
    }

    @Test func panelHangsBelowTheMenuBarItem() {
        #expect(panelFrame(menuBarItemX: 1000) == CGRect(x: 1000, y: 1169 - 6 - 300, width: 308, height: 300))
    }

    @Test func panelKeepsItsTopWhenItGrows() {
        #expect(panelFrame(menuBarItemX: 1000, height: 340).maxY == panelFrame(menuBarItemX: 1000).maxY)
    }

    @Test func panelStaysInsideTheScreen() {
        #expect(panelFrame(menuBarItemX: 1880).maxX == 1920 - LayoutMetrics.inset)
        #expect(panelFrame(menuBarItemX: -10).minX == LayoutMetrics.inset)
        #expect(panelFrame(menuBarItemX: 1000, height: 2000).minY == visibleScreenFrame.minY)
        let screenOnTheLeft = CGRect(x: -1440, y: 200, width: 1440, height: 875)
        #expect(panelFrame(menuBarItemX: -40, visibleScreenFrame: screenOnTheLeft).maxX == -LayoutMetrics.inset)
    }

    @Test func panelReportsItsNewSizeWhenTheCustomEndTimeAppears() async throws {
        let model = makeModelWithTemporarySettings()
        let panel = FloatingMaterialPanel(title: "Nonstop", level: .normal)
        var latestSize = CGSize.zero
        let initialSize = panel.setContent(MenuBarPanelView(model: model, openSettings: {}, openApprovalSettings: {}).frame(width: LayoutMetrics.panelWidth)) { latestSize = $0 }
        panel.setContentSize(initialSize)
        model.selectedDuration = .untilDate(.now + 180 * 60)
        try await Task.sleep(for: .milliseconds(300))
        #expect(latestSize.width == initialSize.width)
        #expect(latestSize.height > initialSize.height)
        #expect(!panel.isVisible)
    }

    @Test func escapeKeyIsReported() throws {
        let panel = FloatingMaterialPanel(title: "Nonstop", level: .normal)
        var escapeCount = 0
        panel.onEscapeKey = { escapeCount += 1 }
        let escapeKeyDown = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            characters: "\u{1b}", charactersIgnoringModifiers: "\u{1b}", isARepeat: false, keyCode: 53
        ))
        panel.sendEvent(escapeKeyDown)
        #expect(escapeCount == 1)
    }

    private func finishPendingTasks() async { for _ in 0..<20 { await Task.yield() } }

    private func savePanelSnapshot(_ name: String, prepare: (AppModel, FakeHelperConnection) async -> Void) async throws {
        let helper = FakeHelperConnection()
        let model = makeModelWithTemporarySettings(helper: helper)
        await prepare(model, helper)
        await finishPendingTasks()
        try saveSnapshot("panel-\(name)", MenuBarPanelView(model: model, openSettings: {}, openApprovalSettings: {}).frame(width: LayoutMetrics.panelWidth).environment(\.controlActiveState, .key))
    }

    private func cutOffByLowBattery(_ model: AppModel, _ helper: FakeHelperConnection, batteryPercent: Int = 20) async {
        helper.status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]
        helper.status.automaticOffReason = .lowBattery
        helper.status.batteryPercent = batteryPercent
        model.changeSettings { $0.animatesMenuBarIcon.toggle() }
        await finishPendingTasks()
    }

    @Test(.savesPicturesOnly) func panelSnapshots() async throws {
        try await savePanelSnapshot("off") { _, _ in }
        try await savePanelSnapshot("on-indefinitely") { model, _ in model.turnOn() }
        try await savePanelSnapshot("on-until-custom-time") { model, _ in model.turnOnUntilCustomEnd() }
        try await savePanelSnapshot("off-with-custom-time") { model, _ in model.selectedDuration = .untilDate(.now + 180 * 60) }
        try await savePanelSnapshot("off-due-to-low-battery") { model, helper in await cutOffByLowBattery(model, helper) }
        try await savePanelSnapshot("off-below-half-battery") { model, helper in
            await cutOffByLowBattery(model, helper, batteryPercent: 8)
        }
        try await savePanelSnapshot("on-despite-low-battery") { model, helper in
            await cutOffByLowBattery(model, helper)
            model.keepOnDespiteLowBattery()
        }
        try await savePanelSnapshot("approval-needed") { model, helper in
            helper.approval = .needed
            model.turnOn()
        }
        try await savePanelSnapshot("error") { model, _ in model.errorMessage = HelperConnectionError.notConnected.localizedDescription }
        try await savePanelSnapshot("many-durations") { model, _ in
            model.changeSettings { $0.panelDurations += [.minutes(90), .untilClockTime(ClockTime(hour: 10, minute: 0))] }
            model.turnOn(for: .minutes(90))
        }
        try await savePanelSnapshot("more-durations-than-fit") { model, _ in
            model.changeSettings { $0.panelDurations += [.minutes(90), .minutes(150), .untilClockTime(ClockTime(hour: 10, minute: 0)), .untilClockTime(ClockTime(hour: 22, minute: 30))] }
        }
    }
}
