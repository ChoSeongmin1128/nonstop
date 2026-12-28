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
    var errorMessage: String?

    private let settingsFileStore: SettingsFileStore
    private let helper: any HelperConnection
    private let reattachInterval: Duration
    private var firstReattachInterval: Duration { min(reattachInterval, .seconds(1)) }
    private let longestWaitBeforeQuitting: Duration
    private var canOverwriteSettingsFile = true
    private var customEndDate = Date.distantPast
    private var latestCustomLength: TimeInterval = 120 * 60
    private var connectedWiFiNetworkName: String?
    private var reattachTask: Task<Void, Never>?

    init(
        settingsFileStore: SettingsFileStore = SettingsFileStore(),
        helper: any HelperConnection = DaemonHelperConnection(),
        reattachInterval: Duration = defaultReattachInterval,
        longestWaitBeforeQuitting: Duration = defaultLongestWaitBeforeQuitting
    ) {
        self.settingsFileStore = settingsFileStore
        self.helper = helper
        self.reattachInterval = reattachInterval
        self.longestWaitBeforeQuitting = longestWaitBeforeQuitting
        helperApproval = helper.approval
        do {
            settings = try settingsFileStore.load()
        } catch {
            settings = NonstopSettings()
            canOverwriteSettingsFile = false
            errorMessage = "설정 파일을 읽을 수 없습니다. \(error.localizedDescription)"
        }
        helper.onStatusChange = { [weak self] in self?.showStatus($0) }
        helper.onDisconnect = { [weak self] in
            self?.showStatus(NonstopStatus())
            self?.keepAttachedToHelper()
        }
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

    func quitApp() { NSApp.terminate(nil) }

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

    var isCustomEndSelected: Bool { if case .untilDate = selectedDuration { true } else { false } }

    func customEndDate(at now: Date) -> Date { customEndDate > now ? customEndDate : now.startOfMinute + latestCustomLength }

    func turnOnUntilCustomEnd(now: Date = .now) {
        let currentEndDate = status.isOn ? status.lastEndingReason?.endsAt : nil
        turnOn(for: .untilDate(currentEndDate ?? customEndDate(at: now)))
    }

    func changeCustomEnd(to endDate: Date, now: Date = .now) {
        latestCustomLength = endDate.timeIntervalSince(now.startOfMinute)
        customEndDate = endDate
        if status.isOn { turnOn(for: .untilDate(endDate)) } else { selectedDuration = .untilDate(endDate) }
    }

    func turnOn() { isCustomEndSelected ? turnOn(for: .untilDate(customEndDate(at: .now))) : turnOn(for: selectedDuration) }

    func turnOn(for duration: KeepAwakeDuration) {
        selectedDuration = duration
        if case .untilDate(let endDate) = duration { customEndDate = endDate }
        helperApproval = helper.approval
        guard helperApproval == .granted else {
            isShowingApprovalGuide = true
            return
        }
        sendToHelper(.turnOn(duration))
    }

    func turnOff() { sendToHelper(.turnOff) }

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

    func resetSettings() {
        canOverwriteSettingsFile = true
        changeSettings { $0 = NonstopSettings() }
        saveSettingsFile()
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
        if wasRemoved { selectedDuration = .indefinite }
    }

    private func saveSettingsFile() {
        guard canOverwriteSettingsFile else { return }
        showingError { try settingsFileStore.save(settings) }
    }

    private func sendToHelper(_ command: NonstopCommand) {
        Task {
            await showingError {
                try await attachToHelperIfNeeded()
                try await helper.send(command)
            }
        }
    }

    private func attachToHelperIfNeeded() async throws {
        guard !helper.isAppAttached else { return }
        try await helper.attachApp(settings: settings)
        if let connectedWiFiNetworkName { try await helper.reportConnectedWiFi(networkName: connectedWiFiNetworkName) }
    }

    private func attachToHelperUntilSuccess() async {
        var failureCount = 0
        while helper.approval == .granted {
            do {
                try await attachToHelperIfNeeded()
                if errorMessage == HelperConnectionError.notConnected.localizedDescription { errorMessage = nil }
                return
            } catch {
                failureCount += 1
                // 옛 도우미가 새 도우미로 바뀌는 동안의 첫 실패는 알리지 않음
                if failureCount == 2 { errorMessage = error.localizedDescription }
                try? await Task.sleep(for: failureCount == 1 ? firstReattachInterval : reattachInterval)
            }
        }
    }

    private func showStatus(_ newStatus: NonstopStatus) {
        if newStatus.sleepSettingFailure != status.sleepSettingFailure {
            if let failure = newStatus.sleepSettingFailure { errorMessage = failure.message }
            else if errorMessage == status.sleepSettingFailure?.message { errorMessage = nil }
        }
        status = newStatus
    }

    private func showingError(_ work: () throws -> Void) {
        do { try work() } catch { errorMessage = error.localizedDescription }
    }

    private func showingError(_ work: () async throws -> Void) async {
        do { try await work() } catch { errorMessage = error.localizedDescription }
    }
}
