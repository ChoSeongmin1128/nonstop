public enum HelperRequest: Codable, Hashable, Sendable {
    case attachApp(NonstopSettings)
    case command(NonstopCommand)
    case readStatus
    case reportConnectedWiFi(networkName: String?)
    case reportExternalDisplay(isConnected: Bool)
    // app은 요청을 보낸 앱 자신. 어느 사용자의 프로세스를 되돌릴지 정하는 데 씀
    case reportSlowedProcesses(SlowedProcesses?, app: ProcessIdentity)
    case readHistory
    case clearHistory
}
