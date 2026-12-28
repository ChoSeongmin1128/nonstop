import Foundation

extension Date {
    public var startOfMinute: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / 60).rounded(.down) * 60) }
}
