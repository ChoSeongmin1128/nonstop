import AppKit
import NonstopCore
import Observation
import ServiceManagement
import SwiftUI

@MainActor
@Observable
final class AppModel {
    // launchd가 끝난 도우미를 다시 띄우기까지 두는 기본 간격과 같음
    static let defaultReattachInterval = Duration.seconds(10)
    // 도우미가 값을 되돌린 뒤 확인하는 시간(최대 3초)보다 길게 둠. 넘겨도 연결이 끊기면 도우미가 끔
    static let defaultLongestWaitBeforeQuitting = Duration.seconds(5)

    private(set) var settings: NonstopSettings
    private(set) var status = NonstopStatus()
    private(set) var history: [HistoryEntry] = []
    private(set) var helperApproval: HelperApproval
    private(set) var isShowingApprovalGuide = false
    var selectedDuration = KeepAwakeDuration.indefinite
    var isRecordingOnOffShortcut = false
    let appUpdate = AppUpdate()
    let appUsageList = AppUsageList()
    var errorMessage: String?

    private let settingsFileStore: SettingsFileStore
    private let stateBeforeRelaunchFile: StateBeforeRelaunchFile
    private let helper: any HelperConnection
    private let reattachInterval: Duration
    private var firstReattachInterval: Duration { min(reattachInterval, .seconds(1)) }
    private let longestWaitBeforeQuitting: Duration
    private let now: () -> Date
    private var customEndDate = Date.distantPast
    private var latestCustomLength: TimeInterval = 120 * 60
    private var connectedWiFiNetworkName: String?
    private var hasExternalDisplay = false
    private var slowedProcesses: SlowedProcesses?
    private var commandsLostWithHelper: [NonstopCommand] = []
    private var hasReceivedStatus = false
    private var unfinishedTurnOnCount = 0
    private var reattachTask: Task<Void, Never>?

    init(
        settingsFileStore: SettingsFileStore = SettingsFileStore(),
        helper: any HelperConnection = DaemonHelperConnection(),
        reattachInterval: Duration = defaultReattachInterval,
        longestWaitBeforeQuitting: Duration = defaultLongestWaitBeforeQuitting,
        now: @escaping () -> Date = { .now }
    ) {
        self.settingsFileStore = settingsFileStore
        stateBeforeRelaunchFile = StateBeforeRelaunchFile(url: settingsFileStore.url.deletingLastPathComponent().appending(path: "state-before-relaunch.json"))
        self.helper = helper
        self.reattachInterval = reattachInterval
        self.longestWaitBeforeQuitting = longestWaitBeforeQuitting
        self.now = now
        helperApproval = helper.approval
        do {
            settings = try settingsFileStore.load()
        } catch {
            settings = NonstopSettings()
            errorMessage = String(localized: "설정 파일을 읽을 수 없어 기본 설정을 사용합니다. \(error.localizedDescription)")
            settingsFileStore.setAsideUnreadableFile()
        }
        if let state = stateBeforeRelaunchFile.takeRecentState(now: now()) { resume(state) }
        helper.onStatusChange = { [weak self] in
            self?.hasReceivedStatus = true
            self?.showStatus($0)
        }
        helper.onDisconnect = { [weak self] in self?.helperDidDisconnect() }
    }

    var isOffDueToLowBattery: Bool { status.automaticOffReason == .lowBattery }

    var canKeepOnDespiteLowBattery: Bool { status.canBeKeptOnDespiteLowBattery(settings.lowBatteryCutoff) }

    func keepAttachedToHelper() {
        guard reattachTask == nil, helper.approval == .granted, !helper.isAppAttached else { return }
        reattachTask = Task {
            await attachToHelperUntilSuccess()
            reattachTask = nil
        }
    }

    func reportConnectedWiFi(networkName: String?) {
        connectedWiFiNetworkName = networkName
        guard helper.isAppAttached else { return }
        Task { try? await helper.reportConnectedWiFi(networkName: networkName) }
    }

    func reportExternalDisplay(isConnected: Bool) {
        hasExternalDisplay = isConnected
        guard helper.isAppAttached else { return }
        Task { try? await helper.reportExternalDisplay(isConnected: isConnected) }
    }

