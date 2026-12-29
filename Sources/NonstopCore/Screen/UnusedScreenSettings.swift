import Foundation

public struct UnusedScreenSettings: Codable, Hashable, Sendable {
    // 어느 쪽이든 macOS는 화면이 켜져 있다고 보므로 잠기지 않고, 에이전트가 화면을 계속 쓸 수 있음
    public enum Darkening: String, Codable, CaseIterable, Sendable {
        case black, monitorOff

        public var title: String {
            switch self {
            case .black: String(localized: "검은 화면")
            case .monitorOff: String(localized: "모니터 끄기")
            }
        }
    }

    public static let choicesOfMinutesUntilDark = [5, 10, 20]
    public static let choicesOfMinutesFromDarkUntilLock = [nil, 15, 60]

    public var minutesUntilDark = 10
    public var darkening = Darkening.black
    public var minutesFromDarkUntilLock: Int?

    public init() {}

    public var timeUntilDark: TimeInterval { TimeInterval(minutesUntilDark * 60) }
    public var timeUntilLock: TimeInterval? { minutesFromDarkUntilLock.map { timeUntilDark + TimeInterval($0 * 60) } }
}
