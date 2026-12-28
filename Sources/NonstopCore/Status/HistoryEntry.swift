import Foundation

public struct HistoryEntry: Codable, Identifiable, Hashable, Sendable {
    public enum Event: Codable, Hashable, Sendable {
        case turnedOn(KeepAwakeReason)
        case turnedOff(AutomaticOffReason?)
        case wokeOnSchedule(ClockTime, succeeded: Bool)
        case sleptDespiteBeingOn
    }

    public var id: UUID
    public var date: Date
    public var event: Event

    public init(id: UUID = UUID(), date: Date, event: Event) {
        self.id = id
        self.date = date
        self.event = event
    }
}
