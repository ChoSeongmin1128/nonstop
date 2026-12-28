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

    public var title: String {
        switch trigger {
        case .turnedOnByUser: "수동"
        case .powerAdapterConnected: "전원 어댑터 연결됨"
        case .wifiConnected(let networkName): "Wi-Fi: \(networkName)"
        case .requestedByAgent(let name, let note): [name, note].compactMap(\.self).joined(separator: ", ")
        case .scheduledWake: "깨우기"
        }
    }
}
