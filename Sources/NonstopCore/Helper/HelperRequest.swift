public enum HelperRequest: Codable, Hashable, Sendable {
    case attachApp(NonstopSettings)
    case command(NonstopCommand)
    case readStatus
    case reportConnectedWiFi(networkName: String?)
    case readHistory
    case clearHistory
}
