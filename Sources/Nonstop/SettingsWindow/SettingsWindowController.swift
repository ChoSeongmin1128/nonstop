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
        NSApp.activate()
        // 앱이 활성화되기 전에 앞으로 보내면 다른 창 아래에 떴다가 올라옴
        window.orderFrontRegardless()
        window.makeKey()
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
        // 알림이 떠 있는 동안 생긴 다른 오류는 이어서 보여 줌
        if model.errorMessage == message { model.errorMessage = nil }
    }

    private func makeWindow() -> NSWindow {
        let tabViewController = SettingsTabViewController(model: model, wifiNetworkAccess: wifiNetworkAccess)
        let window = NSWindow(contentViewController: tabViewController)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        // 처음 보일 때 창 크기가 바뀌지 않도록 내용 높이를 먼저 계산해 맞춤
        window.layoutIfNeeded()
        tabViewController.resizeWindowToSelectedTab()
        return window
    }
}
