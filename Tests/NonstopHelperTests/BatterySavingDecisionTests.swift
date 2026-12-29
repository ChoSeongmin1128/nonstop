import Foundation
import NonstopCore
import Testing
@testable import NonstopHelperKit

struct BatterySavingDecisionTests {
    private static let settings: NonstopSettings = {
        var settings = NonstopSettings()
        settings.slowsAppsToSaveBattery = true
        return settings
    }()
    private static let shell = ProcessIdentity(pid: 20, startMicrosecondsSince1970: 1)

    private func scenario(settings: NonstopSettings = settings) throws -> KeepAwakeScenario {
        var scenario = KeepAwakeScenario(settings: settings)
        try scenario.send(.turnOn(.indefinite))
        scenario.changeConditions { $0.isLidClosed = true }
        return scenario
    }

    @Test(arguments: 0..<32)
    func savesOnlyWhenEveryConditionIsMet(combination: Int) throws {
        func isMet(_ index: Int) -> Bool { combination & (1 << index) != 0 }
        var settings = Self.settings
        settings.slowsAppsToSaveBattery = isMet(4)
        settings.turnsOnWhenPowerAdapterConnects = false
        var scenario = KeepAwakeScenario(settings: settings)
        if isMet(0) { try scenario.send(.turnOn(.indefinite)) }
        scenario.changeConditions {
            $0.isLidClosed = isMet(1)
            $0.isPowerAdapterConnected = !isMet(2)
            $0.hasExternalDisplay = !isMet(3)
        }
        #expect(scenario.status.isSavingBattery == (combination == 31))
    }

    @Test func isOffByDefault() throws { #expect(try !scenario(settings: NonstopSettings()).status.isSavingBattery) }

    @Test func unknownLidOrDisplayDoesNotSave() throws {
        var scenario = try scenario()
        #expect(scenario.status.isSavingBattery)
        scenario.changeConditions { $0.hasExternalDisplay = nil }
        #expect(!scenario.status.isSavingBattery)
        scenario.changeConditions { $0.hasExternalDisplay = false; $0.isLidClosed = nil }
        #expect(!scenario.status.isSavingBattery)
    }

    @Test func turningOffForAnyReasonStopsSaving() throws {
        var scenario = try scenario()
        scenario.changeConditions { $0.batteryPercent = 20 }
        #expect(!scenario.status.isSavingBattery)
        scenario = try self.scenario()
        scenario.changeConditions { $0.thermalPressureLevel = 2 }
        #expect(!scenario.status.isSavingBattery)
        scenario = try self.scenario()
        var failed = scenario.status
        failed.sleepSettingFailure = .couldNotTurnOn
        #expect(!failed.isSavingBattery)
    }

    @Test func callingProcessesAreKnownOnlyWhileTheAgentKeepsTheMacOn() throws {
        var scenario = try scenario()
        func turnOn(_ name: String, minutes: Double) throws {
            try scenario.send(.turnOnForAgent(AgentKeepAwakeRequest(agentName: name, endsAt: scenario.now + minutes * 60, callingProcesses: [Self.shell])))
        }
        try turnOn("Claude", minutes: 60)
        try turnOn("Codex", minutes: 30)
        #expect(scenario.status.callingProcessesOfAgents == ["Claude": [Self.shell], "Codex": [Self.shell]])
        scenario.pass(minutes: 30)
        #expect(scenario.status.callingProcessesOfAgents == ["Claude": [Self.shell]])
        try scenario.send(.turnOffForAgent(name: "Claude"))
        #expect(scenario.status.callingProcessesOfAgents.isEmpty)
        try turnOn("Claude", minutes: 60)
        try scenario.send(.turnOff)
        #expect(scenario.status.callingProcessesOfAgents.isEmpty)
    }
}
