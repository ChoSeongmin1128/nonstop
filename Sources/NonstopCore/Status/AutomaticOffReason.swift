import Foundation

public enum AutomaticOffReason: String, Codable, Sendable {
    case lowBattery, overheated, lowPowerModeTurnedOn

    public var title: String {
        switch self {
        case .lowBattery: String(localized: "배터리 부족")
        case .overheated: String(localized: "과열")
        case .lowPowerModeTurnedOn: String(localized: "저전력 모드")
        }
    }
}
