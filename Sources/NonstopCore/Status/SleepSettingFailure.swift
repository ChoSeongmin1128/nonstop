import Foundation

public enum SleepSettingFailure: String, Codable, Sendable {
    case couldNotTurnOn, couldNotRestore

    public var message: String {
        switch self {
        case .couldNotTurnOn: String(localized: "Mac을 켜 둘 수 없습니다.")
        case .couldNotRestore: String(localized: "잠자기 설정을 복원할 수 없습니다.")
        }
    }
}
