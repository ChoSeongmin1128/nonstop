import NonstopCore
import Foundation

@MainActor
public final class KeepAwakeController {
    // macOS에서 고를 수 있는 가장 짧은 잠자기 시간인 1분이 지나기 전에 다른 앱이 끈 값을 다시 켬
    static let sleepSettingCheckInterval: TimeInterval = 30
    private static let sleepSettingCheckLeeway = DispatchTimeInterval.seconds(10)
    public static let defaultLidClosedSleepDelay = Duration.seconds(5)
    // launchd는 10초를 못 채우고 끝난 프로그램을 다시 띄울 때 늦춤
    public static let defaultIdleTimeBeforeExit = Duration.seconds(10)

    private let powerConditionReader: any PowerConditionReader
    private let sleepControl: any SystemSleepControl
    private let wakeControl: any SystemWakeControl
    private var sleepDisabledKeeper: SleepDisabledKeeper
    private var slowedProcessRestorer: SlowedProcessRestorer
    private let historyFile: HistoryFile
    private let lidClosedSleepDelay: Duration
    private let idleTimeBeforeExit: Duration
    private let isHelperReplaced: () -> Bool
    private let exitHelper: () -> Void
    private let now: () -> Date
    private let calendar: () -> Calendar

    private var stateMachine = KeepAwakeStateMachine()
    private(set) var status = NonstopStatus()
    private var statusReceivers: [UUID: @MainActor (NonstopStatus) -> Void] = [:]
    private var reservedWakeDates: Set<Date>?
    private var sleepStartWhileOn: Date?
    private var hasExternalDisplay: Bool?
    private var lidClosedSleepTask: Task<Void, Never>?
    private var idleCountdown: Task<Void, Never>?
    private lazy var nextDecisionTimer = WallClockTimer { [weak self] in self?.updateKeepingAwake() }

    public init(
        powerConditionReader: any PowerConditionReader,
        sleepControl: any SystemSleepControl,
        wakeControl: any SystemWakeControl,
        slowedProcessControl: any SlowedProcessControl,
        markFile: TurnedOnByNonstopMarkFile,
        historyFile: HistoryFile,
        lidClosedSleepDelay: Duration = defaultLidClosedSleepDelay,
        idleTimeBeforeExit: Duration = defaultIdleTimeBeforeExit,
        isHelperReplaced: @escaping () -> Bool,
        exitHelper: @escaping () -> Void,
        now: @escaping () -> Date = { .now },
        calendar: @escaping () -> Calendar = gregorianCalendarInCurrentTimeZone
    ) {
        self.powerConditionReader = powerConditionReader
        self.sleepControl = sleepControl
        self.wakeControl = wakeControl
        sleepDisabledKeeper = SleepDisabledKeeper(sleepControl: sleepControl, markFile: markFile)
        slowedProcessRestorer = SlowedProcessRestorer(control: slowedProcessControl)
        self.historyFile = historyFile
        self.lidClosedSleepDelay = lidClosedSleepDelay
        self.idleTimeBeforeExit = idleTimeBeforeExit
        self.isHelperReplaced = isHelperReplaced
        self.exitHelper = exitHelper
        self.now = now
        self.calendar = calendar
    }

    nonisolated public static func gregorianCalendarInCurrentTimeZone() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    public func systemWillSleep() {
        if status.isOn, sleepStartWhileOn == nil { sleepStartWhileOn = now() }
    }

    public func systemDidWake() {
        if let sleepStartWhileOn { recordHistory([HistoryEntry(date: sleepStartWhileOn, event: .sleptDespiteBeingOn)]) }
        sleepStartWhileOn = nil
        updateKeepingAwake()
    }

    public func turnOffAndExit() {
        statusReceivers = [:]
        // 도우미가 끝난 뒤 앱까지 갑자기 끝나면 되돌릴 것이 없음
        slowedProcessRestorer.restoreAll()
        stateMachine.detachApp()
        updateKeepingAwake()
        // 허용이 꺼져 끝나는 때는 다시 뜨지 않으므로, 되돌리지 못했으면 한 번 더 시도함
        if sleepDisabledKeeper.isTurnedOnByNonstop { updateKeepingAwake() }
        exitHelper()
    }

    public func exitWhenIdle() {
        idleCountdown?.cancel()
        idleCountdown = Task { [weak self, idleTimeBeforeExit] in
            repeat {
                do { try await Task.sleep(for: idleTimeBeforeExit) } catch { return }
            } while self?.isRestoringSleepSetting == true
            if self?.statusReceivers.isEmpty == true { self?.exitHelper() }
        }
    }

    private var isRestoringSleepSetting: Bool { statusReceivers.isEmpty && (sleepDisabledKeeper.isTurnedOnByNonstop || lidClosedSleepTask != nil) }

    func attachApp(sessionID: UUID, settings: NonstopSettings, receiveStatus: @escaping @MainActor (NonstopStatus) -> Void) {
        // 앱을 새 버전으로 바꾼 뒤에도 떠 있던 도우미는 옛 코드이므로 끝내고, launchd가 새 도우미를 띄우게 함
        if isHelperReplaced() { return turnOffAndExit() }
        stateMachine.attachApp(settings: settings)
        updateKeepingAwake()
        statusReceivers[sessionID] = receiveStatus
        receiveStatus(status)
    }

