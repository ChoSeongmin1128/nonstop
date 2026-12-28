public struct LowBatteryCutoff: Codable, Hashable, Sendable {
    public static let allowedPercents = 1...99

    public var isEnabled = true
    public var percent = 20 {
        didSet { percent = min(max(percent, Self.allowedPercents.lowerBound), Self.allowedPercents.upperBound) }
    }
    public var turnsBackOnWhenPowerAdapterConnects = true

    public init() {}

    public var extendedPercent: Int { percent / 2 }
}
