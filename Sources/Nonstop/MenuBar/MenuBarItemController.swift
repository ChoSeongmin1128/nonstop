import AppKit

@MainActor
final class MenuBarItemController: NSObject {
    private let model: AppModel
    private let openSettings: () -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var iconController: MenuBarIconController?
    private var itemPressMonitor: Any?
    private lazy var panelController = MenuBarPanelWindowController(
        menuBarItemFrame: { [weak self] in self?.statusItem.button?.window?.frame ?? .zero },
        onUserDismissal: { [weak self] in self?.dismissPanel() }
    )
    private lazy var approvalGuideController = ApprovalGuideWindowController(
        checkApproval: { [model] in
            model.refreshHelperApproval()
            return model.helperApproval == .granted
        },
        showRow: { [model] in model.requestHelperApproval() },
        onBack: { [weak self] in self?.openPanel() },
        onApproved: { [weak self] in self?.openPanel() },
        onSystemSettingsClosed: { [model] in model.closeApprovalGuide() }
    )

    var areDisplaysHidden = false { didSet { iconController?.areDisplaysHidden = areDisplaysHidden } }

    init(model: AppModel, openSettings: @escaping () -> Void) {
        self.model = model
        self.openSettings = openSettings
        super.init()
        statusItem.autosaveName = "Nonstop"
        if #available(macOS 27, *) {
            statusItem.expandedInterfaceDelegate = self
        } else {
            statusItem.button?.target = self
            statusItem.button?.action = #selector(itemWasClickedBeforeMacOS27)
        }
        iconController = statusItem.button.map { MenuBarIconController(button: $0, model: model) }
        // macOS 27은 닫혀 있을 때의 왼쪽 클릭만 expandedInterfaceDelegate로 알려 줌
        itemPressMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self, event.window === statusItem.button?.window else { return event }
            if event.type == .leftMouseDown {
                panelController.menuBarItemWasPressed()
                return event
            }
            toggleWithoutPanel()
            return nil
        }
    }

    func toggleWithoutPanel() {
        if model.status.isOn { return model.turnOff() }
        if !model.isOffDueToLowBattery { model.turnOn(for: .indefinite) }
        // 바로 켤 수 없으면 이유와 할 일이 패널에 있음
        if model.isOffDueToLowBattery || model.isShowingApprovalGuide { openPanel() }
    }

    private func openPanel() {
        guard let visibleScreenFrame = (statusItem.button?.window?.screen ?? .main)?.visibleFrame else { return }
        approvalGuideController.close()
        model.refreshHelperApproval()
        let panelView = MenuBarPanelView(
            model: model,
            openSettings: { [weak self] in
                self?.dismissPanel()
                self?.openSettings()
            },
            openApprovalSettings: { [weak self] in self?.openApprovalSettings() }
        )
        if !panelController.isOpen { panelController.open(panelView, visibleScreenFrame: visibleScreenFrame) }
    }

    private func dismissPanel() {
        model.closeApprovalGuide()
        closePanel()
    }

    private func closePanel() {
        panelController.close()
        if #available(macOS 27, *) { statusItem.expandedInterfaceSession?.cancel() } else { statusItem.button?.highlight(false) }
    }

    // 돌려주는 값은 이 클릭으로 패널이 열렸는지임
    @discardableResult
    private func respondToItemClick() -> Bool {
        if NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            toggleWithoutPanel()
        } else if panelController.isOpen {
            dismissPanel()
        } else if !panelController.hasClosedWithCurrentClick {
            openPanel()
        }
        return panelController.isOpen
    }

    // 누르는 동안의 강조는 macOS가 손을 뗄 때 지우므로, 그다음 차례에 다시 켬
    @objc private func itemWasClickedBeforeMacOS27() {
        guard respondToItemClick() else { return }
        RunLoop.main.perform(inModes: [.common]) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.panelController.isOpen else { return }
                self.statusItem.button?.highlight(true)
            }
        }
    }

    private func openApprovalSettings() {
        let panelFrame = panelController.frame
        closePanel()
        model.errorMessage = nil
        model.requestHelperApproval()
        if model.errorMessage == nil { approvalGuideController.show(flyingFrom: panelFrame) } else { openPanel() }
    }
}

@available(macOS 27, *)
extension MenuBarItemController: @MainActor NSStatusItemExpandedInterfaceDelegate {
    func statusItem(_ statusItem: NSStatusItem, didBegin session: NSStatusItemExpandedInterfaceSession) {
        if !respondToItemClick() { session.cancel() }
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        if panelController.isOpen { dismissPanel() }
    }
}
