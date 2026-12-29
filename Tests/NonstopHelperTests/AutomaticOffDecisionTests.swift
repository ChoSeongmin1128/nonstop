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

    @Test func overheatingWithTheLidClosedTurnsOffForGood() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.thermalPressureLevel = 4 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 1 }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.thermalPressureLevel = 2 }
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        #expect(scenario.status.automaticOffReason == .overheated)
        scenario.changeConditions { $0.thermalPressureLevel = 0 }
        #expect(!scenario.isOn)
        try scenario.send(.turnOn(.indefinite))
        #expect(scenario.isOn)
        #expect(scenario.status.automaticOffReason == nil)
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
