import Foundation

public enum OffStateIconStyle: String, Codable, CaseIterable, Sendable {
    case slashed, dimmed

    public var title: String {
        switch self {
        case .slashed: String(localized: "사선")
        case .dimmed: String(localized: "흐림")
        }
    }
}
