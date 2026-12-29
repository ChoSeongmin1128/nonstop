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

    enum Use { case openingApp, mouse, key, inputWhileLockedOrOff, turningOnOrOff, lid, displaysWaking, videoOrMeeting }

    var onLockFailure: () -> Void = {}
    var onDisplaysHiddenChange: (Bool) -> Void = { _ in }

    private let screenControl: any ScreenControl
    private let now: () -> Date
    private let log: TroubleshootingLog
    private var state = FollowedState()
    private var plan = ScreenPlan(for: ScreenSituation())
    private var lastUseDate: Date
    private var lastUse = Use.openingApp
    private var hasLockedSinceLastUse = false
    // 어두운 동안 Nonstop이 저절로 꺼지면, 자는 사람 앞에서 화면이 밝아지지 않게 입력이 있을 때까지 어두운 채로 둠
    private var darkeningKeptWhileOff: UnusedScreenSettings.Darkening?
    private var startOfWatchingEveryInput: Date?
    private var isWatchingMouse = false
    private var areDisplaysHidden = false { didSet { if areDisplaysHidden != oldValue { onDisplaysHiddenChange(areDisplaysHidden) } } }
    private var isQuitting = false
    private var nextCheck: Task<Void, Never>?

    init(screenControl: any ScreenControl, now: @escaping () -> Date = { .now }, log: TroubleshootingLog = .shared) {
        self.screenControl = screenControl
        self.now = now
        self.log = log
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
        guard !isQuitting else { return }
        // 단축키로 켜고 끈 것은 사람이 있는 것이므로 먼저 봄
        noteInput()
        let previousState = state, darkeningBefore = darkeningWithoutAgentRequest()
        state = newState
        if newState.isRequestedByAgent, !previousState.isRequestedByAgent { screenControl.wakeDisplays() }
        if newState.isNonstopOn != previousState.isNonstopOn {
            if let darkeningBefore {
                darkeningKeptWhileOff = newState.isNonstopOn ? nil : darkeningBefore
            } else {
                noteUse(.turningOnOrOff)
            }
        }
        // 덮개를 여닫은 것도 맥을 쓴 것으로 봄
        if newState.isLidClosed != previousState.isLidClosed { noteUse(.lid) }
        let hasOpenedLid = previousState.isLidClosed && !newState.isLidClosed
        if hasOpenedLid, newState.isNonstopOn, newState.locksWhenLidOpens { lockScreen() }
        carryOutPlan()
    }

    func displaysDidChange() {
        guard !isQuitting else { return }
        if let darkening = plan.darkening { screenControl.darkenDisplays(darkening) } else { screenControl.restoreLeftoverBrightness() }
        carryOutPlan()
    }

    // 전원 단추로 깨우면 입력이 없고, 깨어나는 동안에는 모니터가 밝기 명령을 놓칠 수 있음
    func displaysDidWake() {
        guard !isQuitting else { return }
        if darkeningKeptWhileOff != nil, !state.isRequestedByAgent {
            noteUse(.displaysWaking)
            carryOutPlan()
        } else if plan.darkening == nil {
            screenControl.restoreLeftoverBrightness()
        }
    }

    func restoreBeforeQuitting() async {
        isQuitting = true
        nextCheck?.cancel()
        if plan.darkening != nil {
            log.note(.screen, "되돌리기 시작. 까닭: 앱을 끝냄")
            screenControl.restoreDisplays()
        }
        plan = ScreenPlan(for: ScreenSituation())
        await screenControl.waitUntilDisplaysAreRestored()
    }

    func carryOutPlan() {
        noteInput()
        var newPlan = currentPlan()
        if newPlan.darkening != nil, plan.darkening == nil, screenControl.isAnotherAppShowingVideoOrMeeting {
            if lastUse != .videoOrMeeting { log.note(.screen, "다른 앱의 영상이나 회의가 있어 어둡게 하지 않음") }
            noteUse(.videoOrMeeting)
            newPlan = currentPlan()
        }
        screenControl.setDisplaysKeptOn(newPlan.keepsDisplaysOn)
        if newPlan.darkening != plan.darkening {
            if let darkening = newPlan.darkening {
                log.note(.screen, "어둡게 함(\(darkening.rawValue)). 입력 없이 \(Int(now().timeIntervalSince(lastUseDate)))초, 마지막은 \(lastUse.logText)")
                screenControl.darkenDisplays(darkening)
            } else {
                log.note(.screen, "되돌리기 시작. 마지막은 \(lastUse.logText), 에이전트의 요청 \(state.isRequestedByAgent ? "있음" : "없음")")
                screenControl.restoreDisplays()
            }
        }
        if newPlan.locksScreen, !hasLockedSinceLastUse {
            hasLockedSinceLastUse = true
            lockScreen()
        }
        plan = newPlan
        watchMouseIfNeeded()
        areDisplaysHidden = newPlan.darkening != nil || (state.isLidClosed && !screenControl.hasExternalDisplay)
        scheduleNextCheck(after: newPlan.timeUntilNextCheck)
    }

    private func currentPlan() -> ScreenPlan { ScreenPlan(for: currentSituation()) }

    private func darkeningWithoutAgentRequest() -> UnusedScreenSettings.Darkening? {
        var situation = currentSituation()
        situation.isRequestedByAgent = false
        return ScreenPlan(for: situation).darkening
    }

    private func currentSituation() -> ScreenSituation {
        ScreenSituation(
            isNonstopOn: state.isNonstopOn, mode: state.mode, unusedScreen: state.unusedScreen, isLidClosed: state.isLidClosed,
            hasExternalDisplay: screenControl.hasExternalDisplay, isRequestedByAgent: state.isRequestedByAgent, timeSinceLastUse: now().timeIntervalSince(lastUseDate),
            darkeningKeptWhileOff: darkeningKeptWhileOff
        )
    }

    private func lockScreen() { if !screenControl.lockScreen() { onLockFailure() } }

    // 같은 입력도 잴 때마다 시각이 조금씩 다르므로 1초 넘게 뒤일 때만 새 입력으로 봄
    private func noteInput() {
        // 꺼진 모니터는 밝기 명령을 놓치므로 깨어난 뒤에 되돌림
        if plan.darkening != nil, screenControl.areDisplaysAsleep { return }
        let lastKeyPressDate = now().addingTimeInterval(-screenControl.timeSinceLastKeyPress)
        if lastKeyPressDate.timeIntervalSince(lastUseDate) > 1 { noteUse(.key, at: lastKeyPressDate) }
        noteEveryInputIfNeeded()
    }

    // 잠긴 동안에는 마우스 이벤트가 오지 않을 수 있고, Nonstop이 꺼지면 macOS가 곧 잠글 수 있음. 이때는 에이전트가 만든 입력과 가르지 못해도 모든 입력을 봄
    private func noteEveryInputIfNeeded() {
        guard plan.darkening != nil, darkeningKeptWhileOff != nil || screenControl.isScreenLocked else {
            startOfWatchingEveryInput = nil
            return
        }
        let start = startOfWatchingEveryInput ?? now()
        startOfWatchingEveryInput = start
        if now().addingTimeInterval(-screenControl.timeSinceLastInput).timeIntervalSince(start) > 1 { noteUse(.inputWhileLockedOrOff) }
    }

    private func noteUse(_ use: Use) { noteUse(use, at: now()) }

    private func noteUse(_ use: Use, at date: Date) {
        lastUse = use
        lastUseDate = date
        hasLockedSinceLastUse = false
        darkeningKeptWhileOff = nil
        startOfWatchingEveryInput = nil
    }

    private func watchMouseIfNeeded() {
        let needsWatching = state.isNonstopOn && state.mode == .darkenWhenUnused || darkeningKeptWhileOff != nil
        guard needsWatching != isWatchingMouse else { return }
        isWatchingMouse = needsWatching
        guard needsWatching else { return screenControl.stopWatchingMouse() }
        screenControl.startWatchingMouse { [weak self] in
            guard let self else { return }
            noteUse(.mouse)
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
