public struct NonstopSettings: Codable, Hashable, Sendable {
    public var lowBatteryCutoff = LowBatteryCutoff()
    public var turnsOffWhenOverheated = true
    public var turnsOffWhenLowPowerModeTurnsOn = false
    public var screenMode = ScreenMode.darkenWhenUnused
    public var unusedScreen = UnusedScreenSettings()
    public var locksWhenLidOpens = false
    public var panelDurations: [KeepAwakeDuration] = [.indefinite, .minutes(120)]
    public var turnsOnWhenPowerAdapterConnects = true
    public var wifiAutoOnRules: [WiFiAutoOnRule] = []
    public var scheduledWakes: [ScheduledWake] = []
    public var durationAfterScheduledWake = KeepAwakeDuration.minutes(120)
    public var historyRetention = HistoryRetention.days30
    public var animatesMenuBarIcon = true
    public var offStateIconStyle = OffStateIconStyle.slashed
    public var onOffShortcut: GlobalShortcut?

    public init() {}
}

// 새 버전에서 추가된 항목이 없는 옛 설정 파일도 읽도록, 빠진 항목은 기본값으로 채움
extension NonstopSettings {
    enum CodingKeys: String, CodingKey {
        case lowBatteryCutoff, turnsOffWhenOverheated, turnsOffWhenLowPowerModeTurnsOn, screenMode, unusedScreen, locksWhenLidOpens, panelDurations
        case turnsOnWhenPowerAdapterConnects, wifiAutoOnRules, scheduledWakes, durationAfterScheduledWake, historyRetention
        case animatesMenuBarIcon, offStateIconStyle, onOffShortcut
    }

    public init(from decoder: any Decoder) throws {
        self.init()
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        func replaceDefault<Value: Decodable>(_ property: WritableKeyPath<Self, Value>, with key: CodingKeys) throws {
            if let value = try saved.decodeIfPresent(Value.self, forKey: key) { self[keyPath: property] = value }
        }
        try replaceDefault(\.lowBatteryCutoff, with: .lowBatteryCutoff)
        try replaceDefault(\.turnsOffWhenOverheated, with: .turnsOffWhenOverheated)
        try replaceDefault(\.turnsOffWhenLowPowerModeTurnsOn, with: .turnsOffWhenLowPowerModeTurnsOn)
        try replaceDefault(\.screenMode, with: .screenMode)
        try replaceDefault(\.unusedScreen, with: .unusedScreen)
        try replaceDefault(\.locksWhenLidOpens, with: .locksWhenLidOpens)
        try replaceDefault(\.panelDurations, with: .panelDurations)
        try replaceDefault(\.turnsOnWhenPowerAdapterConnects, with: .turnsOnWhenPowerAdapterConnects)
        try replaceDefault(\.wifiAutoOnRules, with: .wifiAutoOnRules)
        try replaceDefault(\.scheduledWakes, with: .scheduledWakes)
        try replaceDefault(\.durationAfterScheduledWake, with: .durationAfterScheduledWake)
        try replaceDefault(\.historyRetention, with: .historyRetention)
        try replaceDefault(\.animatesMenuBarIcon, with: .animatesMenuBarIcon)
        try replaceDefault(\.offStateIconStyle, with: .offStateIconStyle)
        try replaceDefault(\.onOffShortcut, with: .onOffShortcut)
    }
}
