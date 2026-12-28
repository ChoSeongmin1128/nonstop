@MainActor
protocol WiFiNetworkAccess: AnyObject {
    var locationPermission: LocationPermission { get }
    var connectedNetworkName: String? { get }
    func requestLocationPermission()
    func openLocationPermissionSettings()
}
