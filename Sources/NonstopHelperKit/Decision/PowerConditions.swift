public struct PowerConditions: Hashable, Sendable {
    public var isPowerAdapterConnected = false
    public var batteryPercent: Int?
    public var isLidClosed: Bool?
    public var closedLidCausesSleep: Bool?
    public var thermalPressureLevel: Int?
    public var isLowPowerModeOn = false

    public init() {}
}
