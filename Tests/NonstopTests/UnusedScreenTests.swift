import Foundation
import NonstopCore
import Testing
@testable import Nonstop

struct ScreenPlanTests {
    private func plan(_ minutesUnused: Double, change: (inout ScreenSituation) -> Void = { _ in }) -> ScreenPlan {
        var situation = ScreenSituation()
        situation.isNonstopOn = true
        situation.timeSinceLastUse = minutesUnused * 60
        change(&situation)
        return ScreenPlan(for: situation)
    }

    @Test func screenTurnsBlackAfterTheChosenTimeAndNeverLocksByDefault() {
        #expect(plan(9.9).darkening == nil)
        #expect(plan(10).darkening == .black)
        #expect(plan(600).darkening == .black)
        #expect(!plan(600).locksScreen)
        #expect(plan(1) { $0.unusedScreen.minutesUntilDark = 5; $0.timeSinceLastUse = 300; $0.unusedScreen.darkening = .monitorOff }.darkening == .monitorOff)
    }

    @Test func macOSNeitherTurnsTheScreenOffNorLocksItWhileNonstopDarkensIt() {
        #expect(plan(0).keepsDisplaysOn)
        #expect(plan(600).keepsDisplaysOn)
        #expect(plan(600) { $0.unusedScreen.darkening = .monitorOff }.keepsDisplaysOn)
        #expect(plan(600) { $0.isLidClosed = true }.keepsDisplaysOn)
    }

    @Test(arguments: [(isLidClosed: false, hasExternalDisplay: false, isDarkened: true), (false, true, true), (true, true, true), (true, false, false)])
    func everyWayOfUsingTheMacFollowsTheSameRule(isLidClosed: Bool, hasExternalDisplay: Bool, isDarkened: Bool) {
        let plan = plan(10) { $0.isLidClosed = isLidClosed; $0.hasExternalDisplay = hasExternalDisplay }
        #expect((plan.darkening != nil) == isDarkened)
    }

    @Test func screenLocksOnlyWhenChosenEvenWithTheLidClosed() {
        let lockAfter15Minutes: (inout ScreenSituation) -> Void = { $0.unusedScreen.minutesFromDarkUntilLock = 15 }
        #expect(!plan(24.9, change: lockAfter15Minutes).locksScreen)
        #expect(plan(25, change: lockAfter15Minutes).locksScreen)
        #expect(plan(25) { lockAfter15Minutes(&$0); $0.isLidClosed = true }.locksScreen)
    }

    @Test func otherModesDoNotDarken() {
        #expect(plan(600) { $0.mode = .keepDisplayOn } == ScreenPlan(keepsDisplaysOn: true))
        #expect(plan(600) { $0.mode = .followMacOSSetting } == ScreenPlan(keepsDisplaysOn: false))
        #expect(plan(600) { $0.isNonstopOn = false } == ScreenPlan(keepsDisplaysOn: false))
    }

    @Test func agentRequestKeepsTheScreenBrightInEveryMode() {
        for mode in ScreenMode.allCases {
            #expect(plan(600) { $0.mode = mode; $0.isRequestedByAgent = true; $0.unusedScreen.minutesFromDarkUntilLock = 15 } == ScreenPlan(keepsDisplaysOn: true))
        }
    }

    @Test func nextCheckComesAtTheNextChange() {
        #expect(plan(4).timeUntilNextCheck == 360)
        #expect(plan(10).timeUntilNextCheck == ScreenPlan.checkIntervalWhileDark)
        #expect(plan(12) { $0.isLidClosed = true; $0.unusedScreen.minutesFromDarkUntilLock = 15 }.timeUntilNextCheck == 780)
        #expect(plan(600) { $0.isLidClosed = true }.timeUntilNextCheck == nil)
    }
}

private extension ScreenPlan {
    init(keepsDisplaysOn: Bool) {
        self.init(for: ScreenSituation())
        self.keepsDisplaysOn = keepsDisplaysOn
    }
}

