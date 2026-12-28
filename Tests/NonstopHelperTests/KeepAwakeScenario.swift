import NonstopCore
import Foundation
@testable import NonstopHelperKit

struct KeepAwakeScenario {
    var machine = KeepAwakeStateMachine()
    var conditions = PowerConditions()
    var settings = NonstopSettings()
    var now = december2026(28, 18, 0)
    private(set) var decision: KeepAwakeDecision

    init(isPowerAdapterConnected: Bool = false, batteryPercent: Int? = 80, attachesApp: Bool = true, settings: NonstopSettings = NonstopSettings()) {
        self.settings = settings
        conditions.isPowerAdapterConnected = isPowerAdapterConnected
        conditions.batteryPercent = batteryPercent
        conditions.isLidClosed = false
        conditions.closedLidCausesSleep = true
        conditions.thermalPressureLevel = 0
        if attachesApp { machine.attachApp(settings: settings) }
        decision = machine.decide(under: conditions, now: now, calendar: seoul)
    }

    var status: NonstopStatus { decision.status }
    var isOn: Bool { status.isOn }
    var triggers: [KeepAwakeReason.Trigger] { status.keepAwakeReasons.map(\.trigger) }

    mutating func decide() { decision = machine.decide(under: conditions, now: now, calendar: seoul) }

    mutating func send(_ command: NonstopCommand) throws {
        try machine.carryOut(command, under: conditions, now: now, calendar: seoul)
        decide()
    }

    mutating func changeConditions(_ change: (inout PowerConditions) -> Void) {
        change(&conditions)
        decide()
    }

    mutating func changeSettings(_ change: (inout NonstopSettings) -> Void) throws {
        change(&settings)
        try send(.changeSettings(settings))
    }

    mutating func connectWiFi(_ networkName: String?) throws {
        try machine.reportConnectedWiFi(networkName: networkName)
        decide()
    }

    mutating func pass(minutes: Double) {
        now += minutes * 60
        decide()
    }
}
