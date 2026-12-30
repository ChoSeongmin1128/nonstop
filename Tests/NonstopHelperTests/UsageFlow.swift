import Foundation
import NonstopCore
import Testing

enum UsageAction: Hashable, Sendable {
    case plugIn, unplug
    case choose(KeepAwakeDuration), chooseCustomEnd, setCustomEnd(Date)
    case switchOff, switchOn, toggleWithoutPanel
    case pass(minutes: Int)
    case batteryDrops(to: Int), keepOnDespiteLowBattery
    case closeLid, openLid, connectDisplay, disconnectDisplay
    case overheat, coolDown
    case agentTurnsOn(minutes: Int), agentTurnsOff
    case connectWiFi, disconnectWiFi
    case setTurnsOnWithPowerAdapter(Bool)
    case restartApp, helperCrashes
}

// 사용자가 하는 조작과, 조작할 때마다 패널에 보여야 하는 것. 스위치가 켜져 있으면 실제로도 잠자기가 막혀 있어야 함
struct UsageFlow: CustomTestStringConvertible, Sendable {
    let name: String
    var startsWithPowerAdapter = false
    var start = december2026(28, 18, 0)
    var settings = Self.settingsWithOfficeWiFi
    let steps: [(action: UsageAction, panel: String)]

    var testDescription: String { name }

    static let officeWiFi = "Office"

    static let settingsWithOfficeWiFi: NonstopSettings = {
        var settings = NonstopSettings()
        settings.wifiAutoOnRules = [WiFiAutoOnRule(networkName: officeWiFi)]
        return settings
    }()

    private static let settingsWithMorningWake: NonstopSettings = {
        var settings = NonstopSettings()
        settings.scheduledWakes = [ScheduledWake(time: ClockTime(hour: 6, minute: 30), weekdays: Set(Weekday.allCases))]
        return settings
    }()

    private static let settingsTurningBackOnOnlyOnPowerAdapter: NonstopSettings = {
        var settings = NonstopSettings()
        settings.turningBackOnAfterCooling = .onlyOnPowerAdapter
        return settings
    }()

    private static let twoHours = UsageAction.choose(.minutes(120)), indefinitely = UsageAction.choose(.indefinite)
    private static let until8 = "켜짐, 오늘 오후 8:00까지 [2시간]", onByAdapter = "켜짐, 전원 어댑터 연결됨 [무기한]", onIndefinitely = "켜짐, 무기한 [무기한]"

    static let all = withoutPowerAdapter + withPowerAdapter + lidAndLimits + agentsAndConditions + restarts

