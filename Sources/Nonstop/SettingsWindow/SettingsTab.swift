import Foundation

enum SettingsTab: CaseIterable {
    case general, durations, screenModes, battery, automation, scheduledWakes, history

    var title: String {
        switch self {
        case .general: String(localized: "일반")
        case .durations: String(localized: "시간")
        case .screenModes: String(localized: "화면")
        case .battery: String(localized: "배터리")
        case .automation: String(localized: "자동화")
        case .scheduledWakes: String(localized: "깨우기")
        case .history: String(localized: "기록")
        }
    }

    var symbolName: String {
        switch self {
        case .general: "gearshape"
        case .durations: "clock"
        case .screenModes: "display"
        case .battery: "battery.75percent"
        case .automation: "switch.2"
        case .scheduledWakes: "alarm"
        case .history: "list.bullet.rectangle"
        }
    }
}
