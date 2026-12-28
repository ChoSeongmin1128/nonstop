import AppKit
import NonstopCore
import Observation

@MainActor
final class MenuBarIconController: NSObject {
    private let button: NSStatusBarButton
    private let model: AppModel
    private let animator: MenuBarIconAnimator

    init(button: NSStatusBarButton, model: AppModel) {
        self.button = button
        self.model = model
        animator = MenuBarIconAnimator { [weak button] image in button?.image = image }
        super.init()
        animator.isDisplayAsleep = CGDisplayIsAsleep(CGMainDisplayID()) != 0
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
        button.setAccessibilityLabel(model.status.isOn ? "Nonstop, 켜짐" : "Nonstop, 꺼짐")
    }

    @objc private func displaysDidSleep() { animator.isDisplayAsleep = true }
    @objc private func displaysDidWake() { animator.isDisplayAsleep = false }
}