    static let withoutPowerAdapter = [
        UsageFlow(name: "배터리, 무기한", steps: [
            (indefinitely, onIndefinitely), (.pass(minutes: 600), onIndefinitely), (.switchOff, "꺼짐 [무기한]"), (.pass(minutes: 60), "꺼짐 [무기한]"), (.switchOn, onIndefinitely),
        ]),
        UsageFlow(name: "배터리, 2시간이 지나고 다시 켬", steps: [
            (twoHours, until8), (.pass(minutes: 119), until8), (.pass(minutes: 1), "꺼짐 [2시간]"), (.pass(minutes: 600), "꺼짐 [2시간]"), (.switchOn, "켜짐, 오늘 오전 8:00까지 [2시간]"),
        ]),
        UsageFlow(name: "배터리, 직접 설정이 지나고 다시 켬", steps: [
            (.chooseCustomEnd, "켜짐, 오늘 오후 8:00까지 [직접 설정]"), (.setCustomEnd(december2026(28, 21, 34)), "켜짐, 오늘 오후 9:34까지 [직접 설정]"),
            (.pass(minutes: 213), "켜짐, 오늘 오후 9:34까지 [직접 설정]"), (.pass(minutes: 1), "꺼짐 [직접 설정]"), (.switchOn, "켜짐, 내일 오전 1:08까지 [직접 설정]"),
        ]),
        UsageFlow(name: "배터리, 켜 둔 채 시간 바꾸기", steps: [
            (twoHours, until8), (.pass(minutes: 30), until8), (indefinitely, onIndefinitely), (twoHours, "켜짐, 오늘 오후 8:30까지 [2시간]"),
            (.chooseCustomEnd, "켜짐, 오늘 오후 8:30까지 [직접 설정]"), (.pass(minutes: 120), "꺼짐 [직접 설정]"),
        ]),
        UsageFlow(name: "배터리, 2시간을 끄고 다시 켬", steps: [
            (twoHours, until8), (.pass(minutes: 30), until8), (.switchOff, "꺼짐 [2시간]"), (.switchOn, "켜짐, 오늘 오후 8:30까지 [2시간]"), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
    ]

    static let withPowerAdapter = [
        UsageFlow(name: "어댑터, 손대지 않음", startsWithPowerAdapter: true, steps: [
            (.pass(minutes: 600), onByAdapter), (.unplug, onIndefinitely), (.pass(minutes: 600), onIndefinitely), (.plugIn, onIndefinitely), (.switchOff, "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "어댑터, 끄고 다시 연결", startsWithPowerAdapter: true, steps: [
            (.switchOff, "꺼짐 [무기한]"), (.pass(minutes: 60), "꺼짐 [무기한]"), (.unplug, "꺼짐 [무기한]"), (.plugIn, onByAdapter), (.switchOff, "꺼짐 [무기한]"), (.switchOn, onIndefinitely), (.unplug, onIndefinitely),
        ]),
        UsageFlow(name: "어댑터, 2시간이 지나고 뺐다가 다시 연결", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 119), until8), (.pass(minutes: 1), "꺼짐 [2시간]"), (.pass(minutes: 60), "꺼짐 [2시간]"),
            (.unplug, "꺼짐 [2시간]"), (.plugIn, onByAdapter), (twoHours, "켜짐, 오늘 오후 11:00까지 [2시간]"), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 자정을 넘기는 2시간", startsWithPowerAdapter: true, start: december2026(28, 22, 50), steps: [
            (twoHours, "켜짐, 내일 오전 12:50까지 [2시간]"), (.pass(minutes: 70), "켜짐, 오늘 오전 12:50까지 [2시간]"), (.pass(minutes: 50), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 2시간 안에 뺐다가 다시 연결", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 60), until8), (.unplug, until8), (.pass(minutes: 30), until8), (.plugIn, until8), (.pass(minutes: 30), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "배터리로 2시간을 고른 뒤 어댑터 연결", steps: [
            (twoHours, until8), (.pass(minutes: 60), until8), (.plugIn, until8), (.pass(minutes: 60), "꺼짐 [2시간]"), (.unplug, "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 2시간이 지난 뒤 뺌", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 180), "꺼짐 [2시간]"), (.unplug, "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "2시간이 끝난 뒤 어댑터 연결, 끄고 다시 켬", steps: [
            (twoHours, until8), (.pass(minutes: 120), "꺼짐 [2시간]"), (.plugIn, onByAdapter), (.unplug, onIndefinitely), (.switchOff, "꺼짐 [무기한]"), (.switchOn, onIndefinitely),
        ]),
        UsageFlow(name: "어댑터, 직접 설정", startsWithPowerAdapter: true, steps: [
            (.chooseCustomEnd, "켜짐, 오늘 오후 8:00까지 [직접 설정]"), (.setCustomEnd(december2026(28, 21, 34)), "켜짐, 오늘 오후 9:34까지 [직접 설정]"), (.unplug, "켜짐, 오늘 오후 9:34까지 [직접 설정]"),
            (.plugIn, "켜짐, 오늘 오후 9:34까지 [직접 설정]"), (.pass(minutes: 214), "꺼짐 [직접 설정]"), (.switchOn, "켜짐, 내일 오전 1:08까지 [직접 설정]"),
        ]),
        UsageFlow(name: "어댑터, 켜 둔 채 시간 바꾸기", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 30), until8), (.chooseCustomEnd, "켜짐, 오늘 오후 8:00까지 [직접 설정]"), (indefinitely, onIndefinitely),
            (.pass(minutes: 600), onIndefinitely), (twoHours, "켜짐, 오늘 오전 6:30까지 [2시간]"), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 2시간을 끄고 다시 켬", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 30), until8), (.switchOff, "꺼짐 [2시간]"), (.switchOn, "켜짐, 오늘 오후 8:30까지 [2시간]"), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 2시간을 오른쪽 클릭이나 단축키로 끄고 켬", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.toggleWithoutPanel, "꺼짐 [2시간]"), (.toggleWithoutPanel, onIndefinitely),
        ]),
    ]

    static let lidAndLimits = [
        UsageFlow(name: "덮고 모니터로 쓰며 2시간", startsWithPowerAdapter: true, steps: [
            (.connectDisplay, onByAdapter), (.closeLid, onByAdapter), (twoHours, until8), (.overheat, until8), (.coolDown, until8), (.openLid, until8), (.closeLid, until8), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "2시간을 고르고 모니터 없이 덮고 옮김", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.unplug, until8), (.closeLid, until8), (.pass(minutes: 60), until8), (.openLid, until8), (.plugIn, until8), (.pass(minutes: 60), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "무기한, 배터리 부족, 임시로 켜기, 어댑터 연결", steps: [
            (indefinitely, onIndefinitely), (.batteryDrops(to: 20), "꺼짐, 배터리 부족 [무기한]"), (.keepOnDespiteLowBattery, "켜짐, 배터리 10%까지 [무기한]"),
            (.batteryDrops(to: 10), "꺼짐, 배터리 부족 [무기한]"), (.plugIn, onIndefinitely), (.switchOff, "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "2시간, 배터리 부족, 임시로 켜기", steps: [
            (twoHours, until8), (.pass(minutes: 60), until8), (.batteryDrops(to: 20), "꺼짐, 배터리 부족 [2시간]"),
            (.keepOnDespiteLowBattery, "켜짐, 오늘 오후 8:00 또는 배터리 10%까지 [2시간]"), (.pass(minutes: 60), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "2시간, 배터리 부족, 시간 안에 어댑터 연결", steps: [
            (twoHours, until8), (.batteryDrops(to: 20), "꺼짐, 배터리 부족 [2시간]"), (.pass(minutes: 60), "꺼짐, 배터리 부족 [2시간]"), (.plugIn, until8), (.pass(minutes: 60), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "2시간, 배터리 부족, 시간이 지난 뒤 어댑터 연결", steps: [
            (twoHours, until8), (.batteryDrops(to: 20), "꺼짐, 배터리 부족 [2시간]"), (.pass(minutes: 121), "꺼짐 [2시간]"), (.plugIn, onByAdapter),
        ]),
        UsageFlow(name: "배터리가 적은 채 어댑터를 뺐다가 다시 연결", startsWithPowerAdapter: true, steps: [
            (.batteryDrops(to: 15), onByAdapter), (twoHours, until8), (.unplug, "꺼짐, 배터리 부족 [2시간]"), (.plugIn, until8), (indefinitely, onIndefinitely), (.unplug, "꺼짐, 배터리 부족 [무기한]"), (.plugIn, onIndefinitely),
        ]),
        UsageFlow(name: "모니터 없이 덮은 채 과열", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.closeLid, until8), (.overheat, "꺼짐, 과열 [2시간]"), (.coolDown, "꺼짐, 과열 [2시간]"), (.pass(minutes: 10), until8), (.overheat, "꺼짐, 과열 [2시간]"), (.pass(minutes: 110), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "배터리로 덮은 채 과열, 식기 전에 엶", steps: [
            (indefinitely, onIndefinitely), (.closeLid, onIndefinitely), (.overheat, "꺼짐, 과열 [무기한]"), (.pass(minutes: 10), "꺼짐, 과열 [무기한]"), (.coolDown, onIndefinitely), (.overheat, "꺼짐, 과열 [무기한]"), (.openLid, onIndefinitely),
        ]),
        UsageFlow(name: "과열로 꺼진 뒤 어댑터 연결 시에만 다시 켜기", settings: settingsTurningBackOnOnlyOnPowerAdapter, steps: [
            (twoHours, until8), (.closeLid, until8), (.overheat, "꺼짐, 과열 [2시간]"), (.coolDown, "꺼짐, 과열 [2시간]"), (.pass(minutes: 30), "꺼짐, 과열 [2시간]"), (.plugIn, until8),
        ]),
    ]

    static let agentsAndConditions = [
        UsageFlow(name: "에이전트만 켬", steps: [
            (.agentTurnsOn(minutes: 60), "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.pass(minutes: 60), "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "에이전트가 켠 것을 사용자가 끔", steps: [
            (.agentTurnsOn(minutes: 60), "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.switchOff, "꺼짐 [무기한]"), (.switchOn, onIndefinitely),
        ]),
        UsageFlow(name: "2시간보다 에이전트가 늦게 끝남", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.agentTurnsOn(minutes: 180), "켜짐, 오늘 오후 9:00까지, Claude [2시간]"), (.pass(minutes: 120), "켜짐, 오늘 오후 9:00까지, Claude [없음]"), (.pass(minutes: 60), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "2시간보다 에이전트가 일찍 끝남", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.agentTurnsOn(minutes: 60), until8), (.agentTurnsOff, until8), (.agentTurnsOn(minutes: 60), until8), (.pass(minutes: 60), until8), (.pass(minutes: 60), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터로 켜진 채 에이전트가 켬", startsWithPowerAdapter: true, steps: [
            (.agentTurnsOn(minutes: 60), onByAdapter), (.pass(minutes: 60), onByAdapter), (.agentTurnsOn(minutes: 60), onByAdapter), (.unplug, onIndefinitely), (.pass(minutes: 60), onIndefinitely),
        ]),
        UsageFlow(name: "어댑터가 있는 채 끈 뒤 에이전트가 켬", startsWithPowerAdapter: true, steps: [
            (.switchOff, "꺼짐 [무기한]"), (.agentTurnsOn(minutes: 60), "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.unplug, "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.pass(minutes: 60), "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "Wi-Fi로 켜짐", steps: [
            (.connectWiFi, "켜짐, Wi-Fi: Office [없음]"), (.disconnectWiFi, "꺼짐 [무기한]"), (.connectWiFi, "켜짐, Wi-Fi: Office [없음]"), (indefinitely, onIndefinitely), (.disconnectWiFi, onIndefinitely),
        ]),
        UsageFlow(name: "Wi-Fi가 연결된 채 2시간", steps: [
            (.connectWiFi, "켜짐, Wi-Fi: Office [없음]"), (twoHours, until8), (.disconnectWiFi, until8), (.connectWiFi, until8), (.pass(minutes: 120), "꺼짐 [2시간]"), (.disconnectWiFi, "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터, 설정에서 자동 켜기를 끄고 켬", startsWithPowerAdapter: true, steps: [
            (.setTurnsOnWithPowerAdapter(false), "꺼짐 [무기한]"), (.setTurnsOnWithPowerAdapter(true), onByAdapter), (twoHours, until8),
            (.setTurnsOnWithPowerAdapter(false), until8), (.setTurnsOnWithPowerAdapter(true), until8), (.pass(minutes: 120), "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "어댑터가 있는 채 끈 뒤 깨우기", startsWithPowerAdapter: true, start: december2026(29, 5, 0), settings: settingsWithMorningWake, steps: [
            (.switchOff, "꺼짐 [무기한]"), (.pass(minutes: 90), "켜짐, 오늘 오전 8:30까지, 깨우기 [없음]"), (.pass(minutes: 120), "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "2시간이 끝나기 전에 깨우기", startsWithPowerAdapter: true, start: december2026(29, 5, 0), settings: settingsWithMorningWake, steps: [
            (twoHours, "켜짐, 오늘 오전 7:00까지 [2시간]"), (.pass(minutes: 90), "켜짐, 오늘 오전 8:30까지, 깨우기 [2시간]"), (.pass(minutes: 30), "켜짐, 오늘 오전 8:30까지, 깨우기 [없음]"), (.pass(minutes: 90), "꺼짐 [2시간]"),
        ]),
    ]

    static let restarts = [
        UsageFlow(name: "배터리, 앱 다시 켜기", steps: [
            (indefinitely, onIndefinitely), (.restartApp, "꺼짐 [무기한]"), (twoHours, until8), (.restartApp, "꺼짐 [무기한]"),
        ]),
        UsageFlow(name: "어댑터, 앱 다시 켜기", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.restartApp, onByAdapter), (.switchOff, "꺼짐 [무기한]"), (.restartApp, onByAdapter),
        ]),
        UsageFlow(name: "도우미가 갑자기 끝남, 무기한", steps: [
            (indefinitely, onIndefinitely), (.helperCrashes, onIndefinitely),
        ]),
        UsageFlow(name: "도우미가 갑자기 끝남, 어댑터", startsWithPowerAdapter: true, steps: [
            (.helperCrashes, onByAdapter), (.unplug, onIndefinitely),
        ]),
        UsageFlow(name: "도우미가 갑자기 끝남, 어댑터와 2시간", startsWithPowerAdapter: true, steps: [
            (twoHours, until8), (.pass(minutes: 60), until8), (.helperCrashes, until8), (.pass(minutes: 60), "꺼짐 [2시간]"), (.helperCrashes, "꺼짐 [2시간]"),
        ]),
        UsageFlow(name: "도우미가 갑자기 끝남, 어댑터가 있는 채 끔", startsWithPowerAdapter: true, steps: [
            (.switchOff, "꺼짐 [무기한]"), (.helperCrashes, "꺼짐 [무기한]"), (.agentTurnsOn(minutes: 60), "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.helperCrashes, "켜짐, 오늘 오후 7:00까지, Claude [없음]"), (.pass(minutes: 60), "꺼짐 [무기한]"),
        ]),
    ]
}
