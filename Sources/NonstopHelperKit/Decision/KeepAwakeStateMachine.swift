import NonstopCore
import Foundation

struct KeepAwakeStateMachine {
    static let scheduledWakeTolerance: TimeInterval = 60
    static let numberOfReservedWakes = 2
    static let overheatedThermalPressureLevel = Int(kOSThermalPressureLevelHeavy.rawValue)

    private(set) var settings: NonstopSettings?
    private var reasons: [KeepAwakeReason] = []
    private var metConditions: [KeepAwakeReason.Trigger] = []
    private var connectedNetworkName: String?
    private var stopReason: AutomaticOffReason?
    private var isCutOffByLowBattery = false
    private var isKeptOnDespiteLowBattery = false
    private var wasLowPowerModeOn: Bool?
    private var upcomingWakes: [UpcomingWake] = []
    private var screenRequests: [AgentScreenRequest] = []

    mutating func attachApp(settings: NonstopSettings) { changeSettings(to: settings) }

    mutating func detachApp() { self = KeepAwakeStateMachine() }

    mutating func reportConnectedWiFi(networkName: String?) throws(HelperFailure) {
        guard settings != nil else { throw .appNotRunning }
        connectedNetworkName = networkName
    }

    mutating func carryOut(_ command: NonstopCommand, under conditions: PowerConditions, now: Date, calendar: Calendar) throws(HelperFailure) {
        guard let settings else { throw .appNotRunning }
        switch command {
        case .turnOn(let duration):
            isCutOffByLowBattery = false
            addReason(KeepAwakeReason(.turnedOnByUser, endsAt: duration.endDate(startingAt: now, calendar: calendar)))
        case .turnOff:
            removeAllReasons()
        case .keepOnDespiteLowBattery:
            guard status(under: conditions).canBeKeptOnDespiteLowBattery(settings.lowBatteryCutoff) else { throw .batteryTooLowToKeepOn }
            isCutOffByLowBattery = false
            isKeptOnDespiteLowBattery = true
        case .changeSettings(let changedSettings):
            changeSettings(to: changedSettings)
        case .turnOnForAgent(let request):
            try turnOn(for: request, under: conditions, now: now, calendar: calendar)
        case .turnOffForAgent(let name):
            guard reasons.contains(where: { $0.trigger.agentName == name }) else { throw .nothingTurnedOnByAgent(name: name) }
            reasons.removeAll { $0.trigger.agentName == name }
        case .turnScreenOnForAgent(let request):
            guard request.endsAt > now else { throw .endTimeNotInFuture }
            screenRequests.removeAll { $0.agentName == request.agentName }
            screenRequests.append(request)
        case .endScreenRequestOfAgent(let name):
            guard screenRequests.contains(where: { $0.agentName == name }) else { throw .nothingTurnedOnByAgent(name: name) }
            screenRequests.removeAll { $0.agentName == name }
        }
    }

    mutating func decide(under conditions: PowerConditions, now: Date, calendar: Calendar) -> KeepAwakeDecision {
        guard let settings else { return KeepAwakeDecision(status: status(under: conditions)) }
        if conditions.isPowerAdapterConnected { endLowBatteryCutoff(settings.lowBatteryCutoff) }
        let scheduledWakeResults = addReasonsForDueWakes(settings, now: now, calendar: calendar)
        updateReasonsForConditions(settings, isPowerAdapterConnected: conditions.isPowerAdapterConnected)
        reasons.removeAll { $0.endsAt.map { $0 <= now } ?? false }
        screenRequests.removeAll { $0.endsAt <= now }
        stopIfLowPowerModeTurnedOn(settings, isLowPowerModeOn: conditions.isLowPowerModeOn)
        stopIfOverheated(settings, conditions)
        cutOffIfBatteryIsLow(settings.lowBatteryCutoff, conditions)
        upcomingWakes = UpcomingWake.nearest(Self.numberOfReservedWakes, in: settings.scheduledWakes, after: now, calendar: calendar)
        return KeepAwakeDecision(
            status: status(under: conditions),
            scheduledWakeResults: scheduledWakeResults,
            upcomingWakes: upcomingWakes,
            nextDecisionDate: (reasons.compactMap(\.endsAt) + screenRequests.map(\.endsAt) + upcomingWakes.map(\.date)).min()
        )
    }

    private func status(under conditions: PowerConditions) -> NonstopStatus {
        var status = NonstopStatus()
        status.keepAwakeReasons = reasons
        status.automaticOffReason = isCutOffByLowBattery ? .lowBattery : stopReason
        status.isKeptOnDespiteLowBattery = isKeptOnDespiteLowBattery
        status.batteryPercent = conditions.batteryPercent
        status.isPowerAdapterConnected = conditions.isPowerAdapterConnected
        status.isLidClosed = conditions.isLidClosed ?? false
        status.screenRequests = screenRequests
        return status
    }

    private mutating func changeSettings(to changedSettings: NonstopSettings) {
        // 기준을 낮추거나 끄면 전원 어댑터를 기다리지 않고 새 기준으로 다시 판단함
        if changedSettings.lowBatteryCutoff != settings?.lowBatteryCutoff { isCutOffByLowBattery = false }
        settings = changedSettings
    }

