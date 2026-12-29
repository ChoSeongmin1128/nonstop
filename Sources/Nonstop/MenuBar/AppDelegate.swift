import AppKit
import Observation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private let wifiNetworkAccess = SystemWiFiNetworkAccess()
    private lazy var settingsWindowController = SettingsWindowController(model: model, wifiNetworkAccess: wifiNetworkAccess)
    private var menuBarItemController: MenuBarItemController?
    private var onOffShortcutController: OnOffShortcutController?
    private let screenControl = MacScreenControl()
    private lazy var unusedScreenController = UnusedScreenController(screenControl: screenControl)

    private lazy var appSlowdownController = AppSlowdownController(appUsageList: model.appUsageList) { [model] in model.reportSlowedProcesses($0, onFinish: $1) }

    private let systemEventRecorder = SystemEventRecorder()
    private lazy var sparkleUpdater = SparkleUpdater(appUpdate: model.appUpdate) { [model] in model.saveStateBeforeRelaunching() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            switch await MoveToApplicationsPrompt.moveIfNeeded() {
            case .openedAnotherApp: NSApp.terminate(nil)
            case .stayedAfterAsking: start(showsPanel: true)
            case .didNotAsk: start(showsPanel: CommandLine.arguments.contains(FirstOpening.showsPanelArgument))
            }
        }
    }

    private func start(showsPanel: Bool) {
        TroubleshootingLog.shared.startWriting(keepingDays: model.settings.historyRetention.numberOfDays)
        TroubleshootingLog.shared.note(.app, "시작. \(Self.versionText), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        systemEventRecorder.startRecording(model)
        // Sparkle을 시작하기 전에 봐야 처음인지 알 수 있음
        let isFirstOpening = FirstOpening(defaults: .standard).takeIsFirst()
        NSApp.mainMenu = AppMainMenu.make(openSettingsTarget: self, openSettingsAction: #selector(openSettings))
        menuBarItemController = MenuBarItemController(model: model) { [weak self] in self?.openSettings() }
        onOffShortcutController = OnOffShortcutController(model: model) { [weak self] in self?.menuBarItemController?.toggleWithoutPanel() }
        unusedScreenController.onLockFailure = { [model] in model.showScreenLockFailure() }
        unusedScreenController.onDisplaysHiddenChange = { [weak self] in self?.menuBarItemController?.areDisplaysHidden = $0 }
        unusedScreenController.startFollowing(model)
        appSlowdownController.startFollowing(model)
        model.reportExternalDisplay(isConnected: screenControl.hasExternalDisplay)
        NotificationCenter.default.addObserver(self, selector: #selector(displaysDidChange), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(displaysDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        reportConnectedWiFiChanges()
        model.keepAttachedToHelper()
        sparkleUpdater.start()
        if isFirstOpening || showsPanel { menuBarItemController?.openPanelOncePlaced() }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // 옮긴 앱을 열고 끝나는 중이면 아직 시작한 것이 없음
        guard menuBarItemController != nil else { return .terminateNow }
        TroubleshootingLog.shared.note(.app, "끝내기 시작. \(Self.isAskedToQuitByAnotherProcess ? "다른 프로그램이나 macOS의 요청" : "앱 안에서 고름")")
        // 입력하던 칸의 값을 저장하게 함
        sender.windows.forEach { $0.makeFirstResponder(nil) }
        appSlowdownController.restoreBeforeQuitting()
        Task {
            await unusedScreenController.restoreBeforeQuitting()
            if model.status.isOn { await model.turnOffBeforeQuitting() }
            TroubleshootingLog.shared.note(.app, "끝남")
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if menuBarItemController != nil { openSettings() }
        return false
    }

    private static var versionText: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private static var isAskedToQuitByAnotherProcess: Bool {
        let sender = NSAppleEventManager.shared().currentAppleEvent?.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value
        return sender.map { $0 != getpid() } ?? false
    }

    @objc private func openSettings() { settingsWindowController.show() }

    @objc private func displaysDidChange() {
        unusedScreenController.displaysDidChange()
        model.reportExternalDisplay(isConnected: screenControl.hasExternalDisplay)
    }

    @objc private func displaysDidWake() { unusedScreenController.displaysDidWake() }

    private func reportConnectedWiFiChanges() {
        Task { [model, wifiNetworkAccess] in
            for await networkName in Observations({ wifiNetworkAccess.connectedNetworkName }) { model.reportConnectedWiFi(networkName: networkName) }
        }
    }
}
