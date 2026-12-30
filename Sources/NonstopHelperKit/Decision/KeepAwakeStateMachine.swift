import NonstopCore
import Foundation

struct KeepAwakeStateMachine {
    static let scheduledWakeTolerance: TimeInterval = 60
    static let numberOfReservedWakes = 2
    static let overheatedThermalPressureLevel = Int(kOSThermalPressureLevelHeavy.rawValue)

    // 잠든 맥은 식었는지 알 수 없어 이 간격으로 깨어나 확인함. 식자마자 켜면 곧 다시 뜨거워지므로, 꺼 두는 가장 짧은 시간이기도 함
    static let coolingCheckInterval: TimeInterval = 600

    private struct OverheatingCutoff {
        let earliestEnd: Date
        var nextCheck: Date
    }

    private(set) var settings: NonstopSettings?
    private var reasons: [KeepAwakeReason] = []
    private var metConditions: [KeepAwakeReason.Trigger] = []
    private var connectedNetworkName: String?
    private var stopReason: AutomaticOffReason?
    private var isCutOffByLowBattery = false
    private var isKeptOnDespiteLowBattery = false
    private var overheatingCutoff: OverheatingCutoff?
    private var wasLowPowerModeOn: Bool?
    private var upcomingWakes: [UpcomingWake] = []
    private var screenRequests: [AgentScreenRequest] = []
    private var callingProcessesOfAgents: [String: [ProcessIdentity]] = [:]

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
            overheatingCutoff = nil
            let endDate = duration.endDate(startingAt: now, calendar: calendar)
            // 시간을 정하면 어댑터나 Wi-Fi가 연결돼 있어도 그때 끔
            if endDate != nil { reasons.removeAll { metConditions.contains($0.trigger) } }
            addReason(KeepAwakeReason(.turnedOnByUser, endsAt: endDate))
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
        reasons.removeAll { $0.endsAt.map { $0 <= now } ?? false }
        updateReasonsForConditions(settings, isPowerAdapterConnected: conditions.isPowerAdapterConnected)
        screenRequests.removeAll { $0.endsAt <= now }
        stopIfLowPowerModeTurnedOn(settings, isLowPowerModeOn: conditions.isLowPowerModeOn)
        let coolingCheckResult = updateOverheatingCutoff(settings, conditions, now: now)
        cutOffIfBatteryIsLow(settings.lowBatteryCutoff, conditions)
        callingProcessesOfAgents = callingProcessesOfAgents.filter { name, _ in reasons.contains { $0.trigger.agentName == name } }
        upcomingWakes = UpcomingWake.nearest(Self.numberOfReservedWakes, in: settings.scheduledWakes, after: now, calendar: calendar)
        let coolingCheckDate = isCutOffByLowBattery || !canTurnBackOnAfterCooling(settings, conditions) ? nil : overheatingCutoff?.nextCheck
        return KeepAwakeDecision(
            status: status(under: conditions),
            scheduledWakeResults: scheduledWakeResults,
            upcomingWakes: upcomingWakes,
            coolingCheckDate: coolingCheckDate,
            coolingCheckResult: coolingCheckResult,
            nextDecisionDate: (reasons.compactMap(\.endsAt) + screenRequests.map(\.endsAt) + upcomingWakes.map(\.date) + [coolingCheckDate].compactMap(\.self)).min()
        )
    }

    private func status(under conditions: PowerConditions) -> NonstopStatus {
        var status = NonstopStatus()
        status.keepAwakeReasons = reasons
        status.automaticOffReason = isCutOffByLowBattery ? .lowBattery : overheatingCutoff != nil ? .overheated : stopReason
        status.isKeptOnDespiteLowBattery = isKeptOnDespiteLowBattery
        status.batteryPercent = conditions.batteryPercent
        status.isPowerAdapterConnected = conditions.isPowerAdapterConnected
        status.isLidClosed = conditions.isLidClosed ?? false
        status.screenRequests = screenRequests
        status.savesBatteryWhileOn = settings?.slowsAppsToSaveBattery == true && conditions.isRunningOnBatteryWithLidClosedAndNoDisplay
        status.callingProcessesOfAgents = callingProcessesOfAgents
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
        if overheatingCutoff != nil {
            // 다시 켤 수 없는 동안 에이전트가 켜면 에이전트의 것만 켜짐
            if let settings, !canTurnBackOnAfterCooling(settings, conditions) { turnedOn.reasons = [] }
            turnedOn.overheatingCutoff = nil
        }
        turnedOn.reasons.removeAll { $0.trigger.agentName == request.agentName }
        turnedOn.addReason(KeepAwakeReason(.requestedByAgent(name: request.agentName, note: request.note), endsAt: request.endsAt))
        var preview = turnedOn
        if let limit = preview.decide(under: conditions, now: now, calendar: calendar).status.automaticOffReason { throw .stoppedByLimit(limit) }
        self = turnedOn
        callingProcessesOfAgents[request.agentName] = request.callingProcesses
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
        overheatingCutoff = nil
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
        let hasEndTimeChosenByUser = reasons.contains { $0.trigger == .turnedOnByUser && $0.endsAt != nil }
        for trigger in nowMet where !metConditions.contains(trigger) && !hasEndTimeChosenByUser { addReason(KeepAwakeReason(trigger)) }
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

    private mutating func updateOverheatingCutoff(_ settings: NonstopSettings, _ conditions: PowerConditions, now: Date) -> KeepAwakeDecision.CoolingCheckResult? {
        guard settings.turnsOffWhenOverheated, !reasons.isEmpty else {
            overheatingCutoff = nil
            return nil
        }
        let isOverheated = conditions.thermalPressureLevel.map { $0 >= Self.overheatedThermalPressureLevel } ?? true
        guard let cutoff = overheatingCutoff else {
            // 가방 안에서 뜨거워지는 것을 막는 제한이므로 모니터로 쓰는 동안에는 끄지 않음. 앱은 연결하자마자 외부 화면을 알려 주므로 그 전에는 끄지 않고 기다림
            // 덮개 값이 없는 맥(Mac mini 등)은 덮개가 없는 것이므로 해당하지 않음
            if conditions.isLidClosed == true, conditions.hasExternalDisplay == false, isOverheated, !isCutOffByLowBattery {
                let firstCheck = now + Self.coolingCheckInterval
                overheatingCutoff = OverheatingCutoff(earliestEnd: firstCheck, nextCheck: firstCheck)
            }
            return nil
        }
        let canTurnBackOn = canTurnBackOnAfterCooling(settings, conditions)
        let isLimitedByHeat = conditions.isLidClosed == true && conditions.hasExternalDisplay != true
        if canTurnBackOn, !isLimitedByHeat || (!isOverheated && now >= cutoff.earliestEnd) {
            overheatingCutoff = nil
            return .cooledDown
        }
        guard now >= cutoff.nextCheck else { return nil }
        overheatingCutoff?.nextCheck = now + Self.coolingCheckInterval
        return canTurnBackOn ? .stillOverheated : nil
    }

    private func canTurnBackOnAfterCooling(_ settings: NonstopSettings, _ conditions: PowerConditions) -> Bool {
        settings.turningBackOnAfterCooling == .always || conditions.isPowerAdapterConnected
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
