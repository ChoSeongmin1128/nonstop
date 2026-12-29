public struct PowerConditions: Hashable, Sendable {
    public var isPowerAdapterConnected = false
    public var batteryPercent: Int?
    public var isLidClosed: Bool?
    // root 도우미는 화면을 읽지 못해 앱이 알려 줌. 알려 주기 전에는 nil
    public var hasExternalDisplay: Bool?
    public var thermalPressureLevel: Int?
    public var isLowPowerModeOn = false

    public init() {}

    // 덮개 값이 없는 맥과, 앱이 외부 화면을 알려 주기 전은 해당하지 않음
    var isRunningOnBatteryWithLidClosedAndNoDisplay: Bool { !isPowerAdapterConnected && isLidClosed == true && hasExternalDisplay == false }
}
