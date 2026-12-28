import CoreLocation

enum LocationPermission {
    case notRequested, allowed, denied

    init(_ status: CLAuthorizationStatus) {
        switch status {
        case .notDetermined: self = .notRequested
        case .authorizedAlways, .authorizedWhenInUse: self = .allowed
        case .denied, .restricted: self = .denied
        @unknown default: self = .denied
        }
    }
}