    // 앱이 갑자기 끝나면 도우미가 되돌리도록, 느리게 하기 전에 알려 줌
    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?, onFinish: @escaping (_ isReported: Bool) -> Void) {
        self.slowedProcesses = slowedProcesses
        guard helper.isAppAttached else { return onFinish(false) }
        Task {
            do {
                try await helper.reportSlowedProcesses(slowedProcesses)
                onFinish(true)
            } catch {
                onFinish(false)
            }
        }
    }

    func showScreenLockFailure() { errorMessage = String(localized: "화면을 잠글 수 없습니다.") }

    func quitApp() { NSApp.terminate(nil) }

    // 덮은 채 쓰는 중이 아닌데 덮여 있으면, 다시 여는 몇 초 사이에 맥이 잠듦
    var staysAwakeWhileRelaunching: Bool { !status.isLidClosed || hasExternalDisplay && status.isPowerAdapterConnected }

    func saveStateBeforeRelaunching() {
        stateBeforeRelaunchFile.save(StateBeforeRelaunchFile.State(date: now(), commandsToRequestAgain: status.commandsToRequestAgain, selectedDuration: selectedDuration))
    }

    private func resume(_ state: StateBeforeRelaunchFile.State) {
        commandsLostWithHelper = state.commandsToRequestAgain
        selectedDuration = state.selectedDuration
        if case .untilDate(let endDate) = state.selectedDuration { customEndDate = endDate }
    }

    func turnOffBeforeQuitting() async {
        let (firstFinished, finish) = AsyncStream<Void>.makeStream()
        Task {
            try? await helper.send(.turnOff)
            finish.finish()
        }
        Task {
            try? await Task.sleep(for: longestWaitBeforeQuitting)
            finish.finish()
        }
        for await _ in firstFinished {}
    }

    // 패널에서 골라 보일 시간. 켜져 있으면 실제로 꺼지는 때와 맞는 것만 고름. 에이전트나 Wi-Fi만 켠 것이면 없음
    var shownDuration: KeepAwakeDuration? {
        guard status.isOn, unfinishedTurnOnCount == 0 else { return selectedDuration }
        if status.staysOnUntilTurnedOff { return .indefinite }
        return status.hasEndTimeChosenByUser && selectedDuration != .indefinite ? selectedDuration : nil
    }

    var isCustomEndSelected: Bool { if case .untilDate = shownDuration { true } else { false } }

    func customEndDate(at now: Date) -> Date { customEndDate > now ? customEndDate : now.startOfMinute + latestCustomLength }

    func turnOnUntilCustomEnd() {
        let currentReason = status.keepAwakeReasons.first { $0.trigger == .turnedOnByUser } ?? status.lastEndingReason
        let currentEndDate = status.isOn ? currentReason?.endsAt : nil
        turnOn(for: .untilDate(currentEndDate ?? customEndDate(at: now())))
    }

    func changeCustomEnd(to endDate: Date) {
        latestCustomLength = endDate.timeIntervalSince(now().startOfMinute)
        customEndDate = endDate
        if status.isOn { turnOn(for: .untilDate(endDate)) } else { selectedDuration = .untilDate(endDate) }
    }

    func turnOn() {
        if case .untilDate = selectedDuration { turnOn(for: .untilDate(customEndDate(at: now()))) } else { turnOn(for: selectedDuration) }
    }

    func turnOn(for duration: KeepAwakeDuration) {
        selectedDuration = duration
        if case .untilDate(let endDate) = duration { customEndDate = endDate }
        helperApproval = helper.approval
        guard helperApproval == .granted else {
            isShowingApprovalGuide = true
            return
        }
        unfinishedTurnOnCount += 1
        sendToHelper(.turnOn(duration)) { [weak self] in self?.unfinishedTurnOnCount -= 1 }
    }

    func turnOff() {
        commandsLostWithHelper = []
        sendToHelper(.turnOff)
    }

    func keepOnDespiteLowBattery() { sendToHelper(.keepOnDespiteLowBattery) }

    func selectScreenMode(_ mode: ScreenMode) {
        changeSettings { $0.screenMode = mode }
        if !status.isOn { turnOn() }
    }

    func requestHelperApproval() {
        showingError {
            try helper.requestApproval()
            helper.openApprovalSettings()
        }
    }

    func closeApprovalGuide() { isShowingApprovalGuide = false }

    func refreshHelperApproval() {
        helperApproval = helper.approval
        keepAttachedToHelper()
        guard helperApproval == .granted, isShowingApprovalGuide else { return }
        closeApprovalGuide()
        turnOn()
    }

    func settingBinding<Value>(_ setting: WritableKeyPath<NonstopSettings, Value>) -> Binding<Value> {
        Binding { self.settings[keyPath: setting] } set: { value in self.changeSettings { $0[keyPath: setting] = value } }
    }

    func changeSettings(_ change: (inout NonstopSettings) -> Void) {
        var changedSettings = settings
        change(&changedSettings)
        guard changedSettings != settings else { return }
        let previousPanelDurations = settings.panelDurations
        settings = changedSettings
        deselectDurationRemovedFromPanel(previousPanelDurations: previousPanelDurations)
        saveSettingsFile()
        if helperApproval == .granted { sendToHelper(.changeSettings(changedSettings)) }
    }

    func neverSlowsBinding(_ app: AppBundle) -> Binding<Bool> {
        Binding { self.settings.identifiersOfAppsNeverSlowed.contains(app.identifier) } set: { neverSlows in
            self.changeSettings { $0.neverSlowsAppChosenByUser[app.identifier] = neverSlows }
        }
    }

    func resetSettings() {
        changeSettings { settings in
            // 보관 기간이 짧아지면 기록이 지워지므로 그대로 둠
            let historyRetention = settings.historyRetention
            settings = NonstopSettings()
            settings.historyRetention = historyRetention
        }
    }

    func loadHistory() async {
        guard helperApproval == .granted else { return }
        await showingError { history = try await helper.loadHistory() }
    }

    func clearHistory() async {
        await showingError {
            try await helper.clearHistory()
            history = []
        }
    }

    var opensAtLogin: Bool {
        get {
            access(keyPath: \.opensAtLogin)
            return SMAppService.mainApp.status == .enabled
        }
        set {
            withMutation(keyPath: \.opensAtLogin) {
                showingError { try newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
            }
        }
    }

    private func deselectDurationRemovedFromPanel(previousPanelDurations: [KeepAwakeDuration]) {
        let wasRemoved = previousPanelDurations.contains(selectedDuration) && !settings.panelDurations.contains(selectedDuration)
        guard wasRemoved else { return }
        if let endDate = status.keepAwakeReasons.first(where: { $0.trigger == .turnedOnByUser })?.endsAt {
            customEndDate = endDate
            selectedDuration = .untilDate(endDate)
        } else {
            selectedDuration = .indefinite
        }
    }

    private func saveSettingsFile() {
        showingError { try settingsFileStore.save(settings) }
    }

    private func sendToHelper(_ command: NonstopCommand, onFinish: @escaping () -> Void = {}) {
        Task {
            await showingError {
                try await attachToHelperIfNeeded()
                try await helper.send(command)
            }
            onFinish()
        }
    }

    private func attachToHelperIfNeeded() async throws {
        guard !helper.isAppAttached else { return }
        // 새 도우미가 자동 조건으로 잠깐 켰다가 되살린 요청을 따르는 동안에는 골라 둔 시간을 바꾸지 않음
        unfinishedTurnOnCount += 1
        defer { unfinishedTurnOnCount -= 1 }
        try await helper.attachApp(settings: settings)
        if let connectedWiFiNetworkName { try await helper.reportConnectedWiFi(networkName: connectedWiFiNetworkName) }
        // 외부 화면을 알려 주면 다시 느리게 할 수 있으므로 그 전에 알림
        try await helper.reportSlowedProcesses(slowedProcesses)
        try await helper.reportExternalDisplay(isConnected: hasExternalDisplay)
        let commands = commandsLostWithHelper
        commandsLostWithHelper = []
        // 그 사이 시간이 끝난 요청은 거부되므로 건너뜀
        for command in commands { try? await helper.send(command) }
    }

    // 켜진 이유는 도우미만 기억하므로, 도우미가 죽어도 이어지도록 다시 연결하면 되살림
    private func helperDidDisconnect() {
        TroubleshootingLog.shared.note(.helper, "연결이 끊김")
        // 처음 연결하기 전에 끊긴 것이면 아는 상태가 없으므로 아무것도 시키지 않음
        if helper.approval == .granted, hasReceivedStatus { commandsLostWithHelper = status.commandsToRequestAgain }
        hasReceivedStatus = false
        showStatus(status.whileHelperIsAway)
        keepAttachedToHelper()
    }

    private func attachToHelperUntilSuccess() async {
        var failureCount = 0
        var shownMessage: String?
        while helper.approval == .granted {
            do {
                try await attachToHelperIfNeeded()
                TroubleshootingLog.shared.note(.helper, "연결됨\(failureCount == 0 ? "" : "(\(failureCount)번 실패한 뒤)")")
                if let shownMessage, errorMessage == shownMessage { errorMessage = nil }
                return
            } catch {
                failureCount += 1
                // 첫 실패는 옛 도우미가 새 도우미로 바뀌는 동안일 수 있음.
                // 앱을 지우고 맥을 다시 켠 뒤 다시 설치하면, macOS는 도우미가 허용됐다고 답하면서도 띄우지 않으므로 다시 등록함
                if failureCount == 2 { registerHelperAgain() }
                // 끝없이 다시 시도하므로 처음 몇 번만 적음
                if failureCount <= 3 { TroubleshootingLog.shared.note(.helper, "연결 실패 \(failureCount)번째: \(error.logText)") }
                if failureCount == 3 {
                    shownMessage = error.localizedDescription
                    errorMessage = shownMessage
                }
                try? await Task.sleep(for: failureCount <= 2 ? firstReattachInterval : reattachInterval)
            }
        }
    }

    private func registerHelperAgain() {
        do {
            try helper.registerApprovedHelperAgain()
            TroubleshootingLog.shared.note(.helper, "다시 등록함")
        } catch {
            TroubleshootingLog.shared.note(.helper, "다시 등록하지 못함: \(error.logText)")
        }
    }

    private func showStatus(_ newStatus: NonstopStatus) {
        if newStatus.sleepSettingFailure != status.sleepSettingFailure {
            if let failure = newStatus.sleepSettingFailure { errorMessage = failure.message }
            else if errorMessage == status.sleepSettingFailure?.message { errorMessage = nil }
        }
        if status.isOn, !newStatus.isOn, let shownDuration { selectedDuration = shownDuration }
        status = newStatus
    }

    private func showingError(_ work: () throws -> Void) {
        do { try work() } catch { errorMessage = error.localizedDescription }
    }

    private func showingError(_ work: () async throws -> Void) async {
        do { try await work() } catch { errorMessage = error.localizedDescription }
    }
}
