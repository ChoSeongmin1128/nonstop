import NonstopCore
import SwiftUI

struct ScreenModesTab: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                ForEach(ScreenMode.allCases) { mode in
                    ScreenModeTile(mode: mode, isSelected: mode == model.settings.screenMode, isActive: true) { model.changeSettings { $0.screenMode = mode } }
                        .frame(width: 100)
                }
                Spacer()
            }
            .padding([.horizontal, .top], 16)
            SettingsForm {
                if model.settings.screenMode == .darkenWhenUnused { unusedScreenSection }
                Section { SettingSwitch(title: "덮개를 열 때 잠금", isOn: model.settingBinding(\.locksWhenLidOpens)) }
            }
        }
    }

    private var unusedScreenSection: some View {
        let unusedScreen = model.settingBinding(\.unusedScreen)
        return Section {
            SettingSegmentedPicker(title: "사용하지 않을 때", options: UnusedScreenSettings.choicesOfMinutesUntilDark, optionTitle: { "\($0)분 후" }, selection: unusedScreen.minutesUntilDark)
            SettingSegmentedPicker(title: "화면", options: UnusedScreenSettings.Darkening.allCases, optionTitle: \.title, selection: unusedScreen.darkening)
            SettingSegmentedPicker(
                title: "잠금", options: UnusedScreenSettings.choicesOfMinutesFromDarkUntilLock,
                optionTitle: { $0.map { "\(DurationText.hoursAndMinutes($0)) 후" } ?? "안 함" }, selection: unusedScreen.minutesFromDarkUntilLock
            )
        }
    }
}
