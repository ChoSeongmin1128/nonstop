import NonstopCore

struct ScheduledWakeDraft: Equatable {
    let editedWakeID: String?
    var time: ClockTime
    var weekdays: Set<Weekday>

    init(newWakeAt time: ClockTime) {
        editedWakeID = nil
        self.time = time
        weekdays = []
    }

    init(editing wake: ScheduledWake) {
        editedWakeID = wake.id
        time = wake.time
        weekdays = wake.weekdays
    }

    var canSave: Bool { !weekdays.isEmpty }

    func save(to settings: inout NonstopSettings) {
        guard canSave else { return }
        if let editedWakeID {
            settings.scheduledWakes.changeElement(id: editedWakeID) {
                $0.time = time
                $0.weekdays = weekdays
            }
        } else {
            settings.scheduledWakes.append(ScheduledWake(time: time, weekdays: weekdays))
        }
        settings.scheduledWakes.sort { $0.time < $1.time }
    }
}
