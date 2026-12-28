import NonstopCore

extension NonstopSettings {
    func hasWiFiAutoOnRule(for networkName: String) -> Bool {
        wifiAutoOnRules.contains { $0.networkName == networkName }
    }

    mutating func addWiFiAutoOnRule(for networkName: String) {
        guard !networkName.isEmpty, !hasWiFiAutoOnRule(for: networkName) else { return }
        wifiAutoOnRules.append(WiFiAutoOnRule(networkName: networkName))
    }
}
