import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

struct KeepAwakeReasonDecisionTests {
    private let agentRequest = AgentKeepAwakeRequest(agentName: "Claude", note: "야간 빌드", endsAt: december2026(28, 20, 0))

    @Test func nothingIsOnWithoutTheApp() {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true, attachesApp: false)
        #expect(!scenario.isOn)
        for command in [NonstopCommand.turnOn(.indefinite), .turnOnForAgent(agentRequest)] {
            #expect(throws: HelperFailure.appNotRunning) { try scenario.send(command) }
        }
        #expect(throws: HelperFailure.appNotRunning) { try scenario.connectWiFi("Office") }
    }

    @Test func detachingTheAppRemovesEveryReason() throws {
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true, settings: settings)
        try scenario.send(.turnOn(.indefinite))
        scenario.machine.detachApp()
        scenario.decide()
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        #expect(scenario.decision.upcomingWakes.isEmpty)
        #expect(scenario.decision.nextDecisionDate == nil)
    }

    @Test func powerAdapterTurnsOnOnlyWhenItsSettingIsOn() throws {
        var scenario = KeepAwakeScenario()
        #expect(!scenario.isOn)
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.triggers == [.powerAdapterConnected])
        try scenario.changeSettings { $0.turnsOnWhenPowerAdapterConnects = false }
        #expect(!scenario.isOn)
    }

    @Test func disconnectingThePowerAdapterKeepsNonstopOnUntilTheUserTurnsItOff() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        #expect(scenario.status.keepAwakeReasons == [KeepAwakeReason(.turnedOnByUser)])
        scenario.changeConditions { $0.isLidClosed = true }
        scenario.pass(minutes: 600)
        #expect(scenario.isOn)
        try scenario.send(.turnOff)
        #expect(!scenario.isOn)
    }

    @Test func disconnectingThePowerAdapterDoesNotTurnOnWhatTheUserTurnedOff() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOff)
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        #expect(!scenario.isOn)
    }

    @Test func disconnectingThePowerAdapterStillTurnsOffWhenTheBatteryIsLow() {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true, batteryPercent: 21)
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        #expect(scenario.isOn)
        scenario.changeConditions { $0.batteryPercent = 20 }
        #expect(!scenario.isOn)
    }

    @Test func disconnectingThePowerAdapterDoesNotEndWithAnAgentsRequest() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", endsAt: scenario.now + 600)))
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        scenario.pass(minutes: 11)
        #expect(scenario.triggers == [.turnedOnByUser])
    }

    @Test func powerAdapterAlreadyConnectedWhenTheAppStartsTurnsOn() {
        #expect(KeepAwakeScenario(isPowerAdapterConnected: true).isOn)
    }

    @Test func turningOffLastsUntilTheConditionIsMetAgain() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOff)
        #expect(!scenario.isOn)
        scenario.pass(minutes: 60)
        scenario.changeConditions { $0.batteryPercent = 90 }
        #expect(!scenario.isOn)
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        scenario.changeConditions { $0.isPowerAdapterConnected = true }
        #expect(scenario.isOn)
    }

    @Test func enabledWiFiNetworkTurnsOnWhileItIsConnected() throws {
        var settings = NonstopSettings()
        settings.wifiAutoOnRules = [WiFiAutoOnRule(networkName: "Office"), WiFiAutoOnRule(networkName: "Cafe", isEnabled: false)]
        var scenario = KeepAwakeScenario(settings: settings)
        for otherNetworkName in ["Home", "Cafe", nil] {
            try scenario.connectWiFi(otherNetworkName)
            #expect(!scenario.isOn)
        }
        try scenario.connectWiFi("Office")
        #expect(scenario.triggers == [.wifiConnected(networkName: "Office")])
        try scenario.connectWiFi(nil)
        #expect(!scenario.isOn)
    }

    @Test func losingAConditionKeepsTheOtherReasons() throws {
        var scenario = KeepAwakeScenario(isPowerAdapterConnected: true)
        try scenario.send(.turnOn(.minutes(120)))
        scenario.changeConditions { $0.isPowerAdapterConnected = false }
        #expect(scenario.triggers == [.turnedOnByUser])
    }

    @Test func reasonEndsAtItsEndTime() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.minutes(120)))
        #expect(scenario.decision.nextDecisionDate == december2026(28, 20, 0))
        scenario.pass(minutes: 119)
        #expect(scenario.isOn)
        scenario.pass(minutes: 1)
        #expect(!scenario.isOn)
        #expect(scenario.status.keepAwakeReasons.isEmpty)
        try scenario.send(.turnOn(.untilClockTime(ClockTime(hour: 7, minute: 0))))
        #expect(scenario.decision.nextDecisionDate == december2026(29, 7, 0))
    }

    @Test func turningOnAgainReplacesTheEnd() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.minutes(30)))
        try scenario.send(.turnOn(.indefinite))
        #expect(scenario.status.keepAwakeReasons == [KeepAwakeReason(.turnedOnByUser)])
    }

    @Test func agentTurnsOffOnlyWhatItTurnedOn() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOn(.indefinite))
        try scenario.send(.turnOnForAgent(agentRequest))
        try scenario.send(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Codex", endsAt: december2026(28, 19, 0))))
        try scenario.send(.turnOffForAgent(name: "Claude"))
        #expect(scenario.triggers == [.turnedOnByUser, .requestedByAgent(name: "Codex", note: nil)])
        #expect(throws: HelperFailure.nothingTurnedOnByAgent(name: "Claude")) { try scenario.send(.turnOffForAgent(name: "Claude")) }
    }

    @Test func agentRequestReplacesItsPreviousRequest() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnOnForAgent(agentRequest))
        try scenario.send(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", endsAt: december2026(28, 19, 0))))
        #expect(scenario.status.keepAwakeReasons == [KeepAwakeReason(.requestedByAgent(name: "Claude", note: nil), endsAt: december2026(28, 19, 0))])
    }

    @Test func agentNeedsAnEndTimeInTheFuture() {
        var scenario = KeepAwakeScenario()
        #expect(throws: HelperFailure.endTimeNotInFuture) {
            try scenario.send(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", endsAt: scenario.now)))
        }
    }
}
