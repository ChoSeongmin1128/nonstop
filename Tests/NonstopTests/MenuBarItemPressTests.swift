import CoreGraphics
import Testing
@testable import Nonstop

struct MenuBarItemPressTests {
    private static let itemFrame = CGRect(x: 2492, y: 1410, width: 44, height: 30)

    private static func openedTracker(byInput inputNumber: UInt32) -> MenuBarItemPressTracker {
        var tracker = MenuBarItemPressTracker()
        tracker.panelDidOpen(byInput: inputNumber, itemFrame: itemFrame)
        return tracker
    }

    @Test func pressingItemAgainClosesPanel() {
        #expect(Self.openedTracker(byInput: 10).closesPanel(pressingItemWithInput: 11))
    }

    @Test func clickThatOpenedPanelDoesNotCloseIt() {
        #expect(!Self.openedTracker(byInput: 10).closesPanel(pressingItemWithInput: 10))
    }

    @Test func clickThatClosedPanelDoesNotReopenIt() {
        var tracker = Self.openedTracker(byInput: 10)
        tracker.panelDidClose(byPressingItemWithInput: 11)
        #expect(tracker.hasClosedPanel(withInput: 11))
        #expect(!tracker.hasClosedPanel(withInput: 12))
    }

    @Test func panelClosedElsewhereCanBeOpenedByAnyInput() {
        #expect(!Self.openedTracker(byInput: 10).hasClosedPanel(withInput: 11))
    }

    @Test(arguments: [(CGPoint(x: 2521, y: 1419), true), (CGPoint(x: 2521, y: 1440), true), (CGPoint(x: 2357, y: 1429), false), (CGPoint(x: 2521, y: 1300), false)])
    func recognizesPressOnItemIncludingTopEdgeOfScreen(location: CGPoint, isOnItem: Bool) {
        #expect(Self.openedTracker(byInput: 10).isOnItem(location) == isOnItem)
    }
}
