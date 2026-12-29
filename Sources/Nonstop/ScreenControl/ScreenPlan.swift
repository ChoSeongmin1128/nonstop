import Foundation
import NonstopCore

struct ScreenSituation: Equatable, Sendable {
    var isNonstopOn = false
    var mode = ScreenMode.darkenWhenUnused
    var unusedScreen = UnusedScreenSettings()
    var isLidClosed = false
    var hasExternalDisplay = false
    var isRequestedByAgent = false
    var timeSinceLastUse: TimeInterval = 0
    var darkeningKeptWhileOff: UnusedScreenSettings.Darkening?

    // 외부 모니터 없이 덮으면 보이는 화면이 없고, 맥북 화면은 macOS가 이미 어둡게 함
    var hasVisibleDisplay: Bool { !isLidClosed || hasExternalDisplay }
}

struct ScreenPlan: Equatable, Sendable {
    static let checkIntervalWhileDark: TimeInterval = 0.1

    var keepsDisplaysOn = false
    var darkening: UnusedScreenSettings.Darkening?
    var locksScreen = false
    var timeUntilNextCheck: TimeInterval?

    init(for situation: ScreenSituation) {
        if situation.isRequestedByAgent {
            keepsDisplaysOn = true
            return
        }
        guard situation.isNonstopOn else {
            // 화면을 끄고 잠그는 것은 macOS 설정에 맡기고, 어두운 것만 이어 감
            if situation.hasVisibleDisplay { darkening = situation.darkeningKeptWhileOff }
            if darkening != nil { timeUntilNextCheck = Self.checkIntervalWhileDark }
            return
        }
        switch situation.mode {
        case .followMacOSSetting: break
        case .keepDisplayOn: keepsDisplaysOn = true
        case .darkenWhenUnused: planUnusedScreen(situation)
        }
    }

    private mutating func planUnusedScreen(_ situation: ScreenSituation) {
        // macOS가 화면을 끄거나 화면 보호기를 띄우면 잠기므로, 어둡게 하는 일은 Nonstop이 함
        keepsDisplaysOn = true
        let settings = situation.unusedScreen, unusedTime = situation.timeSinceLastUse
        if unusedTime >= settings.timeUntilDark, situation.hasVisibleDisplay { darkening = settings.darkening }
        locksScreen = settings.timeUntilLock.map { unusedTime >= $0 } ?? false
        let timesUntilThresholds = [settings.timeUntilDark, settings.timeUntilLock].compactMap(\.self).map { $0 - unusedTime }.filter { $0 > 0 }
        timeUntilNextCheck = darkening == nil ? timesUntilThresholds.min() : Self.checkIntervalWhileDark
    }
}
