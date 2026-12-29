import Foundation

@MainActor
public protocol SystemWakeControl {
    var datesReservedByNonstop: Set<Date> { get }
    // 돌려주는 값은 예약했는지임
    func reserveWake(at date: Date) -> Bool
    func cancelWake(at date: Date)
    func reportUserActivity()
}

extension SystemWakeControl {
    func replaceReservedWakes(with dates: Set<Date>) -> Bool {
        let reservedDates = datesReservedByNonstop
        reservedDates.subtracting(dates).forEach(cancelWake)
        return dates.subtracting(reservedDates).map(reserveWake).allSatisfy(\.self)
    }
}
