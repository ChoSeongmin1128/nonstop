import AppKit
import SwiftUI

@MainActor
final class ApprovalGuideWindowController {
    private static let approvalCheckInterval = Duration.seconds(1)

    private let cardPanel = FloatingMaterialPanel(title: String(localized: "백그라운드 활동 허용"), level: .floating)
    private let rowHighlightPanel = ClickThroughPanel(level: .floating)
    private let rowPointing = ApprovalGuideRowPointing()
    private let checkApproval: () -> Bool
    private let onBack: () -> Void
    private let onApproved: () -> Void
    private let onSystemSettingsClosed: () -> Void
    private let showRow: () -> Void
    private var followTask: Task<Void, Never>?

    init(checkApproval: @escaping () -> Bool, showRow: @escaping () -> Void, onBack: @escaping () -> Void, onApproved: @escaping () -> Void, onSystemSettingsClosed: @escaping () -> Void) {
        self.checkApproval = checkApproval
        self.onBack = onBack
        self.onApproved = onApproved
        self.onSystemSettingsClosed = onSystemSettingsClosed
        self.showRow = showRow
    }

    func show(flyingFrom panelFrame: CGRect) {
        close()
        let cardSize = cardPanel.setContent(ApprovalGuideCardContainer(rowPointing: rowPointing, goBack: onBack, showRow: { [weak self] in self?.showRowAgain() }))
        cardPanel.onEscapeKey = onBack
        cardPanel.setFrame(CGRect(x: panelFrame.maxX - cardSize.width, y: panelFrame.maxY - cardSize.height, width: cardSize.width, height: cardSize.height), display: true)
        cardPanel.orderFrontRegardless()
        rowHighlightPanel.contentView = NSHostingView(rootView: ApprovalGuideRowHighlightView())
        rowPointing.start()
        followTask = Task { [weak self] in await self?.followSystemSettingsUntilApproved() }
    }

    func close() {
        followTask?.cancel()
        followTask = nil
        rowPointing.stop()
        for panel in [cardPanel, rowHighlightPanel] {
            panel.orderOut(nil)
            panel.contentView = nil
        }
    }

    private func followSystemSettingsUntilApproved() async {
        var hasReachedSystemSettings = false
        var lastApprovalCheck = ContinuousClock.now
        while !Task.isCancelled {
            var isSystemSettingsMoving = false
            switch SystemSettingsWindowLocator.currentWindowState() {
            case .inFront(let settingsWindow):
                let placement = placement(besideWindow: settingsWindow.frame)
                if hasReachedSystemSettings { isSystemSettingsMoving = placement.cardFrame != cardPanel.frame } else { await flyCard(to: placement.cardFrame) }
                guard !Task.isCancelled else { return }
                hasReachedSystemSettings = true
                moveCardAndRowHighlight(to: placement, settingsWindow: settingsWindow)
            case .notInFront where hasReachedSystemSettings:
                cardPanel.orderOut(nil)
                rowHighlightPanel.orderOut(nil)
            case .systemSettingsNotRunning where hasReachedSystemSettings:
                let isApproved = checkApproval()
                close()
                return isApproved ? onApproved() : onSystemSettingsClosed()
            case .notInFront, .systemSettingsNotRunning: break
            }
            if !isSystemSettingsMoving, ContinuousClock.now - lastApprovalCheck >= Self.approvalCheckInterval {
                lastApprovalCheck = .now
                if checkApproval() {
                    close()
                    return onApproved()
                }
            }
            // 창을 끄는 동안에는 화면 주사율에 맞춰 따라감
            try? await Task.sleep(for: isSystemSettingsMoving ? .milliseconds(16) : .milliseconds(100))
        }
    }

    private func placement(besideWindow windowFrame: CGRect) -> ApprovalGuidePlacement {
        let screen = NSScreen.screens.max { $0.frame.overlapArea(with: windowFrame) < $1.frame.overlapArea(with: windowFrame) }
        return ApprovalGuidePlacement(cardSize: cardPanel.frame.size, windowFrame: windowFrame, visibleScreenFrame: screen?.visibleFrame ?? windowFrame)
    }

    private func flyCard(to frame: CGRect) async {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        await NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.55
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
            cardPanel.animator().setFrame(frame, display: true)
        }
    }

    private func moveCardAndRowHighlight(to placement: ApprovalGuidePlacement, settingsWindow: SystemSettingsWindow) {
        rowPointing.settingsWindow = settingsWindow
        cardPanel.setFrame(placement.cardFrame, display: true)
        rowHighlightPanel.setFrame(ApprovalGuideRowHighlightView.frame(inWindow: settingsWindow.frame), display: true)
        if !cardPanel.isVisible { cardPanel.orderFrontRegardless() }
        if rowPointing.canPointAtRow { rowHighlightPanel.orderFrontRegardless() } else { rowHighlightPanel.orderOut(nil) }
    }

    private func showRowAgain() {
        showRow()
        rowPointing.start()
    }
}

private extension CGRect {
    func overlapArea(with other: CGRect) -> CGFloat {
        let overlap = intersection(other)
        return overlap.width * overlap.height
    }
}
