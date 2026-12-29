import Foundation
@testable import NonstopHelperKit

@MainActor
final class FakeWakeControl: SystemWakeControl {
    var datesReservedByNonstop: Set<Date> = []
    var userActivityReportCount = 0

    var canReserve = true

    func reserveWake(at date: Date) -> Bool {
        if canReserve { datesReservedByNonstop.insert(date) }
        return canReserve
    }

    func cancelWake(at date: Date) { datesReservedByNonstop.remove(date) }
    func reportUserActivity() { userActivityReportCount += 1 }
}
