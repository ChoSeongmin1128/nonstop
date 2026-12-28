public enum AutomaticOffReason: String, Codable, Sendable {
    case lowBattery, overheated, lowPowerModeTurnedOn

    public var title: String {
        switch self {
        case .lowBattery: "배터리 부족"
        case .overheated: "과열"
        case .lowPowerModeTurnedOn: "저전력 모드"
        }
    }
}
