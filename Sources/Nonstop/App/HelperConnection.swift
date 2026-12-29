import NonstopCore

enum HelperApproval: Equatable {
    case needed
    case granted
}

@MainActor
protocol HelperConnection: AnyObject {
    var approval: HelperApproval { get }
    var isAppAttached: Bool { get }
    var onStatusChange: (NonstopStatus) -> Void { get set }
    var onDisconnect: () -> Void { get set }
    func requestApproval() throws
    func openApprovalSettings()
    func registerApprovedHelperAgain() throws
    func attachApp(settings: NonstopSettings) async throws
    func send(_ command: NonstopCommand) async throws
    func reportConnectedWiFi(networkName: String?) async throws
    func reportExternalDisplay(isConnected: Bool) async throws
    func reportSlowedProcesses(_ slowedProcesses: SlowedProcesses?) async throws
    func loadHistory() async throws -> [HistoryEntry]
    func clearHistory() async throws
}
