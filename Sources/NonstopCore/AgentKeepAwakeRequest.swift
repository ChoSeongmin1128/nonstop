import Foundation

public struct AgentKeepAwakeRequest: Codable, Hashable, Sendable {
    public var agentName: String
    public var note: String?
    public var endsAt: Date
    // 명령을 실행한 프로세스의 부모부터 맨 위까지. 이들과 그 아래 프로세스는 느리게 하지 않음
    public var callingProcesses: [ProcessIdentity]

    public init(agentName: String, note: String? = nil, endsAt: Date, callingProcesses: [ProcessIdentity] = []) {
        self.agentName = agentName
        self.note = note
        self.endsAt = endsAt
        self.callingProcesses = callingProcesses
    }
}
