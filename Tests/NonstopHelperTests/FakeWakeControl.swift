import Foundation
@testable import NonstopHelperKit

@MainActor
final class FakeWakeControl: SystemWakeControl {
    var datesReservedByNonstop: Set<Date> = []
    var userActivityReportCount = 0

    func reserveWake(at date: Date) { datesReservedByNonstop.insert(date) }
    func cancelWake(at date: Date) { datesReservedByNonstop.remove(date) }
    func reportUserActivity() { userActivityReportCount += 1 }
}
