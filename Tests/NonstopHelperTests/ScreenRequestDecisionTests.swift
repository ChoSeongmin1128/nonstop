import Foundation
import NonstopCore
import Testing
@testable import NonstopHelperKit

struct ScreenRequestDecisionTests {
    @Test func screenRequestLastsUntilItsEndEvenWhileNonstopIsOff() throws {
        var scenario = KeepAwakeScenario()
        let request = AgentScreenRequest(agentName: "Claude", endsAt: scenario.now + 600)
        try scenario.send(.turnScreenOnForAgent(request))
        #expect(scenario.status.screenRequests == [request])
        #expect(!scenario.isOn)
        #expect(scenario.decision.nextDecisionDate == request.endsAt)
        scenario.pass(minutes: 10)
        #expect(scenario.status.screenRequests.isEmpty)
    }

    @Test func eachAgentHasOneRequestAndEndsOnlyItsOwn() throws {
        var scenario = KeepAwakeScenario()
        try scenario.send(.turnScreenOnForAgent(AgentScreenRequest(agentName: "Claude", endsAt: scenario.now + 600)))
        try scenario.send(.turnScreenOnForAgent(AgentScreenRequest(agentName: "Codex", endsAt: scenario.now + 600)))
        try scenario.send(.turnScreenOnForAgent(AgentScreenRequest(agentName: "Claude", endsAt: scenario.now + 1200)))
        #expect(scenario.status.screenRequests.map(\.agentName) == ["Codex", "Claude"])
        try scenario.send(.endScreenRequestOfAgent(name: "Claude"))
        #expect(scenario.status.screenRequests.map(\.agentName) == ["Codex"])
        #expect(throws: HelperFailure.nothingTurnedOnByAgent(name: "Claude")) { try scenario.send(.endScreenRequestOfAgent(name: "Claude")) }
        #expect(throws: HelperFailure.endTimeNotInFuture) { try scenario.send(.turnScreenOnForAgent(AgentScreenRequest(agentName: "Claude", endsAt: scenario.now))) }
    }
}
