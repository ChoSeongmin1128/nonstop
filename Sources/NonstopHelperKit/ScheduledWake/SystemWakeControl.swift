import Foundation

@MainActor
public protocol SystemWakeControl {
    var datesReservedByNonstop: Set<Date> { get }
    func reserveWake(at date: Date)
    func cancelWake(at date: Date)
    func reportUserActivity()
}

extension SystemWakeControl {
    func replaceReservedWakes(with dates: Set<Date>) {
        let reservedDates = datesReservedByNonstop
        reservedDates.subtracting(dates).forEach(cancelWake)
        dates.subtracting(reservedDates).forEach(reserveWake)
    }
}
