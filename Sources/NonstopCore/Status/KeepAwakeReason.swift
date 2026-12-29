import Foundation

public struct KeepAwakeReason: Codable, Hashable, Sendable {
    public enum Trigger: Codable, Hashable, Sendable {
        case turnedOnByUser
        case powerAdapterConnected
        case wifiConnected(networkName: String)
        case requestedByAgent(name: String, note: String?)
        case scheduledWake(ClockTime)
    }

    public var trigger: Trigger
    public var endsAt: Date?

    public init(_ trigger: Trigger, endsAt: Date? = nil) {
        self.trigger = trigger
        self.endsAt = endsAt
    }

    public var nameOfWhatTurnedOn: String { if case .requestedByAgent(let name, _) = trigger { name } else { title } }

    public var title: String {
        switch trigger {
        case .turnedOnByUser: String(localized: "수동")
        case .powerAdapterConnected: String(localized: "전원 어댑터 연결됨")
        case .wifiConnected(let networkName): networkName.isEmpty ? "Wi-Fi" : String(localized: "Wi-Fi: \(networkName)")
        case .requestedByAgent(let name, let note): [name, note].compactMap(\.self).listText
        case .scheduledWake: String(localized: "깨우기")
        }
    }
}
