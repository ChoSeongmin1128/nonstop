import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

struct AutomaticOffDecisionTests {
    private let agentRequest = AgentKeepAwakeRequest(agentName: "Claude", endsAt: december2026(28, 20, 0))

    private func scenarioCutOffByLowBattery(settings: NonstopSettings = NonstopSettings()) throws -> KeepAwakeScenario {
        var scenario = KeepAwakeScenario(batteryPercent: 21, settings: settings)
        try scenario.send(.turnOn(.indefinite))
        #expect(scenario.isOn)
        scenario.changeConditions { $0.batteryPercent = 20 }
        #expect(!scenario.isOn)
        #expect(scenario.status.automaticOffReason == .lowBattery)
        return scenario
    }

    @Test func lowBatteryWaitsForThePowerAdapterThenTurnsBackOn() throws {
        var scenario = try scenarioCutOffByLowBattery()
        scenario.changeConditions { $0.batteryPercent = 21 }
        #expect(!scenario.isOn)
        try scenario.changeSettings { $0.turnsOnWhenPowerAdapterConnects = false }
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.triggers == [.turnedOnByUser])
        #expect(scenario.isOn)
    }

    @Test func lowBatteryReasonsEndAtThePowerAdapterWhenTurningBackOnIsDisabled() throws {
        var settings = NonstopSettings()
        settings.lowBatteryCutoff.turnsBackOnWhenPowerAdapterConnects = false
        settings.turnsOnWhenPowerAdapterConnects = false
        var scenario = try scenarioCutOffByLowBattery(settings: settings)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        #expect(scenario.status.automaticOffReason == nil)
    }

    @Test func lowBatteryDoesNotMatterWithThePowerAdapterOrWithoutTheCutoff() throws {
        #expect(KeepAwakeScenario(isPowerAdapterConnected: true, batteryPercent: 5).isOn)
        var settings = NonstopSettings()
        settings.lowBatteryCutoff.isEnabled = false
        var scenario = KeepAwakeScenario(batteryPercent: 5, settings: settings)
        try scenario.send(.turnOn(.indefinite))
        #expect(scenario.isOn)
    }

    @Test func unreadableBatteryTurnsOff() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.batteryPercent = nil }
        #expect(!scenario.isOn)
        #expect(!scenario.status.canBeKeptOnDespiteLowBattery(LowBatteryCutoff()))
        #expect(throws: HelperFailure.batteryTooLowToKeepOn) { try scenario.send(.keepOnDespiteLowBattery) }
    }

    @Test func keepingOnDespiteLowBatteryLastsUntilHalfThePercent() throws {
        var scenario = try scenarioCutOffByLowBattery()
        try scenario.send(.keepOnDespiteLowBattery)
        #expect(scenario.isOn)
        #expect(scenario.status.isKeptOnDespiteLowBattery)
        scenario.changeConditions { $0.batteryPercent = 11 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.batteryPercent = 10 }
        #expect(!scenario.isOn)
        #expect(!scenario.status.canBeKeptOnDespiteLowBattery(LowBatteryCutoff()))
        #expect(throws: HelperFailure.batteryTooLowToKeepOn) { try scenario.send(.keepOnDespiteLowBattery) }
    }

    @Test func keepingOnDespiteLowBatteryEndsWithThePowerAdapterOrTurningOff() throws {
        var scenario = try scenarioCutOffByLowBattery()
        try scenario.send(.keepOnDespiteLowBattery)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(!scenario.status.isKeptOnDespiteLowBattery)
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        #expect(!scenario.isOn)
        try scenario.send(.keepOnDespiteLowBattery)
        try scenario.send(.turnOff)
        #expect(!scenario.status.isKeptOnDespiteLowBattery)
        try scenario.send(.turnOn(.indefinite))
        #expect(!scenario.isOn)
    }

    @Test func cannotKeepOnWhenLowBatteryIsNotTheReason() {
        var scenario = KeepAwakeScenario()
        #expect(throws: HelperFailure.batteryTooLowToKeepOn) { try scenario.send(.keepOnDespiteLowBattery) }
    }

    @Test func loweringTheCutoffTurnsBackOn() throws {
        var scenario = try scenarioCutOffByLowBattery()
        try scenario.changeSettings { $0.lowBatteryCutoff.percent = 10 }
        #expect(scenario.isOn)
    }

    @Test func agentCannotPassALimit() throws {
        var scenario = KeepAwakeScenario(batteryPercent: 15)
        #expect(throws: HelperFailure.stoppedByLimit(.lowBattery)) { try scenario.send(.turnOnForAgent(agentRequest)) }
        scenario.decide()
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        scenario.changeConditions { $0.batteryPercent = 80; $0.isLidClosed = true; $0.thermalPressureLevel = 2 }
        #expect(throws: HelperFailure.stoppedByLimit(.overheated)) { try scenario.send(.turnOnForAgent(agentRequest)) }
    }

    private func scenarioCutOffByOverheating(settings: NonstopSettings = NonstopSettings(), duration: KeepAwakeDuration = .indefinite) throws -> KeepAwakeScenario {
        var scenario = KeepAwakeScenario(settings: settings)
        try scenario.send(.turnOn(duration))
        scenario.changeConditions { $0.thermalPressureLevel = 4 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 1 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.thermalPressureLevel = 2 }
        #expect(!scenario.isOn)
        #expect(scenario.status.automaticOffReason == .overheated)
        return scenario
    }

    private var settingsTurningBackOnOnlyOnPowerAdapter: NonstopSettings {
        var settings = NonstopSettings()
        settings.turningBackOnAfterCooling = .onlyOnPowerAdapter
        settings.turnsOnWhenPowerAdapterConnects = false
        return settings
    }

    @Test func overheatingTurnsBackOnAtTheCheckAfterCoolingDown() throws {
        var scenario = try scenarioCutOffByOverheating()
        #expect(scenario.decision.wakeDates == [december2026(28, 18, 10)])
        #expect(scenario.decision.nextDecisionDate == december2026(28, 18, 10))
        scenario.changeConditions { $0.thermalPressureLevel = 0 }
        scenario.pass(minutes: 9)
        #expect(!scenario.isOn)
        scenario.pass(minutes: 1)
        #expect(scenario.triggers == [.turnedOnByUser])
        #expect(scenario.isOn)
        #expect(scenario.decision.coolingCheckResult == .cooledDown)
        #expect(scenario.decision.wakeDates.isEmpty)
    }

    @Test func stillOverheatedAtTheCheckIsCheckedAgainAndTurnsOnAsSoonAsItCools() throws {
        var scenario = try scenarioCutOffByOverheating()
        scenario.pass(minutes: 10)
        #expect(!scenario.isOn)
        #expect(scenario.decision.coolingCheckResult == .stillOverheated)
        #expect(scenario.decision.wakeDates == [december2026(28, 18, 20)])
        // 깨어난 직후에는 잠들기 전의 온도가 읽힐 수 있음
        scenario.changeConditions { $0.thermalPressureLevel = 1 }
        #expect(scenario.isOn)
    }

    @Test func overheatingAgainAfterTurningBackOnTurnsOffAgain() throws {
        var scenario = try scenarioCutOffByOverheating()
        scenario.changeConditions { $0.thermalPressureLevel = 0 }
        scenario.pass(minutes: 10)
        #expect(scenario.isOn)
        scenario.changeConditions { $0.thermalPressureLevel = 2 }
        #expect(scenario.status.automaticOffReason == .overheated)
        #expect(scenario.decision.wakeDates == [december2026(28, 18, 20)])
    }

    @Test func turningBackOnOnlyOnPowerAdapterWaitsForIt() throws {
        var scenario = try scenarioCutOffByOverheating(settings: settingsTurningBackOnOnlyOnPowerAdapter)
        #expect(scenario.decision.wakeDates.isEmpty)
        scenario.changeConditions { $0.thermalPressureLevel = 0 }
        scenario.pass(minutes: 60)
        #expect(!scenario.isOn)
        #expect(scenario.decision.coolingCheckResult == nil)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.triggers == [.turnedOnByUser])
        #expect(scenario.isOn)
    }

    @Test func connectingThePowerAdapterWhileStillOverheatedStartsChecking() throws {
        var scenario = try scenarioCutOffByOverheating(settings: settingsTurningBackOnOnlyOnPowerAdapter)
        scenario.pass(minutes: 25)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(!scenario.isOn)
        #expect(scenario.decision.wakeDates.allSatisfy { $0 > scenario.now } && scenario.decision.wakeDates.count == 1)
    }

    @Test(arguments: [true, false])
    func usingTheMacAgainTurnsBackOnWithoutWaiting(opensLid: Bool) throws {
        var scenario = try scenarioCutOffByOverheating()
        scenario.changeConditions { if opensLid { $0.isLidClosed = false } else { $0.hasExternalDisplay = true } }
        #expect(scenario.isOn)
        #expect(scenario.decision.wakeDates.isEmpty)
    }

    @Test func turningOffOrReachingTheEndWhileOverheatedStaysOff() throws {
        var turnedOff = try scenarioCutOffByOverheating()
        try turnedOff.send(.turnOff)
        #expect(turnedOff.status.automaticOffReason == nil)
        #expect(turnedOff.decision.wakeDates.isEmpty)
        var ended = try scenarioCutOffByOverheating(duration: .minutes(5))
        for var scenario in [turnedOff, ended] {
            scenario.changeConditions { $0.thermalPressureLevel = 0 }
            scenario.pass(minutes: 10)
            #expect(!scenario.isOn)
            #expect(scenario.decision.wakeDates.isEmpty)
        }
        ended.pass(minutes: 5)
        #expect(ended.status.keepAwakeReasons.isEmpty)
    }

    @Test func lowBatteryWhileOverheatedStopsWakingTheMac() throws {
        var scenario = try scenarioCutOffByOverheating()
        scenario.changeConditions { $0.batteryPercent = 20; $0.thermalPressureLevel = 0 }
        #expect(scenario.status.automaticOffReason == .lowBattery)
        #expect(scenario.decision.wakeDates.isEmpty)
        scenario.pass(minutes: 10)
        #expect(!scenario.isOn)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.isOn)
    }

    @Test func agentTurnsOnOnlyItsOwnWhileWaitingForThePowerAdapter() throws {
        var scenario = try scenarioCutOffByOverheating(settings: settingsTurningBackOnOnlyOnPowerAdapter)
        #expect(throws: HelperFailure.stoppedByLimit(.overheated)) { try scenario.send(.turnOnForAgent(agentRequest)) }
        #expect(scenario.triggers == [.turnedOnByUser])
        scenario.changeConditions { $0.thermalPressureLevel = 0 }
        try scenario.send(.turnOnForAgent(agentRequest))
        #expect(scenario.isOn)
        #expect(scenario.triggers.map(\.agentName) == ["Claude"])
    }

    @Test func turningOffTheLimitTurnsBackOn() throws {
        var scenario = try scenarioCutOffByOverheating()
        try scenario.changeSettings { $0.turnsOffWhenOverheated = false }
        #expect(scenario.isOn)
    }

    @Test(arguments: [true, nil] as [Bool?])
    func overheatingTurnsOffOnlyWithoutAnExternalDisplay(hasExternalDisplay: Bool?) throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLidClosed = true; $0.hasExternalDisplay = hasExternalDisplay; $0.thermalPressureLevel = 4 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.hasExternalDisplay = false }
        #expect(scenario.status.automaticOffReason == .overheated)
    }

    @Test func unreadableThermalPressureTurnsOffOnlyWithTheLidClosed() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.thermalPressureLevel = nil }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.isLidClosed = true }
        #expect(!scenario.isOn)
    }

    @Test func overheatingDoesNotTurnOffAMacWithoutALid() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true, batteryPercent: nil)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLidClosed = nil; $0.hasExternalDisplay = false; $0.thermalPressureLevel = 4 }
        #expect(scenario.isOn)
    }

    @Test func overheatingIsIgnoredWhenDisabled() throws {
        var settings = NonstopSettings()
        settings.turnsOffWhenOverheated = false
        var scenario = KeepAwakeScenario(settings: settings)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 4 }
        #expect(scenario.isOn)
    }

    @Test func lowPowerModeTurnsOffOnlyWhenItTurnsOn() throws {
        var settings = NonstopSettings()
        settings.turnsOffWhenLowPowerModeTurnsOn = true
        var scenario = KeepAwakeScenario(settings: settings)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLowPowerModeOn = true }
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        #expect(scenario.status.automaticOffReason == .lowPowerModeTurnedOn)
        try scenario.send(.turnOn(.indefinite))
        scenario.decide()
        #expect(scenario.isOn)
    }

    @Test func lowPowerModeIsIgnoredByDefault() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLowPowerModeOn = true }
        #expect(scenario.isOn)
    }
}
