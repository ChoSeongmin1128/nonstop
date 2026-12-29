import Foundation

public enum ScreenMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case darkenWhenUnused, keepDisplayOn, followMacOSSetting

    public var id: Self { self }

    public var name: String {
        switch self {
        case .darkenWhenUnused: String(localized: "입력 없으면 어둡게")
        case .keepDisplayOn: String(localized: "화면 항상 켬")
        case .followMacOSSetting: String(localized: "화면 꺼짐 허용")
        }
    }
}
