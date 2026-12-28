public enum OffStateIconStyle: String, Codable, CaseIterable, Sendable {
    case slashed, dimmed

    public var title: String {
        switch self {
        case .slashed: "사선"
        case .dimmed: "흐림"
        }
    }
}
