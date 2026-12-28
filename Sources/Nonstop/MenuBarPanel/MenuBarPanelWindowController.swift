import AppKit
import SwiftUI

@MainActor
final class MenuBarPanelWindowController: NSObject, NSWindowDelegate {
    private let panel = FloatingMaterialPanel(title: "Nonstop", level: .statusBar)
    private let menuBarItemFrame: () -> CGRect
    private let onUserDismissal: () -> Void
    private var outsideClickMonitor: Any?
    private var pressTracker = MenuBarItemPressTracker()
    private(set) var isOpen = false

    init(menuBarItemFrame: @escaping () -> CGRect, onUserDismissal: @escaping () -> Void) {
        self.menuBarItemFrame = menuBarItemFrame
        self.onUserDismissal = onUserDismissal
        super.init()
        panel.delegate = self
        panel.onEscapeKey = onUserDismissal
    }

    var frame: CGRect { panel.frame }
    var hasClosedWithCurrentClick: Bool { pressTracker.hasClosedPanel(withInput: MenuBarItemPressTracker.currentInputNumber()) }

    func open(_ content: some View, visibleScreenFrame: CGRect) {
        // 화면이 둘 이상이면 아이콘 틀이 쓰는 화면을 따라 옮겨 가므로, 열 때의 틀을 계속 씀
        let menuBarItemFrame = menuBarItemFrame()
        pressTracker.panelDidOpen(byInput: MenuBarItemPressTracker.currentInputNumber(), itemFrame: menuBarItemFrame)
        func placePanel(contentSize: CGSize) {
            panel.setFrame(MenuBarPanelPlacement.panelFrame(panelSize: contentSize, menuBarItemFrame: menuBarItemFrame, visibleScreenFrame: visibleScreenFrame), display: true)
        }
        placePanel(contentSize: panel.setContent(content.frame(width: LayoutMetrics.panelWidth), onContentSizeChange: placePanel))
        isOpen = true
        panel.makeKeyAndOrderFront(nil)
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            MainActor.assumeIsolated { self?.mouseWasPressedOutsidePanel(event) }
        }
    }

    func close() {
        isOpen = false
        outsideClickMonitor.map(NSEvent.removeMonitor)
        outsideClickMonitor = nil
        panel.orderOut(nil)
        panel.contentView = nil
    }

    func menuBarItemWasPressed() {
        let inputNumber = MenuBarItemPressTracker.currentInputNumber()
        guard isOpen, pressTracker.closesPanel(pressingItemWithInput: inputNumber) else { return }
        pressTracker.panelDidClose(byPressingItemWithInput: inputNumber)
        dismiss()
    }

    func windowDidResignKey(_ notification: Notification) {
        let isPressingMenuBarItem = NSEvent.pressedMouseButtons != 0 && pressTracker.isOnItem(NSEvent.mouseLocation)
        if !isPressingMenuBarItem { dismiss() }
    }

    private func mouseWasPressedOutsidePanel(_ event: NSEvent) {
        guard pressTracker.isOnItem(NSEvent.mouseLocation) else { return dismiss() }
        if event.type == .leftMouseDown { menuBarItemWasPressed() }
    }

    private func dismiss() { if isOpen { onUserDismissal() } }
}
