import Foundation
import NonstopCore
import Observation

@MainActor
final class UnusedScreenController {
    struct FollowedState: Equatable, Sendable {
        var isNonstopOn = false
        var isLidClosed = false
        var isRequestedByAgent = false
        var mode = ScreenMode.darkenWhenUnused
        var unusedScreen = UnusedScreenSettings()
        var locksWhenLidOpens = false
    }

    private let screenControl: any ScreenControl
    private let now: () -> Date
    private var state = FollowedState()
    private var plan = ScreenPlan(for: ScreenSituation())
    private var lastUseDate: Date
    private var hasLockedSinceLastUse = false
    private var isWatchingMouse = false
    private var nextCheck: Task<Void, Never>?

    init(screenControl: any ScreenControl, now: @escaping () -> Date = { .now }) {
        self.screenControl = screenControl
        self.now = now
        lastUseDate = now()
    }

    func startFollowing(_ model: AppModel) {
        Task { [weak self] in
            for await state in Observations({
                FollowedState(
                    isNonstopOn: model.status.isOn, isLidClosed: model.status.isLidClosed, isRequestedByAgent: !model.status.screenRequests.isEmpty,
                    mode: model.settings.screenMode, unusedScreen: model.settings.unusedScreen, locksWhenLidOpens: model.settings.locksWhenLidOpens
                )
            }) { self?.change(to: state) }
        }
    }

    func change(to newState: FollowedState) {
        let previousState = state
        state = newState
        if newState.isRequestedByAgent, !previousState.isRequestedByAgent { screenControl.wakeDisplays() }
        // 켜거나 덮개를 여닫은 것도 맥을 쓴 것으로 봄
        if newState.isNonstopOn != previousState.isNonstopOn || newState.isLidClosed != previousState.isLidClosed { noteUse() }
        let hasOpenedLid = previousState.isLidClosed && !newState.isLidClosed
        if hasOpenedLid, newState.isNonstopOn, newState.locksWhenLidOpens { screenControl.lockScreen() }
        watchMouseIfNeeded()
        carryOutPlan()
    }

    func displaysDidChange() {
        if let darkening = plan.darkening { screenControl.darkenDisplays(darkening) } else { screenControl.restoreLeftoverBrightness() }
        carryOutPlan()
    }

    func restoreBeforeQuitting() async {
        nextCheck?.cancel()
        guard plan.darkening != nil else { return }
        plan = ScreenPlan(for: ScreenSituation())
        screenControl.restoreDisplays()
        await screenControl.waitUntilDisplaysAreRestored()
    }

    func carryOutPlan() {
        lastUseDate = max(lastUseDate, now().addingTimeInterval(-screenControl.timeSinceLastKeyPress))
        var newPlan = currentPlan()
        if newPlan.darkening != nil, plan.darkening == nil, screenControl.areDisplaysKeptOnByAnotherApp {
            noteUse()
            newPlan = currentPlan()
        }
        screenControl.setDisplaysKeptOn(newPlan.keepsDisplaysOn)
        if newPlan.darkening != plan.darkening {
            if let darkening = newPlan.darkening { screenControl.darkenDisplays(darkening) } else { screenControl.restoreDisplays() }
        }
        if newPlan.locksScreen, !hasLockedSinceLastUse {
            hasLockedSinceLastUse = true
            screenControl.lockScreen()
        }
        plan = newPlan
        scheduleNextCheck(after: newPlan.timeUntilNextCheck)
    }

    private func currentPlan() -> ScreenPlan {
        ScreenPlan(for: ScreenSituation(
            isNonstopOn: state.isNonstopOn, mode: state.mode, unusedScreen: state.unusedScreen, isLidClosed: state.isLidClosed,
            hasExternalDisplay: screenControl.hasExternalDisplay, isRequestedByAgent: state.isRequestedByAgent, timeSinceLastUse: now().timeIntervalSince(lastUseDate)
        ))
    }

    private func noteUse() {
        lastUseDate = now()
        hasLockedSinceLastUse = false
    }

    private func watchMouseIfNeeded() {
        let needsWatching = state.isNonstopOn && state.mode == .darkenWhenUnused
        guard needsWatching != isWatchingMouse else { return }
        isWatchingMouse = needsWatching
        guard needsWatching else { return screenControl.stopWatchingMouse() }
        screenControl.startWatchingMouse { [weak self] in
            guard let self else { return }
            noteUse()
            if plan.darkening != nil { carryOutPlan() }
        }
    }

    private func scheduleNextCheck(after time: TimeInterval?) {
        nextCheck?.cancel()
        nextCheck = time.map { time in
            Task { [weak self] in
                do { try await Task.sleep(for: .seconds(time)) } catch { return }
                self?.carryOutPlan()
            }
        }
    }
}
