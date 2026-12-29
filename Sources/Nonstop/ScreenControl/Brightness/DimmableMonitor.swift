import CoreGraphics

// 시험에서 가짜 모니터를 쓰려고 나눔
protocol DimmableMonitor {
    var id: String { get }

    func value(of feature: ExternalMonitor.Feature) async -> Int?
    @discardableResult
    func setValue(_ value: Int, of feature: ExternalMonitor.Feature) async -> Bool
    func turnOff()
}

struct ConnectedBacklights: Sendable {
    var litBuiltInDisplay: @Sendable () -> CGDirectDisplayID? = { BuiltInDisplay.litDisplay }
    var externalMonitors: @Sendable () -> [any DimmableMonitor] = { ExternalMonitor.connectedMonitors() }
    var hasBlackDisplay: @Sendable () -> Bool = { OnlineDisplays.all().contains { CGDisplayIsAsleep($0) == 0 && OnlineDisplays.maximumGamma(of: $0) == 0 } }
    var restoreColors: @Sendable () -> Void = { CGDisplayRestoreColorSyncSettings() }
    var displayLogText: @Sendable () -> String = { OnlineDisplays.logText }
}
