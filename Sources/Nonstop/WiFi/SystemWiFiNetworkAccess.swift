import AppKit
import CoreLocation
import CoreWLAN
import Observation

@MainActor
@Observable
final class SystemWiFiNetworkAccess: NSObject, WiFiNetworkAccess, CLLocationManagerDelegate, CWEventDelegate {
    private static let locationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices")!

    private(set) var locationPermission = LocationPermission.notRequested
    private(set) var connectedNetworkName: String?
    @ObservationIgnored private let locationManager = CLLocationManager()
    @ObservationIgnored private let wifiClient = CWWiFiClient.shared()

    override init() {
        super.init()
        locationManager.delegate = self
        locationPermission = LocationPermission(locationManager.authorizationStatus)
        wifiClient.delegate = self
        try? wifiClient.startMonitoringEvent(with: .ssidDidChange)
        readConnectedNetworkName()
    }

    func requestLocationPermission() { locationManager.requestWhenInUseAuthorization() }

    func openLocationPermissionSettings() { NSWorkspace.shared.open(Self.locationSettingsURL) }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            locationPermission = LocationPermission(status)
            readConnectedNetworkName()
        }
    }

    nonisolated func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        Task { @MainActor in readConnectedNetworkName() }
    }

    private func readConnectedNetworkName() {
        connectedNetworkName = locationPermission == .allowed ? wifiClient.interface()?.ssid() : nil
    }
}
