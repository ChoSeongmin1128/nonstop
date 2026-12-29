import AppKit
import NonstopCore
import Observation

@MainActor
final class MenuBarIconController: NSObject {
    private let button: NSStatusBarButton
    private let model: AppModel
    private let animator: MenuBarIconAnimator
    private var areDisplaysAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0 { didSet { updateAnimatorVisibility() } }
    // Nonstop이 어둡게 하거나 모니터 없이 덮은 동안에는 macOS가 화면 꺼짐을 알리지 않음
    var areDisplaysHidden = false { didSet { updateAnimatorVisibility() } }

    init(button: NSStatusBarButton, model: AppModel) {
        self.button = button
        self.model = model
        let movingIconView = MenuBarMovingIconView(), emptyImage = NSImage(size: MenuBarIconRenderer.imageSize)
        animator = MenuBarIconAnimator { [weak button] image, isMoving in
            let buttonImage = isMoving ? emptyImage : image
            if button?.image !== buttonImage { button?.image = buttonImage }
            movingIconView.show(isMoving ? image : nil)
        }
        super.init()
        movingIconView.cover(button)
        updateAnimatorVisibility()
        let notifications = NSWorkspace.shared.notificationCenter
        notifications.addObserver(self, selector: #selector(displaysDidSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        notifications.addObserver(self, selector: #selector(displaysDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        notifications.addObserver(self, selector: #selector(showCurrentState), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        Task { [weak self, model] in
            for await _ in Observations({ Self.iconState(of: model) }) { self?.showCurrentState() }
        }
    }

    static func iconState(of model: AppModel) -> MenuBarIconAnimator.IconState {
        MenuBarIconAnimator.IconState(
            isOn: model.status.isOn,
            isAnimated: model.settings.animatesMenuBarIcon && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            offStateStyle: model.settings.offStateIconStyle
        )
    }

    @objc private func showCurrentState() {
        animator.show(Self.iconState(of: model))
        button.setAccessibilityLabel(model.status.isOn ? String(localized: "Nonstop, 켜짐") : String(localized: "Nonstop, 꺼짐"))
    }

    private func updateAnimatorVisibility() { animator.isIconHidden = areDisplaysAsleep || areDisplaysHidden }

    @objc private func displaysDidSleep() { areDisplaysAsleep = true }
    @objc private func displaysDidWake() { areDisplaysAsleep = false }
}
