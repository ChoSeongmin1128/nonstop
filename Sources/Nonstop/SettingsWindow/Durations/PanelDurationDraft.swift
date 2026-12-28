import NonstopCore

enum PanelDurationDraft: Equatable {
    case length(HoursAndMinutesDraft)
    case endTime(ClockTime)

    var duration: KeepAwakeDuration? {
        switch self {
        case .length(let draft): draft.duration
        case .endTime(let time): .untilClockTime(time)
        }
    }
}
