import NonstopCore

extension NonstopSettings {
    mutating func addPanelDuration(_ duration: KeepAwakeDuration) {
        guard !panelDurations.contains(duration) else { return }
        panelDurations.append(duration)
        panelDurations.sort { $0.panelOrder < $1.panelOrder }
    }

    mutating func removePanelDuration(_ duration: KeepAwakeDuration) {
        guard duration.isRemovableFromPanel else { return }
        panelDurations.removeAll { $0 == duration }
    }
}

extension KeepAwakeDuration {
    var isRemovableFromPanel: Bool { self != .indefinite }

    // 무기한, 짧은 길이부터, 이른 종료 시각부터
    fileprivate var panelOrder: (Int, Int) {
        switch self {
        case .indefinite: (0, 0)
        case .minutes(let minutes): (1, minutes)
        case .untilClockTime(let time): (2, time.hour * 60 + time.minute)
        case .untilDate(let date): (3, Int(date.timeIntervalSinceReferenceDate))
        }
    }
}
