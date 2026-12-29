import NonstopCore
import Foundation
@testable import Nonstop

@MainActor
final class FakeHelperConnection: HelperConnection {
    var approval = HelperApproval.granted
    var isAppAttached = false
    var onStatusChange: (NonstopStatus) -> Void = { _ in }
    var onDisconnect: () -> Void = {}
    var canAttachApp = true
    var repliesToCommands = true
    var attachedSettings: [NonstopSettings] = []
    var reportedNetworkNames: [String?] = []
    var reportedExternalDisplays: [Bool] = []
    var reportedSlowedProcesses: [SlowedProcesses?] = []
    var status = NonstopStatus()
    var history: [HistoryEntry] = []
    var sentCommands: [NonstopCommand] = []
    var approvalRequestCount = 0
    var registeringAgainMakesHelperAvailable = false
    var registeredAgainCount = 0

    func requestApproval() throws { approvalRequestCount += 1 }
    func openApprovalSettings() {}

    func registerApprovedHelperAgain() throws {
        registeredAgainCount += 1
        if registeringAgainMakesHelperAvailable { canAttachApp = true }
    }

    func loadHistory() async throws -> [HistoryEntry] { history }
    func clearHistory() async throws { history = [] }

    func attachApp(settings: NonstopSettings) async throws {
        guard canAttachApp else { throw HelperConnectionError.notConnected }
        attachedSettings.append(settings)
        isAppAttached = true
        onStatusChange(status)
    }

    func disconnect() {
        isAppAttached = false
        status = NonstopStatus()
        onDisconnect()
    }

    func reportConnectedWiFi(networkName: String?) async throws { reportedNetworkNames.append(networkName) }

    func reportExternalDisplay(isConnected: Bool) async throws { reportedExternalDisplays.append(isConnected) }

    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?) async throws { reportedSlowedProcesses.append(slowedProcesses) }

    func send(_ command: NonstopCommand) async throws {
        sentCommands.append(command)
        if !repliesToCommands { try await Task.sleep(for: .seconds(600)) }
        switch command {
        case .turnOn(let duration):
            status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser, endsAt: duration.endDate(startingAt: .now))]
        case .turnOff:
            status.keepAwakeReasons = []
        case .keepOnDespiteLowBattery:
            status.automaticOffReason = nil
            status.isKeptOnDespiteLowBattery = true
        case .changeSettings, .turnOnForAgent, .turnOffForAgent, .turnScreenOnForAgent, .endScreenRequestOfAgent:
            break
        }
        onStatusChange(status)
    }
}

@MainActor
func makeModelWithTemporarySettings(helper: FakeHelperConnection = FakeHelperConnection(), now: @escaping () -> Date = { .now }) -> AppModel {
    AppModel(settingsFileStore: SettingsFileStore(url: makeTemporaryTestFolder().appending(path: "settings.json")), helper: helper, now: now)
}

// 앞서 돌린 시험이 남긴 폴더는 처음 부를 때 지움
private let testFolder: URL = {
    let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopTests")
    try? FileManager.default.removeItem(at: folder)
    return folder
}()

func makeTemporaryTestFolder() -> URL { testFolder.appending(path: UUID().uuidString) }
