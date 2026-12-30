import Foundation
import NonstopCore
@testable import Nonstop
@testable import NonstopHelperKit

// 앱과 도우미의 실제 코드를 이어서, 사용자가 조작한 순서대로 패널에 보이는 것과 실제로 켜졌는지를 함께 봄. 전원, 덮개, 시계, pmset만 흉내 냄
@MainActor
final class NonstopInUse {
    let helper: HelperFixture
    private let connection: InProcessHelperConnection
    private let settingsFileStore: SettingsFileStore
    private(set) var model: AppModel
    private let processControl: FakeProcessControl?
    private var appSlowdownController: AppSlowdownController?
    private var hasExternalDisplay = false

    init(isPowerAdapterConnected: Bool = false, startingAt start: Date = december2026(28, 18, 0), settings: NonstopSettings = NonstopSettings(), processControl: FakeProcessControl? = nil) async {
        self.processControl = processControl
        helper = processControl.map(HelperFixture.init) ?? HelperFixture()
        helper.now = start
        helper.powerConditionReader.conditions.isPowerAdapterConnected = isPowerAdapterConnected
        connection = InProcessHelperConnection(helper: helper)
        settingsFileStore = SettingsFileStore(url: helper.folder.appending(path: "settings.json"))
        try? settingsFileStore.save(settings)
        model = Self.launchApp(settingsFileStore, connection, helper)
        startSlowingApps()
        await finishPendingTasks()
    }

    private static func launchApp(_ store: SettingsFileStore, _ connection: InProcessHelperConnection, _ helper: HelperFixture) -> AppModel {
        let model = AppModel(settingsFileStore: store, helper: connection, reattachInterval: .milliseconds(1), longestWaitBeforeQuitting: .milliseconds(1), now: { [unowned helper] in helper.now })
        model.keepAttachedToHelper()
        return model
    }

    var isShownAsOn: Bool { model.status.isOn }
    var shownEndDate: Date? { model.status.isOn ? model.status.lastEndingReason?.endsAt : nil }
    var now: Date { helper.now }
    var turnsBackOnWhenLeftAlone: Bool {
        model.status.automaticOffReason == .overheated && model.status.staysOnUntilTurnedOff && helper.powerConditionReader.conditions.thermalPressureLevel == 0
    }

    var isSleepDisabled: Bool { helper.sleepControl.isSleepDisabled == true }

    // 패널의 스위치, 글, 골라진 칸
    var panel: String {
        let text = model.status.summaryText(lowBatteryCutoff: model.settings.lowBatteryCutoff, now: helper.now, calendar: seoul, locale: Locale(identifier: "ko_KR"))
        return "\(text) [\(selectedSegmentTitle)]"
    }

    private var selectedSegmentTitle: String {
        if model.isCustomEndSelected { return "직접 설정" }
        return model.shownDuration?.title(calendar: seoul, locale: Locale(identifier: "ko_KR")) ?? "없음"
    }

