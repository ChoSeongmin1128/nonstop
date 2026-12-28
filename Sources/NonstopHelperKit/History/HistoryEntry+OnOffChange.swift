import NonstopCore

extension HistoryEntry.Event {
    static func onOffChange(from oldStatus: NonstopStatus, to newStatus: NonstopStatus) -> HistoryEntry.Event? {
        switch (oldStatus.isOn, newStatus.isOn) {
        case (false, true): newStatus.lastEndingReason.map(HistoryEntry.Event.turnedOn)
        case (true, false): .turnedOff(newStatus.automaticOffReason)
        default: nil
        }
    }
}
