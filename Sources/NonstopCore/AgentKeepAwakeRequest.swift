import Foundation

public struct AgentKeepAwakeRequest: Codable, Hashable, Sendable {
    public var agentName: String
    public var note: String?
    public var endsAt: Date

    public init(agentName: String, note: String? = nil, endsAt: Date) {
        self.agentName = agentName
        self.note = note
        self.endsAt = endsAt
    }
}
