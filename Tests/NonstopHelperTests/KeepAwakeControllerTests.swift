import NonstopCore
import Foundation
import Testing
@testable import NonstopHelperKit

@MainActor
struct KeepAwakeControllerTests {
    private let helper = HelperFixture()

    @Test func marksTheDiskBeforeTurningOnAndUnmarksAfterRestoring() throws {
        let markFile = helper.markFile
        var markExistedAtWrite: [Bool] = []
        helper.sleepControl.onWrite = { _ in markExistedAtWrite.append(markFile.exists) }
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        #expect(helper.sleepControl.isSleepDisabled == true)
        try helper.controller.carryOut(.turnOff)
        #expect(helper.sleepControl.writtenValues == [true, false])
        #expect(markExistedAtWrite == [true, true])
        #expect(!markFile.exists)
    }

    @Test func leavesTheValueOfAnotherAppAlone() throws {
        helper.sleepControl.isSleepDisabled = true
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        #expect(helper.controller.status.isOn)
        try helper.controller.carryOut(.turnOff)
        #expect(helper.sleepControl.writtenValues.isEmpty)
        #expect(helper.sleepControl.isSleepDisabled == true)
    }

    @Test func turnsOnAgainAfterAnotherAppTurnsItOff() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.sleepControl.isSleepDisabled = false
        helper.controller.updateKeepingAwake()
        #expect(helper.sleepControl.isSleepDisabled == true)
        #expect(helper.events.count == 1)
    }

    @Test func remainingMarkIsRestoredAtStartEvenIfTheValueReadsAsOff() throws {
        try helper.markFile.create()
        helper.controller.updateKeepingAwake()
        #expect(helper.sleepControl.writtenValues == [false])
        #expect(!helper.markFile.exists)
    }

    @Test func failingToTurnOnIsReportedAndRetried() throws {
        helper.sleepControl.ignoresChanges = true
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        #expect(!helper.controller.status.isOn)
        #expect(helper.receivedStatuses.last?.sleepSettingFailure == .couldNotTurnOn)
        #expect(helper.events.isEmpty)
        #expect(!helper.markFile.exists)
        helper.sleepControl.ignoresChanges = false
        helper.controller.updateKeepingAwake()
        #expect(helper.receivedStatuses.last?.isOn == true)
        #expect(helper.receivedStatuses.last?.sleepSettingFailure == nil)
    }

    @Test func unreadableSleepSettingDoesNotTurnOn() throws {
        helper.sleepControl.isSleepDisabled = nil
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        #expect(!helper.controller.status.isOn)
        #expect(helper.sleepControl.writtenValues.isEmpty)
    }

    @Test func failingToRestoreKeepsTheMarkAndRetries() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.sleepControl.ignoresChanges = true
        try helper.controller.carryOut(.turnOff)
        #expect(helper.controller.status.sleepSettingFailure == .couldNotRestore)
        #expect(helper.markFile.exists)
        helper.sleepControl.ignoresChanges = false
        helper.controller.updateKeepingAwake()
        #expect(helper.controller.status.sleepSettingFailure == nil)
        #expect(helper.sleepControl.isSleepDisabled == false)
        #expect(!helper.markFile.exists)
    }

    @Test func losingTheLastAppTurnsOff() throws {
        let otherSessionID = UUID()
        helper.attachApp()
        helper.controller.attachApp(sessionID: otherSessionID, settings: NonstopSettings()) { _ in }
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.controller.clientDidDisconnect(sessionID: otherSessionID)
        helper.controller.clientDidDisconnect(sessionID: otherSessionID)
        #expect(helper.sleepControl.isSleepDisabled == true)
        helper.controller.clientDidDisconnect(sessionID: helper.appSessionID)
        #expect(helper.sleepControl.isSleepDisabled == false)
    }

    @Test func exitingRestoresAndCancelsWakes() throws {
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        helper.attachApp(settings: settings)
        try helper.controller.carryOut(.turnOn(.indefinite))
        #expect(!helper.wakeControl.datesReservedByNonstop.isEmpty)
        helper.controller.turnOffAndExit()
        #expect(helper.sleepControl.isSleepDisabled == false)
        #expect(helper.wakeControl.datesReservedByNonstop.isEmpty)
    }

    @Test(arguments: [
        (isLidClosed: true, isPowerAdapterConnected: false, hasExternalDisplay: false, sleepRequestCount: 1),
        (isLidClosed: true, isPowerAdapterConnected: false, hasExternalDisplay: true, sleepRequestCount: 1),
        (isLidClosed: true, isPowerAdapterConnected: false, hasExternalDisplay: nil, sleepRequestCount: 1),
        (isLidClosed: true, isPowerAdapterConnected: true, hasExternalDisplay: false, sleepRequestCount: 1),
        (isLidClosed: true, isPowerAdapterConnected: true, hasExternalDisplay: true, sleepRequestCount: 0),
        (isLidClosed: true, isPowerAdapterConnected: true, hasExternalDisplay: nil, sleepRequestCount: 0),
        (isLidClosed: false, isPowerAdapterConnected: false, hasExternalDisplay: false, sleepRequestCount: 0),
    ] as [(Bool, Bool, Bool?, Int)])
    func turningOffRequestsSleepOnlyWhenTheClosedMacIsNotInUse(isLidClosed: Bool, isPowerAdapterConnected: Bool, hasExternalDisplay: Bool?, sleepRequestCount: Int) async throws {
        var settings = NonstopSettings()
        settings.turnsOnWhenPowerAdapterConnects = false
        helper.attachApp(settings: settings)
        // 모니터 없이 덮고 켠 채 옮긴 뒤, 덮은 채 모니터와 어댑터를 연결하거나 빼는 순서
        helper.powerConditionReader.conditions.isLidClosed = true
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.changeConditions { $0.isPowerAdapterConnected = isPowerAdapterConnected }
        hasExternalDisplay.map(helper.controller.reportExternalDisplay)
        try helper.controller.carryOut(.turnOff)
        #expect(helper.sleepControl.sleepRequestCount == 0)
        helper.powerConditionReader.conditions.isLidClosed = isLidClosed
        if sleepRequestCount > 0 { try await waitUntil { helper.sleepControl.sleepRequestCount > 0 } }
        try await Task.sleep(for: .milliseconds(200))
        #expect(helper.sleepControl.sleepRequestCount == sleepRequestCount)
    }

    @Test func unpluggingTheDisplayWhileOverheatedTurnsOff() throws {
        helper.attachApp()
        helper.controller.reportExternalDisplay(isConnected: true)
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 2 }
        #expect(helper.controller.status.isOn)
        helper.controller.reportExternalDisplay(isConnected: false)
        #expect(helper.controller.status.automaticOffReason == .overheated)
        #expect(helper.sleepControl.isSleepDisabled == false)
    }

    @Test func wakesToCheckWhetherTheClosedMacHasCooledDown() async throws {
        helper.attachApp()
        helper.controller.reportExternalDisplay(isConnected: false)
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 2 }
        #expect(helper.wakeControl.datesReservedByNonstop == [december2026(28, 18, 10)])
        try await waitUntil { helper.sleepControl.sleepRequestCount == 1 }
        helper.now = december2026(28, 18, 10)
        helper.controller.systemDidWake()
        #expect(helper.wakeControl.datesReservedByNonstop == [december2026(28, 18, 20)])
        try await waitUntil { helper.sleepControl.sleepRequestCount == 2 }
        #expect(helper.sleepControl.sleepRequestCount == 2)
        helper.now = december2026(28, 18, 20)
        helper.changeConditions { $0.thermalPressureLevel = 0 }
        #expect(helper.controller.status.isOn)
        #expect(helper.sleepControl.isSleepDisabled == true)
        #expect(helper.wakeControl.userActivityReportCount == 1)
        #expect(helper.wakeControl.datesReservedByNonstop.isEmpty)
    }

    @Test func quittingWhileOverheatedCancelsTheCheck() throws {
        helper.attachApp()
        helper.controller.reportExternalDisplay(isConnected: false)
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.changeConditions { $0.isLidClosed = true; $0.thermalPressureLevel = 2 }
        helper.controller.clientDidDisconnect(sessionID: helper.appSessionID)
        #expect(helper.wakeControl.datesReservedByNonstop.isEmpty)
    }

    @Test func restoresEvenIfTheMarkDisappearsWhileOn() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        try helper.markFile.remove()
        helper.controller.updateKeepingAwake()
        #expect(helper.markFile.exists)
        try helper.markFile.remove()
        try helper.controller.carryOut(.turnOff)
        #expect(helper.sleepControl.isSleepDisabled == false)
        #expect(helper.controller.status.sleepSettingFailure == nil)
    }

    @Test func markStaysUntilTheSettingIsReallyWritten() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.sleepControl.failsToWrite = true
        try helper.controller.carryOut(.turnOff)
        #expect(helper.sleepControl.isSleepDisabled == false)
        #expect(helper.markFile.exists)
        helper.sleepControl.failsToWrite = false
        helper.controller.updateKeepingAwake()
        #expect(!helper.markFile.exists)
    }

    @Test func failingToRestoreBeforeExitingIsTriedAgain() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.sleepControl.ignoresChanges = true
        helper.sleepControl.onWrite = { [sleepControl = helper.sleepControl] _ in if sleepControl.writtenValues.count == 3 { sleepControl.ignoresChanges = false } }
        helper.controller.turnOffAndExit()
        #expect(helper.sleepControl.isSleepDisabled == false)
        #expect(helper.exitCount == 1)
    }

    @Test func failedWakeReservationIsTriedAgain() {
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        helper.wakeControl.canReserve = false
        helper.attachApp(settings: settings)
        #expect(helper.wakeControl.datesReservedByNonstop.isEmpty)
        helper.wakeControl.canReserve = true
        helper.controller.updateKeepingAwake()
        #expect(helper.wakeControl.datesReservedByNonstop == [december2026(29, 6, 30), december2026(30, 6, 30)])
    }

    @Test func turningOnAgainCancelsTheSleepRequest() async throws {
        helper.powerConditionReader.conditions.isLidClosed = true
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        try helper.controller.carryOut(.turnOff)
        try helper.controller.carryOut(.turnOn(.indefinite))
        try await Task.sleep(for: .milliseconds(200))
        #expect(helper.sleepControl.sleepRequestCount == 0)
    }

    @Test func reservesOnlyTheNearestWakesAndReplacesThemWhenSettingsChange() throws {
        helper.wakeControl.datesReservedByNonstop = [december2026(27, 9, 0)]
        helper.controller.updateKeepingAwake()
        #expect(helper.wakeControl.datesReservedByNonstop.isEmpty)
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        helper.attachApp(settings: settings)
        #expect(helper.wakeControl.datesReservedByNonstop == [december2026(29, 6, 30), december2026(30, 6, 30)])
        settings.scheduledWakes[0].time = ClockTime(hour: 7, minute: 0)
        try helper.controller.carryOut(.changeSettings(settings))
        #expect(helper.wakeControl.datesReservedByNonstop == [december2026(29, 7, 0), december2026(30, 7, 0)])
    }

    @Test func scheduledWakeTurnsOnAndReportsUserActivityUnlessAlreadyOn() throws {
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Weekday.workdays)]
        helper.attachApp(settings: settings)
        helper.now = december2026(29, 6, 30)
        helper.controller.updateKeepingAwake()
        #expect(helper.sleepControl.isSleepDisabled == true)
        #expect(helper.wakeControl.userActivityReportCount == 1)
        helper.now = december2026(29, 9, 0)
        helper.controller.updateKeepingAwake()
        #expect(!helper.controller.status.isOn)
        helper.now = december2026(30, 6, 30)
        helper.controller.updateKeepingAwake()
        #expect(helper.wakeControl.userActivityReportCount == 2)
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.now = december2026(31, 6, 30)
        helper.controller.updateKeepingAwake()
        #expect(helper.wakeControl.userActivityReportCount == 2)
    }

    @Test func recordsWhyItTurnedOnAndOff() throws {
        helper.attachApp()
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.changeConditions { $0.batteryPercent = 20 }
        helper.changeConditions { $0.isPowerAdapterConnected = true }
        try helper.controller.carryOut(.turnOff)
        #expect(helper.events == [
            .turnedOn(KeepAwakeReason(.turnedOnByUser)), .turnedOff(.lowBattery), .turnedOn(KeepAwakeReason(.turnedOnByUser)), .turnedOff(nil),
        ])
    }

    @Test func recordsSleepOnlyWhileOn() throws {
        helper.attachApp()
        helper.controller.systemWillSleep()
        helper.controller.systemDidWake()
        #expect(helper.events.isEmpty)
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.controller.systemWillSleep()
        helper.now += 600
        helper.controller.systemDidWake()
        #expect(helper.controller.history.last?.event == .sleptDespiteBeingOn)
        #expect(helper.controller.history.last?.date == december2026(28, 18, 0))
        helper.controller.systemDidWake()
        #expect(helper.events.count == 2)
    }

    @Test func appReceivesEveryStatusChangeOnce() throws {
        helper.attachApp()
        #expect(helper.receivedStatuses.map(\.isOn) == [false])
        try helper.controller.carryOut(.turnOn(.indefinite))
        helper.controller.updateKeepingAwake()
        helper.changeConditions { $0.isLidClosed = true }
        #expect(helper.receivedStatuses.map(\.isOn) == [false, true, true])
        #expect(helper.receivedStatuses.last?.isLidClosed == true)
    }
}
