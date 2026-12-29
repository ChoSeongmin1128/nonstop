import NonstopCore
import SwiftUI

struct ScreenModesTab: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                ForEach(ScreenMode.allCases) { mode in
                    ScreenModeTile(mode: mode, isSelected: mode == model.settings.screenMode, isActive: true, showsNameOnOneLine: true) { model.changeSettings { $0.screenMode = mode } }
                }
            }
            .padding([.horizontal, .top], 16)
            SettingsForm {
                if model.settings.screenMode == .darkenWhenUnused { unusedScreenSection }
                Section { SettingSwitch(title: String(localized: "덮개를 열 때 잠금"), isOn: model.settingBinding(\.locksWhenLidOpens)) }
            }
        }
    }

    private var unusedScreenSection: some View {
        let unusedScreen = model.settingBinding(\.unusedScreen)
        return Section(ScreenMode.darkenWhenUnused.name) {
            SettingSegmentedPicker(title: String(localized: "어두워지는 시간"), textBeforeOptions: String(localized: "입력 없이"), options: UnusedScreenSettings.choicesOfMinutesUntilDark, optionTitle: { DurationText.hoursAndMinutes($0) }, selection: unusedScreen.minutesUntilDark)
            SettingSegmentedPicker(title: String(localized: "어둡게 하는 방법"), options: UnusedScreenSettings.Darkening.allCases, optionTitle: \.title, selection: unusedScreen.darkening)
            SettingSegmentedPicker(
                title: String(localized: "어두워진 뒤 잠금"), options: UnusedScreenSettings.choicesOfMinutesFromDarkUntilLock,
                optionTitle: { $0.map { String(localized: "\(DurationText.hoursAndMinutes($0)) 후") } ?? String(localized: "안 함") }, selection: unusedScreen.minutesFromDarkUntilLock
            )
        }
    }
}
