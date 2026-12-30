import Foundation

public enum TurningBackOnAfterCooling: String, Codable, CaseIterable, Sendable {
    case always, onlyOnPowerAdapter

    public var title: String {
        switch self {
        case .always: String(localized: "항상")
        case .onlyOnPowerAdapter: String(localized: "전원 어댑터 연결 시에만")
        }
    }
}
