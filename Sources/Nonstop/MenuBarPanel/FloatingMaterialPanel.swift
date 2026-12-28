import AppKit
import Carbon.HIToolbox
import SwiftUI

final class FloatingMaterialPanel: NSPanel {
    var onEscapeKey: () -> Void = {}

    init(title: String, level: NSWindow.Level) {
        super.init(contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: true)
        self.title = title
        self.level = level
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        for button in [ButtonType.closeButton, .miniaturizeButton, .zoomButton] { standardWindowButton(button)?.isHidden = true }
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == kVK_Escape { onEscapeKey() } else { super.sendEvent(event) }
    }

    // 돌려주는 값은 내용에 맞는 창 크기
    func setContent(_ content: some View, onContentSizeChange: @escaping (CGSize) -> Void = { _ in }) -> CGSize {
        let materialView = NSVisualEffectView()
        materialView.material = .popover
        materialView.state = .active
        let hostingView = NSHostingView(rootView: content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGSize.self, of: \.size, action: onContentSizeChange)
            .frame(maxHeight: .infinity, alignment: .top))
        hostingView.safeAreaRegions = []
        hostingView.sizingOptions = .intrinsicContentSize
        hostingView.autoresizingMask = [.width, .height]
        materialView.addSubview(hostingView)
        contentView = materialView
        return hostingView.fittingSize
    }
}
