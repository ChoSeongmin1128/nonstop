import Foundation
import Observation

@MainActor
@Observable
final class WiFiNetworkNameEntry {
    private(set) var isEditing = false
    var typedText = ""
    private let wifiNetworkAccess: any WiFiNetworkAccess

    init(wifiNetworkAccess: any WiFiNetworkAccess) { self.wifiNetworkAccess = wifiNetworkAccess }

    // 네트워크 이름 앞뒤에 빈칸이 있을 수 있어, 연결된 네트워크 이름과 같으면 다듬지 않음
    var networkName: String {
        typedText == wifiNetworkAccess.connectedNetworkName ? typedText : typedText.trimmingCharacters(in: .whitespaces)
    }

    func startEditing() {
        typedText = wifiNetworkAccess.connectedNetworkName ?? ""
        isEditing = true
        if wifiNetworkAccess.locationPermission == .notRequested { wifiNetworkAccess.requestLocationPermission() }
    }

    func finishEditing() { isEditing = false }

    func fillInConnectedNetworkIfEmpty() {
        guard isEditing, typedText.isEmpty else { return }
        typedText = wifiNetworkAccess.connectedNetworkName ?? ""
    }
}
