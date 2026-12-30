import NonstopCore
import Foundation

struct KeepAwakeDecision {
    enum CoolingCheckResult { case cooledDown, stillOverheated }

    var status: NonstopStatus
    var scheduledWakeResults: [HistoryEntry] = []
    var upcomingWakes: [UpcomingWake] = []
    var coolingCheckDate: Date?
    var coolingCheckResult: CoolingCheckResult?
    var nextDecisionDate: Date?

    var wakeDates: Set<Date> { Set(upcomingWakes.map(\.date) + [coolingCheckDate].compactMap(\.self)) }

    var hasJustWokenOnSchedule: Bool {
        scheduledWakeResults.contains { if case .wokeOnSchedule(_, succeeded: true) = $0.event { true } else { false } }
    }
}
