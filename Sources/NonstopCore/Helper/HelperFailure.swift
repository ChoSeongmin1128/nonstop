import Foundation

public enum HelperFailure: LocalizedError, Codable, Hashable, Sendable {
    case appNotRunning
    case requestNotPermitted
    case unreadableRequest
    case endTimeNotInFuture
    case nothingTurnedOnByAgent(name: String)
    case stoppedByLimit(AutomaticOffReason)
    case batteryTooLowToKeepOn

    public var errorDescription: String? {
        switch self {
        case .appNotRunning: String(localized: "Nonstop이 실행 중이 아닙니다.")
        case .requestNotPermitted: String(localized: "허용되지 않은 요청입니다.")
        case .unreadableRequest: String(localized: "요청을 읽을 수 없습니다.")
        case .endTimeNotInFuture: String(localized: "종료 시간을 현재 시간 이후로 설정하십시오.")
        case .nothingTurnedOnByAgent(let name): String(localized: "\(name)에서 켠 항목이 없습니다.")
        case .stoppedByLimit(let reason): String(localized: "켤 수 없습니다. \(reason.title)")
        case .batteryTooLowToKeepOn: String(localized: "배터리가 부족하여 켤 수 없습니다.")
        }
    }
}
