public enum HistoryRetention: String, Codable, CaseIterable, Sendable {
    case days7, days30, days90, forever

    public var numberOfDays: Int? {
        switch self {
        case .days7: 7
        case .days30: 30
        case .days90: 90
        case .forever: nil
        }
    }

    public var title: String { numberOfDays.map { "\($0)일" } ?? "무기한" }
}
