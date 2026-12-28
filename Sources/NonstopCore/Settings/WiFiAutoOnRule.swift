import Foundation

public struct WiFiAutoOnRule: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var networkName: String
    public var isEnabled: Bool

    public init(id: String = UUID().uuidString, networkName: String, isEnabled: Bool = true) {
        self.id = id
        self.networkName = networkName
        self.isEnabled = isEnabled
    }
}
