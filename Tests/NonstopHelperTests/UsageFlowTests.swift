import Foundation
import NonstopCore
import Testing

@MainActor
struct UsageFlowTests {
    @Test(arguments: UsageFlow.all)
    func panelTellsWhatReallyHappens(_ flow: UsageFlow) async {
        let nonstop = await NonstopInUse(isPowerAdapterConnected: flow.startsWithPowerAdapter, startingAt: flow.start, settings: flow.settings)
        for (index, step) in flow.steps.enumerated() {
            await nonstop.perform(step.action)
            #expect(nonstop.panel == step.panel, "\(index + 1)번째 \(step.action)")
            #expect(nonstop.isSleepDisabled == nonstop.isShownAsOn, "\(index + 1)번째 \(step.action)")
        }
    }

    @Test(arguments: [(hasExternalDisplay: true, sleepRequestCount: 0), (false, 1)])
    func endingWithTheLidClosedSleepsOnlyWithoutAnExternalDisplay(hasExternalDisplay: Bool, sleepRequestCount: Int) async throws {
        let nonstop = await NonstopInUse(isPowerAdapterConnected: true)
        for action in [hasExternalDisplay ? .connectDisplay : .disconnectDisplay, .choose(.minutes(120)), .closeLid, .pass(minutes: 120)] as [UsageAction] { await nonstop.perform(action) }
        #expect(!nonstop.isShownAsOn)
        if sleepRequestCount > 0 { try await waitUntil { nonstop.helper.sleepControl.sleepRequestCount > 0 } }
        try await Task.sleep(for: .milliseconds(100))
        #expect(nonstop.helper.sleepControl.sleepRequestCount == sleepRequestCount)
    }

    // 조작을 어떤 순서로 섞어도, 끝난 뒤 가만히 두면 패널에 적힌 대로 꺼지거나 이어져야 함
    @Test(arguments: [false, true])
    func panelIsRightAfterAnyOrderOfActions(startsWithPowerAdapter: Bool) async {
        // 세 번까지 섞으면 1분 넘게 걸리므로, 켜고 끄는 판단을 바꿨을 때만 NONSTOP_FLOW_LENGTH=3으로 돌림
        let actionCount = ProcessInfo.processInfo.environment["NONSTOP_FLOW_LENGTH"].flatMap(Int.init) ?? 2
        var orders: [[UsageAction]] = [[]]
        for _ in 0..<actionCount { orders = orders.flatMap { order in Self.actionsToMix.map { order + [$0] } } }
        for order in orders where Set(order).count == order.count {
            if let mistake = await firstMistake(in: order, startsWithPowerAdapter: startsWithPowerAdapter) { Issue.record("\(order.map { "\($0)" }.joined(separator: " > ")): \(mistake)") }
        }
    }

    private static let actionsToMix: [UsageAction] = [
        .plugIn, .unplug, .choose(.indefinite), .choose(.minutes(120)), .chooseCustomEnd, .switchOff, .switchOn, .pass(minutes: 60), .pass(minutes: 120),
        .agentTurnsOn(minutes: 90), .batteryDrops(to: 20), .keepOnDespiteLowBattery, .closeLid, .overheat, .coolDown, .connectWiFi, .disconnectWiFi, .helperCrashes, .restartApp,
    ]

    private func firstMistake(in order: [UsageAction], startsWithPowerAdapter: Bool) async -> String? {
        let nonstop = await NonstopInUse(isPowerAdapterConnected: startsWithPowerAdapter, settings: UsageFlow.settingsWithOfficeWiFi)
        for action in order {
            let chosenBefore = nonstop.now
            await nonstop.perform(action)
            if nonstop.isSleepDisabled != nonstop.isShownAsOn { return "\(action) 뒤 표시와 실제가 다름: \(nonstop.panel)" }
            if action == .choose(.minutes(120)), nonstop.isShownAsOn, nonstop.shownEndDate.map({ $0 < chosenBefore + 7200 }) ?? true { return "2시간을 골랐는데 \(nonstop.panel)" }
            if action == .choose(.indefinite), nonstop.isShownAsOn, nonstop.shownEndDate != nil { return "무기한을 골랐는데 \(nonstop.panel)" }
            if action == .switchOff, nonstop.isShownAsOn { return "껐는데 \(nonstop.panel)" }
        }
        let panel = nonstop.panel, wasOn = nonstop.isShownAsOn
        guard let endDate = nonstop.shownEndDate else {
            // 과열로 꺼졌다가 식었으면 저절로 다시 켜짐
            let isOnLater = wasOn || nonstop.turnsBackOnWhenLeftAlone
            await nonstop.perform(.pass(minutes: 60 * 24))
            return nonstop.isShownAsOn == isOnLater && nonstop.isSleepDisabled == isOnLater ? nil : "\(panel)인데 하루 뒤 \(nonstop.panel)"
        }
        await nonstop.perform(.pass(minutes: Int(endDate.timeIntervalSince(nonstop.now) / 60) - 1))
        if !nonstop.isShownAsOn { return "\(panel)인데 그 전에 \(nonstop.panel)" }
        await nonstop.perform(.pass(minutes: 1))
        return nonstop.isShownAsOn || nonstop.isSleepDisabled ? "\(panel)인데 그때 \(nonstop.panel)" : nil
    }
}