@MainActor
private final class FakeScreenControl: ScreenControl {
    var hasExternalDisplay = true
    var timeSinceLastKeyPress: TimeInterval = 100_000
    var areDisplaysKeptOnByAnotherApp = false
    var areDisplaysKeptOn = false
    var useMouse: (@MainActor () -> Void)?
    var actions: [String] = []

    func startWatchingMouse(onUse: @escaping @MainActor () -> Void) { useMouse = onUse }
    func stopWatchingMouse() { useMouse = nil }
    func setDisplaysKeptOn(_ areKeptOn: Bool) { areDisplaysKeptOn = areKeptOn }
    func wakeDisplays() { actions.append("wake") }
    func darkenDisplays(_ darkening: UnusedScreenSettings.Darkening) { actions.append(darkening.rawValue) }
    func restoreDisplays() { actions.append("restore") }
    func waitUntilDisplaysAreRestored() async {}
    func restoreLeftoverBrightness() { actions.append("leftover") }
    func lockScreen() { actions.append("lock") }
}

@MainActor
private final class TestClock { var now = Date(timeIntervalSinceReferenceDate: 0) }

@MainActor
struct UnusedScreenControllerTests {
    private let screenControl = FakeScreenControl()
    private let clock = TestClock()
    private let controller: UnusedScreenController

    init() {
        controller = UnusedScreenController(screenControl: screenControl) { [clock] in clock.now }
        change { _ in }
    }

    private func change(_ edit: (inout UnusedScreenController.FollowedState) -> Void) {
        var state = UnusedScreenController.FollowedState(isNonstopOn: true)
        edit(&state)
        controller.change(to: state)
    }

    private func pass(minutes: Double) {
        clock.now += minutes * 60
        controller.carryOutPlan()
    }

    @Test func mouseOrKeyBringsTheScreenBack() {
        pass(minutes: 10)
        pass(minutes: 10)
        #expect(screenControl.actions == ["black"])
        screenControl.useMouse?()
        #expect(screenControl.actions == ["black", "restore"])
        pass(minutes: 10)
        screenControl.timeSinceLastKeyPress = 0
        pass(minutes: 0)
        #expect(screenControl.actions == ["black", "restore", "black", "restore"])
    }

    @Test func anotherAppKeepingTheDisplayOnCountsAsUse() {
        screenControl.areDisplaysKeptOnByAnotherApp = true
        pass(minutes: 10)
        pass(minutes: 60)
        #expect(screenControl.actions.isEmpty)
        screenControl.areDisplaysKeptOnByAnotherApp = false
        pass(minutes: 9)
        #expect(screenControl.actions.isEmpty)
        pass(minutes: 1)
        #expect(screenControl.actions == ["black"])
    }

    @Test func turningOffOrMovingTheLidBringsTheScreenBack() {
        pass(minutes: 10)
        change { $0.isLidClosed = true }
        #expect(screenControl.actions == ["black", "restore"])
        pass(minutes: 10)
        change { $0.isNonstopOn = false; $0.isLidClosed = true }
        #expect(screenControl.actions == ["black", "restore", "black", "restore"])
        #expect(!screenControl.areDisplaysKeptOn)
        #expect(screenControl.useMouse == nil)
    }

    @Test func screenLocksOnceUntilTheMacIsUsedAgain() {
        change { $0.unusedScreen.minutesFromDarkUntilLock = 15 }
        pass(minutes: 10)
        pass(minutes: 15)
        pass(minutes: 60)
        #expect(screenControl.actions == ["black", "lock"])
        screenControl.useMouse?()
        pass(minutes: 25)
        #expect(screenControl.actions == ["black", "lock", "restore", "black", "lock"])
    }