    func perform(_ action: UsageAction) async {
        switch action {
        case .plugIn: helper.changeConditions { $0.isPowerAdapterConnected = true }
        case .unplug: helper.changeConditions { $0.isPowerAdapterConnected = false }
        case .choose(let duration): model.turnOn(for: duration)
        case .chooseCustomEnd: model.turnOnUntilCustomEnd()
        case .setCustomEnd(let date): model.changeCustomEnd(to: date)
        case .switchOff: model.turnOff()
        case .switchOn: model.turnOn()
        case .toggleWithoutPanel: model.status.isOn ? model.turnOff() : model.turnOn(for: .indefinite)
        case .pass(let minutes):
            helper.now += TimeInterval(minutes * 60)
            helper.controller.updateKeepingAwake()
        case .batteryDrops(let percent): helper.changeConditions { $0.batteryPercent = percent }
        case .keepOnDespiteLowBattery: model.keepOnDespiteLowBattery()
        case .closeLid: helper.changeConditions { $0.isLidClosed = true }
        case .openLid: helper.changeConditions { $0.isLidClosed = false }
        case .connectDisplay: reportExternalDisplay(isConnected: true)
        case .disconnectDisplay: reportExternalDisplay(isConnected: false)
        case .overheat: helper.changeConditions { $0.thermalPressureLevel = 2 }
        case .coolDown: helper.changeConditions { $0.thermalPressureLevel = 0 }
        case .agentTurnsOn(let minutes): try? helper.controller.carryOut(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", note: "빌드", endsAt: helper.now + TimeInterval(minutes * 60))))
        case .agentTurnsOff: try? helper.controller.carryOut(.turnOffForAgent(name: "Claude"))
        case .connectWiFi: model.reportConnectedWiFi(networkName: UsageFlow.officeWiFi)
        case .disconnectWiFi: model.reportConnectedWiFi(networkName: nil)
        case .setTurnsOnWithPowerAdapter(let turnsOn): model.changeSettings { $0.turnsOnWhenPowerAdapterConnects = turnsOn }
        case .restartApp:
            appSlowdownController?.restoreBeforeQuitting()
            if model.status.isOn { await model.turnOffBeforeQuitting() }
            crashApp()
            launchAppAgain()
        case .helperCrashes: connection.helperDidCrash()
        }
        await finishPendingTasks()
    }

    // 되돌릴 틈 없이 끝남
    func crashApp() {
        appSlowdownController = nil
        connection.appDidQuit()
    }

    func relaunchCrashedApp() async {
        launchAppAgain()
        await finishPendingTasks()
    }

    private func launchAppAgain() {
        model = Self.launchApp(settingsFileStore, connection, helper)
        startSlowingApps()
        model.reportExternalDisplay(isConnected: hasExternalDisplay)
    }

    private func startSlowingApps() {
        guard let processControl else { return }
        appSlowdownController = AppSlowdownController(
            processControl: processControl, file: SlowedProcessesFile(url: helper.folder.appending(path: "slowed-processes.json")), appUsageList: model.appUsageList,
            readApp: FakeProcessControl.app, findInstalledApp: { _ in nil }, now: { [helper] in helper.now }
        ) { [model] in model.reportSlowedProcesses($0, onFinish: $1) }
        appSlowdownController?.startFollowing(model)
    }

    private func reportExternalDisplay(isConnected: Bool) {
        hasExternalDisplay = isConnected
        model.reportExternalDisplay(isConnected: isConnected)
    }

    private func finishPendingTasks() async { for _ in 0..<12 { await Task.yield() } }
}

@MainActor
private final class InProcessHelperConnection: HelperConnection {
    let approval = HelperApproval.granted
    var onStatusChange: (NonstopStatus) -> Void = { _ in }
    var onDisconnect: () -> Void = {}
    private(set) var isAppAttached = false
    private let helper: HelperFixture
    private var sessionID = UUID()

    init(helper: HelperFixture) { self.helper = helper }

    func requestApproval() {}
    func openApprovalSettings() {}
    func registerApprovedHelperAgain() throws {}

    func attachApp(settings: NonstopSettings) async throws {
        helper.controller.attachApp(sessionID: sessionID, settings: settings) { [weak self] in self?.onStatusChange($0) }
        isAppAttached = true
    }

    func send(_ command: NonstopCommand) async throws { try helper.controller.carryOut(command) }
    func reportConnectedWiFi(networkName: String?) async throws { try helper.controller.reportConnectedWiFi(networkName: networkName) }
    func reportExternalDisplay(isConnected: Bool) async throws { helper.controller.reportExternalDisplay(isConnected: isConnected) }
    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?) async throws { try helper.controller.reportSlowedProcesses(slowedProcesses, ofUser: getuid()) }
    func loadHistory() async throws -> [HistoryEntry] { helper.controller.history }
    func clearHistory() async throws { helper.controller.clearHistory() }

    func appDidQuit() {
        isAppAttached = false
        helper.controller.clientDidDisconnect(sessionID: sessionID)
        sessionID = UUID()
    }

    func helperDidCrash() {
        isAppAttached = false
        sessionID = UUID()
        helper.restartHelper()
        onDisconnect()
    }
}