    func clientDidDisconnect(sessionID: UUID) {
        defer { exitWhenIdle() }
        guard statusReceivers.removeValue(forKey: sessionID) != nil, statusReceivers.isEmpty else { return }
        slowedProcessRestorer.restoreAll()
        stateMachine.detachApp()
        updateKeepingAwake()
    }

    func reportConnectedWiFi(networkName: String?) throws(HelperFailure) {
        try stateMachine.reportConnectedWiFi(networkName: networkName)
        updateKeepingAwake()
    }

    func reportExternalDisplay(isConnected: Bool) {
        hasExternalDisplay = isConnected
        updateKeepingAwake()
    }

    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?, ofUser userID: uid_t) throws(HelperFailure) {
        // 연결된 앱이 없으면 끊길 때 되돌릴 수 없으므로 느리게 하지 않게 함
        guard !statusReceivers.isEmpty else { throw .appNotRunning }
        slowedProcessRestorer.remember(slowedProcesses, ofUser: userID)
    }

    func carryOut(_ command: NonstopCommand) throws(HelperFailure) {
        try stateMachine.carryOut(command, under: readPowerConditions(), now: now(), calendar: calendar())
        updateKeepingAwake()
    }

    var history: [HistoryEntry] { historyFile.entries }

    func clearHistory() { historyFile.removeAll() }

    public func updateKeepingAwake() {
        let decision = stateMachine.decide(under: readPowerConditions(), now: now(), calendar: calendar())
        let newStatus = statusAfterChangingSleepSetting(decision.status)
        // 배터리로 덮인 채 예약으로 깨면 macOS가 곧 다시 잠들게 하므로 사용자가 쓰는 중임을 알림
        if newStatus.isOn, !status.isOn, decision.hasJustWokenOnSchedule || decision.coolingCheckResult == .cooledDown { wakeControl.reportUserActivity() }
        if decision.coolingCheckResult == .stillOverheated { startLidClosedSleepDelay() }
        reserveWakes(at: decision.wakeDates)
        let onOffChange = HistoryEntry.Event.onOffChange(from: status, to: newStatus).map { HistoryEntry(date: now(), event: $0) }
        recordHistory(decision.scheduledWakeResults + [onOffChange].compactMap(\.self))
        scheduleNextDecision(at: decision.nextDecisionDate, checksSleepSetting: decision.status.isOn || sleepDisabledKeeper.isTurnedOnByNonstop)
        if newStatus != status {
            status = newStatus
            statusReceivers.values.forEach { $0(newStatus) }
        }
    }

    private func readPowerConditions() -> PowerConditions {
        var conditions = powerConditionReader.readPowerConditions()
        conditions.hasExternalDisplay = hasExternalDisplay
        return conditions
    }

    private func statusAfterChangingSleepSetting(_ decidedStatus: NonstopStatus) -> NonstopStatus {
        var newStatus = decidedStatus
        if decidedStatus.isOn {
            lidClosedSleepTask?.cancel()
            lidClosedSleepTask = nil
            newStatus.sleepSettingFailure = sleepDisabledKeeper.turnOn()
        } else if sleepDisabledKeeper.isTurnedOnByNonstop {
            newStatus.sleepSettingFailure = sleepDisabledKeeper.restore()
            if newStatus.sleepSettingFailure == nil { startLidClosedSleepDelay() }
        }
        return newStatus
    }

    // 잠자기를 다시 허용해도 macOS는 덮개를 다시 확인하지 않아 덮인 채 깨어 있음
    private func startLidClosedSleepDelay() {
        lidClosedSleepTask?.cancel()
        lidClosedSleepTask = Task { [weak self, lidClosedSleepDelay] in
            do { try await Task.sleep(for: lidClosedSleepDelay) } catch { return }
            self?.requestSleepIfLidIsClosed()
            self?.lidClosedSleepTask = nil
        }
    }

    private func requestSleepIfLidIsClosed() {
        let conditions = readPowerConditions()
        guard !status.isOn, sleepControl.isSleepDisabled == false, conditions.isLidClosed == true else { return }
        // macOS는 전원 어댑터와 외부 화면이 모두 있을 때만 덮은 채 쓰게 함. AppleClamshellCausesSleep은 덮은 채 모니터를 연결하거나 빼면 옛 값으로 남아 쓰지 않음
        if !conditions.isPowerAdapterConnected || conditions.hasExternalDisplay == false { sleepControl.requestSleep() }
    }

    private func recordHistory(_ entries: [HistoryEntry]) {
        historyFile.add(entries, keepingLast: stateMachine.settings?.historyRetention, now: now())
    }

    private func reserveWakes(at dates: Set<Date>) {
        guard dates != reservedWakeDates else { return }
        reservedWakeDates = wakeControl.replaceReservedWakes(with: dates) ? dates : nil
    }

    private func scheduleNextDecision(at decisionDate: Date?, checksSleepSetting: Bool) {
        let secondsUntilDecision = decisionDate?.timeIntervalSince(now())
        if let secondsUntilDecision, !checksSleepSetting || secondsUntilDecision <= Self.sleepSettingCheckInterval {
            nextDecisionTimer.schedule(after: secondsUntilDecision, leeway: .nanoseconds(0))
        } else {
            nextDecisionTimer.schedule(after: checksSleepSetting ? Self.sleepSettingCheckInterval : nil, leeway: Self.sleepSettingCheckLeeway)
        }
    }
}
