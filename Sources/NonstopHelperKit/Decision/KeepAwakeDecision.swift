import NonstopCore
import Foundation

struct KeepAwakeDecision {
    var status: NonstopStatus
    var scheduledWakeResults: [HistoryEntry] = []
    var upcomingWakes: [UpcomingWake] = []
    var nextDecisionDate: Date?

    var hasJustWokenOnSchedule: Bool {
        scheduledWakeResults.contains { if case .wokeOnSchedule(_, succeeded: true) = $0.event { true } else { false } }
    }
}