    private mutating func turnOn(for request: AgentKeepAwakeRequest, under conditions: PowerConditions, now: Date, calendar: Calendar) throws(HelperFailure) {
        guard request.endsAt > now else { throw .endTimeNotInFuture }
        var turnedOn = self
        turnedOn.reasons.removeAll { $0.trigger.agentName == request.agentName }
        turnedOn.addReason(KeepAwakeReason(.requestedByAgent(name: request.agentName, note: request.note), endsAt: request.endsAt))
        var preview = turnedOn
        if let limit = preview.decide(under: conditions, now: now, calendar: calendar).status.automaticOffReason { throw .stoppedByLimit(limit) }
        self = turnedOn
    }

    private mutating func addReason(_ reason: KeepAwakeReason) {
        reasons.removeAll { $0.trigger == reason.trigger }
        reasons.append(reason)
        stopReason = nil
    }

    private mutating func removeAllReasons(because stopReason: AutomaticOffReason? = nil) {
        reasons = []
        self.stopReason = stopReason
        isCutOffByLowBattery = false
        isKeptOnDespiteLowBattery = false
    }

    private mutating func endLowBatteryCutoff(_ cutoff: LowBatteryCutoff) {
        if isCutOffByLowBattery, !cutoff.turnsBackOnWhenPowerAdapterConnects { removeAllReasons() }
        isCutOffByLowBattery = false
        isKeptOnDespiteLowBattery = false
    }

    private mutating func addReasonsForDueWakes(_ settings: NonstopSettings, now: Date, calendar: Calendar) -> [HistoryEntry] {
        upcomingWakes.filter { $0.date <= now }.map { wake in
            let wokeOnTime = now.timeIntervalSince(wake.date) <= Self.scheduledWakeTolerance
            if wokeOnTime {
                let endDate = settings.durationAfterScheduledWake.endDate(startingAt: wake.date, calendar: calendar)
                addReason(KeepAwakeReason(.scheduledWake(wake.time), endsAt: endDate))
            }
            return HistoryEntry(date: wake.date, event: .wokeOnSchedule(wake.time, succeeded: wokeOnTime))
        }
    }

    private mutating func updateReasonsForConditions(_ settings: NonstopSettings, isPowerAdapterConnected: Bool) {
        if !isPowerAdapterConnected, reasons.contains(where: { $0.trigger == .powerAdapterConnected }) { keepOnWithoutPowerAdapter() }
        var nowMet: [KeepAwakeReason.Trigger] = []
        if settings.turnsOnWhenPowerAdapterConnects, isPowerAdapterConnected { nowMet.append(.powerAdapterConnected) }
        if let connectedNetworkName, settings.wifiAutoOnRules.contains(where: { $0.isEnabled && $0.networkName == connectedNetworkName }) {
            nowMet.append(.wifiConnected(networkName: connectedNetworkName))
        }
        reasons.removeAll { metConditions.contains($0.trigger) && !nowMet.contains($0.trigger) }
        for trigger in nowMet where !metConditions.contains(trigger) { addReason(KeepAwakeReason(trigger)) }
        metConditions = nowMet
    }

    // 전원 어댑터를 빼고 바로 덮어도 일이 이어지도록 사용자가 켠 것으로 바꿈. 사용자가 정한 시간이 있으면 그 시간을 따름
    private mutating func keepOnWithoutPowerAdapter() {
        reasons.removeAll { $0.trigger == .powerAdapterConnected }
        if !reasons.contains(where: { $0.trigger == .turnedOnByUser }) { reasons.append(KeepAwakeReason(.turnedOnByUser)) }
    }

    private mutating func stopIfLowPowerModeTurnedOn(_ settings: NonstopSettings, isLowPowerModeOn: Bool) {
        let hasJustTurnedOn = wasLowPowerModeOn == false && isLowPowerModeOn
        wasLowPowerModeOn = isLowPowerModeOn
        if hasJustTurnedOn, settings.turnsOffWhenLowPowerModeTurnsOn, !reasons.isEmpty { removeAllReasons(because: .lowPowerModeTurnedOn) }
    }

    private mutating func stopIfOverheated(_ settings: NonstopSettings, _ conditions: PowerConditions) {
        guard settings.turnsOffWhenOverheated, !reasons.isEmpty, !isCutOffByLowBattery else { return }
        let isOverheated = conditions.thermalPressureLevel.map { $0 >= Self.overheatedThermalPressureLevel } ?? true
        if conditions.isLidClosed ?? true, isOverheated { removeAllReasons(because: .overheated) }
    }

    private mutating func cutOffIfBatteryIsLow(_ cutoff: LowBatteryCutoff, _ conditions: PowerConditions) {
        guard cutoff.isEnabled, !reasons.isEmpty, !conditions.isPowerAdapterConnected else {
            isCutOffByLowBattery = false
            isKeptOnDespiteLowBattery = false
            return
        }
        let lowestPercent = isKeptOnDespiteLowBattery ? cutoff.extendedPercent : cutoff.percent
        guard conditions.batteryPercent.map({ $0 <= lowestPercent }) ?? true else { return }
        isCutOffByLowBattery = true
        isKeptOnDespiteLowBattery = false
    }
}
