import AppKit
import Observation
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let wifiNetworkAccess: any WiFiNetworkAccess
    private(set) lazy var window = makeWindow()
    private var errorAlertTask: Task<Void, Never>?

    init(model: AppModel, wifiNetworkAccess: any WiFiNetworkAccess) {
        self.model = model
        self.wifiNetworkAccess = wifiNetworkAccess
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        if !window.isVisible { window.center() }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        startShowingErrorAlerts()
    }

    func windowWillClose(_ notification: Notification) {
        // 입력하던 칸의 값을 저장하게 함
        window.makeFirstResponder(nil)
        errorAlertTask?.cancel()
        errorAlertTask = nil
        NSApp.setActivationPolicy(.accessory)
    }

    private func startShowingErrorAlerts() {
        guard errorAlertTask == nil else { return }
        errorAlertTask = Task { [weak self, model] in
            for await message in Observations({ model.errorMessage }) {
                if let message { await self?.showErrorAlert(message) }
            }
        }
    }

    private func showErrorAlert(_ message: String) async {
        let alert = NSAlert()
        alert.messageText = message
        await alert.beginSheetModal(for: window)
        model.errorMessage = nil
    }

    private func makeWindow() -> NSWindow {
        let tabViewController = SettingsTabViewController(model: model, wifiNetworkAccess: wifiNetworkAccess)
        let window = NSWindow(contentViewController: tabViewController)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        // 처음 보일 때 창 크기가 바뀌지 않도록 내용 높이를 먼저 계산함. 내용 높이가 창보다 먼저 정해지면 창이 그 높이를 받지 못하므로 한 번 더 맞춤
        window.layoutIfNeeded()
        tabViewController.resizeWindowToSelectedTab()
        return window
    }
}
