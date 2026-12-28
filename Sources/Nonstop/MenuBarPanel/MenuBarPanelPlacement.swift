import CoreGraphics

enum MenuBarPanelPlacement {
    static let gapBelowMenuBar: CGFloat = 6

    static func panelFrame(panelSize: CGSize, menuBarItemFrame: CGRect, visibleScreenFrame: CGRect) -> CGRect {
        let leftmost = visibleScreenFrame.minX + LayoutMetrics.inset
        let rightmost = visibleScreenFrame.maxX - LayoutMetrics.inset - panelSize.width
        let top = min(menuBarItemFrame.minY, visibleScreenFrame.maxY) - gapBelowMenuBar
        let origin = CGPoint(x: max(min(menuBarItemFrame.minX, rightmost), leftmost), y: max(top - panelSize.height, visibleScreenFrame.minY))
        return CGRect(origin: origin, size: panelSize)
    }
}
