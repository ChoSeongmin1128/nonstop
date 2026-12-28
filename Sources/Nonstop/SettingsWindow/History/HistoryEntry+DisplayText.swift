import NonstopCore
import Foundation

extension HistoryEntry {
    var title: String {
        switch event {
        case .turnedOn: "켜짐"
        case .turnedOff: "꺼짐"
        case .wokeOnSchedule(_, succeeded: true): "깨우기"
        case .wokeOnSchedule(_, succeeded: false): "깨우기 실패"
        case .sleptDespiteBeingOn: "잠자기"
        }
    }

    func detailText(calendar: Calendar = .current, locale: Locale = .current) -> String? {
        switch event {
        case .turnedOn(let reason): [reason.title, plannedDurationText(of: reason)].compactMap(\.self).joined(separator: ", ")
        case .turnedOff(let reason): reason?.title
        case .wokeOnSchedule(let time, _): "\(time.displayText(calendar: calendar, locale: locale)) 예약"
        case .sleptDespiteBeingOn: "Nonstop 켜짐"
        }
    }

    private func plannedDurationText(of reason: KeepAwakeReason) -> String? {
        guard let endsAt = reason.endsAt else { return nil }
        let minutes = Int((endsAt.timeIntervalSince(date) / 60).rounded())
        return minutes > 0 ? KeepAwakeDuration.minutes(minutes).title() : nil
    }
}
