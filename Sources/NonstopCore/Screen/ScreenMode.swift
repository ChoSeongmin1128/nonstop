public enum ScreenMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case darkenWhenUnused, keepDisplayOn, followMacOSSetting

    public var id: Self { self }

    public var name: String {
        switch self {
        case .darkenWhenUnused: "입력 없으면 어둡게"
        case .keepDisplayOn: "화면 항상 켬"
        case .followMacOSSetting: "화면 꺼짐 허용"
        }
    }
}
