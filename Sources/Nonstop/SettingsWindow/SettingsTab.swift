enum SettingsTab: CaseIterable {
    case general, durations, screenModes, automation, scheduledWakes, history

    var title: String {
        switch self {
        case .general: "일반"
        case .durations: "시간"
        case .screenModes: "화면"
        case .automation: "자동화"
        case .scheduledWakes: "깨우기"
        case .history: "기록"
        }
    }

    var symbolName: String {
        switch self {
        case .general: "gearshape"
        case .durations: "clock"
        case .screenModes: "display"
        case .automation: "switch.2"
        case .scheduledWakes: "alarm"
        case .history: "list.bullet.rectangle"
        }
    }
}
