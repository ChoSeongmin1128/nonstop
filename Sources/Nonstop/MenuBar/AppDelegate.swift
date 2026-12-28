import AppKit
import Observation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private let wifiNetworkAccess = SystemWiFiNetworkAccess()
    private lazy var settingsWindowController = SettingsWindowController(model: model, wifiNetworkAccess: wifiNetworkAccess)
    private var menuBarItemController: MenuBarItemController?
    private var onOffShortcutController: OnOffShortcutController?
    private let unusedScreenController = UnusedScreenController(screenControl: MacScreenControl())

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = AppMainMenu.make(openSettingsTarget: self, openSettingsAction: #selector(openSettings))
        menuBarItemController = MenuBarItemController(model: model) { [weak self] in self?.openSettings() }
        onOffShortcutController = OnOffShortcutController(model: model) { [weak self] in self?.menuBarItemController?.toggleWithoutPanel() }
        unusedScreenController.startFollowing(model)
        NotificationCenter.default.addObserver(self, selector: #selector(displaysDidChange), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        reportConnectedWiFiChanges()
        model.keepAttachedToHelper()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.status.isOn else { return .terminateNow }
        Task {
            await unusedScreenController.restoreBeforeQuitting()
            await model.turnOffBeforeQuitting()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return false
    }

    @objc private func openSettings() { settingsWindowController.show() }
    @objc private func displaysDidChange() { unusedScreenController.displaysDidChange() }

    private func reportConnectedWiFiChanges() {
        Task { [model, wifiNetworkAccess] in
            for await networkName in Observations({ wifiNetworkAccess.connectedNetworkName }) { model.reportConnectedWiFi(networkName: networkName) }
        }
    }
}
