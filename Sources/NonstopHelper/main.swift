import NonstopCore
import NonstopHelperKit
import Dispatch
import Foundation
import XPC

// 기록에 Wi-Fi 이름이 남으므로 만드는 파일을 root만 읽게 함
umask(0o077)

let folder = URL(filePath: "/Library/Application Support/Nonstop", directoryHint: .isDirectory)
let helperExecutable = HelperExecutable(url: Bundle.main.executableURL!)
let controller = KeepAwakeController(
    powerConditionReader: SystemPowerConditionReader(),
    sleepControl: PmsetSleepControl(),
    wakeControl: IOKitWakeControl(),
    slowedProcessControl: MacSlowedProcessControl(),
    markFile: TurnedOnByNonstopMarkFile(url: folder.appending(path: "turned-on-by-nonstop")),
    historyFile: HistoryFile(url: folder.appending(path: "history.json")),
    isHelperReplaced: { helperExecutable.isReplaced },
    exitHelper: { exit(0) }
)

signal(SIGTERM, SIG_IGN)
let terminationSignal = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminationSignal.setEventHandler {
    MainActor.assumeIsolated { controller.turnOffAndExit() }
}
terminationSignal.activate()

let powerChangeObserver = PowerChangeObserver(
    onPowerConditionChange: controller.updateKeepingAwake,
    onSystemWillSleep: controller.systemWillSleep,
    onSystemDidWake: controller.systemDidWake
)
powerChangeObserver.startObserving()
controller.updateKeepingAwake()
controller.exitWhenIdle()

let requestReceiver = HelperRequestReceiver(controller: controller)
let listener = try XPCListener(service: NonstopBundleIdentifier.helper, targetQueue: .main, requirement: .isFromSameTeam(), incomingSessionHandler: requestReceiver.accept)

withExtendedLifetime((terminationSignal, powerChangeObserver, listener)) { RunLoop.main.run() }
