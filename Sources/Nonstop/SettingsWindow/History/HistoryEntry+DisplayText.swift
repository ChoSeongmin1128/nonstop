import NonstopCore
import Foundation

extension HistoryEntry {
    var title: String {
        switch event {
        case .turnedOn: String(localized: "켜짐")
        case .turnedOff: String(localized: "꺼짐")
        case .wokeOnSchedule(_, succeeded: true): String(localized: "깨우기")
        case .wokeOnSchedule(_, succeeded: false): String(localized: "깨우기 실패")
        case .sleptDespiteBeingOn: String(localized: "잠자기")
        }
    }

    func detailText(calendar: Calendar = .current, locale: Locale = .current) -> String? {
        switch event {
        case .turnedOn(let reason): [reason.title, plannedDurationText(of: reason, locale: locale)].compactMap(\.self).listText
        case .turnedOff(let reason): reason?.title
        case .wokeOnSchedule(let time, _): String(localized: "\(time.displayText(calendar: calendar, locale: locale)) 예약")
        case .sleptDespiteBeingOn: String(localized: "Nonstop 켜짐")
        }
    }

    private func plannedDurationText(of reason: KeepAwakeReason, locale: Locale) -> String? {
        guard let endsAt = reason.endsAt else { return nil }
        let minutes = Int((endsAt.timeIntervalSince(date) / 60).rounded())
        return minutes > 0 ? DurationText.hoursAndMinutes(minutes, locale: locale) : nil
    }
}
