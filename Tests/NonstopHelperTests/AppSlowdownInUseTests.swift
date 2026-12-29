import Foundation
import NonstopCore
import Testing
@testable import Nonstop
@testable import NonstopHelperKit

// 앱과 도우미를 이어서, 조작할 때마다 실제로 느려지고 되돌아오는지 봄
@MainActor
struct AppSlowdownInUseTests {
    private let processControl = FakeProcessControl()

    private func makeNonstop() async -> NonstopInUse {
        processControl.start(10, "/Applications/Drawing.app/Contents/MacOS/Drawing")
        var settings = NonstopSettings()
        settings.slowsAppsToSaveBattery = true
        let nonstop = await NonstopInUse(settings: settings, processControl: processControl)
        for action in [.choose(.indefinite), .connectDisplay, .disconnectDisplay, .closeLid] as [UsageAction] { await nonstop.perform(action) }
        return nonstop
    }

    private func expectSlowed(_ isSlowed: Bool, after event: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
        try await waitUntil { processControl.slowedPIDs.isEmpty != isSlowed }
        #expect(processControl.slowedPIDs == (isSlowed ? [10] : []), "\(event)", sourceLocation: sourceLocation)
    }

    @Test(arguments: [
        (stops: UsageAction.openLid, resumes: UsageAction.closeLid), (.plugIn, .unplug), (.connectDisplay, .disconnectDisplay), (.switchOff, .switchOn), (.batteryDrops(to: 20), .keepOnDespiteLowBattery),
    ])
    func appsAreRestoredAsSoonAsAnyConditionEnds(stops: UsageAction, resumes: UsageAction) async throws {
        let nonstop = await makeNonstop()
        try await expectSlowed(true, after: "덮음")
        #expect(nonstop.model.status.isSavingBattery)
        await nonstop.perform(stops)
        try await expectSlowed(false, after: "\(stops)")
        #expect(!nonstop.model.status.isSavingBattery)
        await nonstop.perform(resumes)
        try await expectSlowed(true, after: "\(resumes)")
    }

    @Test func appsAreRestoredWhenNonstopQuitsOrCrashes() async throws {
        let nonstop = await makeNonstop()
        try await expectSlowed(true, after: "덮음")
        nonstop.crashApp()
        #expect(processControl.slowedPIDs.isEmpty, "갑자기 끝남")
        await nonstop.relaunchCrashedApp()
        try await expectSlowed(false, after: "다시 뜸")
        await nonstop.perform(.switchOn)
        try await expectSlowed(true, after: "다시 켬")
        await nonstop.perform(.restartApp)
        try await expectSlowed(false, after: "종료")
    }

    // 끊긴 동안의 상태는 아끼는 중이 아니므로 되돌리고, 도우미가 다시 뜨면 이어서 느리게 함
    @Test func slowingContinuesAfterTheHelperRestarts() async throws {
        let nonstop = await makeNonstop()
        try await expectSlowed(true, after: "덮음")
        #expect(!nonstop.model.status.whileHelperIsAway.isSavingBattery)
        await nonstop.perform(.helperCrashes)
        try await expectSlowed(true, after: "도우미가 다시 뜸")
        #expect(nonstop.model.status.isSavingBattery)
    }

    @Test func theAgentIsStillKnownAfterTheHelperRestarts() async throws {
        let nonstop = await makeNonstop()
        let app = try #require(processControl.processes.first?.identity)
        try nonstop.helper.controller.carryOut(.turnOnForAgent(AgentKeepAwakeRequest(agentName: "Claude", endsAt: nonstop.now + 3600, callingProcesses: [app])))
        try await expectSlowed(false, after: "에이전트가 켬")
        await nonstop.perform(.helperCrashes)
        try await waitUntil { nonstop.model.status.callingProcessesOfAgents == ["Claude": [app]] }
        #expect(nonstop.model.status.callingProcessesOfAgents == ["Claude": [app]])
        try await expectSlowed(false, after: "도우미가 다시 뜸")
    }
}