    @Test func openingTheLidLocksOnlyWhenChosen() {
        change { $0.isLidClosed = true }
        change { $0.isLidClosed = false }
        #expect(screenControl.actions.isEmpty)
        change { $0.isLidClosed = true; $0.locksWhenLidOpens = true }
        #expect(screenControl.actions.isEmpty)
        change { $0.locksWhenLidOpens = true }
        #expect(screenControl.actions == ["lock"])
        change { $0.isNonstopOn = false; $0.isLidClosed = true; $0.locksWhenLidOpens = true }
        change { $0.isNonstopOn = false; $0.locksWhenLidOpens = true }
        #expect(screenControl.actions == ["lock"])
    }

    @Test func agentRequestBrightensTheScreenAndThenItDarkensAgain() {
        pass(minutes: 10)
        change { $0.isRequestedByAgent = true }
        pass(minutes: 60)
        #expect(screenControl.actions == ["black", "wake", "restore"])
        change { $0.isRequestedByAgent = false }
        #expect(screenControl.actions == ["black", "wake", "restore", "black"])
    }

    @Test func displayChangesDarkenNewDisplaysOrRestoreReconnectedOnes() {
        controller.displaysDidChange()
        #expect(screenControl.actions == ["leftover"])
        pass(minutes: 10)
        controller.displaysDidChange()
        #expect(screenControl.actions == ["leftover", "black", "black"])
    }

    @Test func quittingBringsTheScreenBack() async {
        await controller.restoreBeforeQuitting()
        #expect(screenControl.actions.isEmpty)
        pass(minutes: 10)
        await controller.restoreBeforeQuitting()
        #expect(screenControl.actions == ["black", "restore"])
    }
}

struct MonitorBrightnessTests {
    // SOTSU ELITE16이 밝기 65를 물었을 때와 65로 바꿀 때의 실제 규격 메시지
    @Test func messagesFollowTheDDCStandard() {
        #expect(DDCMessage.read(0x10) == [0x82, 0x01, 0x10, 0xAC])
        #expect(DDCMessage.write(65, to: 0x10) == [0x84, 0x03, 0x10, 0x00, 0x41, 0xE9])
        var reply: [UInt8] = [0x6E, 0x88, 0x02, 0x00, 0x10, 0x00, 0x00, 0x64, 0x00, 0x41]
        reply.append(reply.reduce(0x50, ^))
        #expect(DDCMessage.value(of: 0x10, inReply: reply) == 65)
        #expect(DDCMessage.value(of: 0xD6, inReply: reply) == nil)
        reply[9] = 0x40
        #expect(DDCMessage.value(of: 0x10, inReply: reply) == nil)
        #expect(DDCMessage.value(of: 0x10, inReply: [UInt8](repeating: 0, count: 11)) == nil)
    }

    @Test func brightnessSurvivesACrashUntilItIsRestored() {
        let file = BrightnessFile(url: .temporaryDirectory.appending(path: "nonstop-\(UUID().uuidString)/brightness.json"))
        #expect(file.load().isEmpty)
        let saved = BrightnessBeforeDarkening(builtInDisplay: 0.6, externalMonitors: ["sotsu": 65])
        file.save(saved)
        #expect(file.load() == saved)
        file.save(BrightnessBeforeDarkening())
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
    }

    @Test func privateFunctionsExistOnThisSystem() {
        #expect(PrivateFrameworkFunction.canChangeBrightness != nil)
        #expect(PrivateFrameworkFunction.getBrightness != nil)
        #expect(PrivateFrameworkFunction.setBrightness != nil)
        #expect(PrivateFrameworkFunction.lockScreenImmediately != nil)
        #expect(PrivateFrameworkFunction.makeMonitorConnection != nil)
        #expect(PrivateFrameworkFunction.copyMonitorIdentification != nil)
        #expect(PrivateFrameworkFunction.readFromMonitor != nil)
        #expect(PrivateFrameworkFunction.writeToMonitor != nil)
    }
}
