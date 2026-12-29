import SwiftUI

struct BatteryTab: View {
    let model: AppModel

    var body: some View {
        SettingsForm {
            Section("전원 어댑터와 모니터 없이 덮었을 때") {
                SettingSwitch(title: String(localized: "앱을 느리게 하여 배터리 절약"), isOn: model.settingBinding(\.slowsAppsToSaveBattery))
            }
            Section("느리게 하지 않을 앱") {
                let apps = model.appUsageList.apps
                ForEach(apps) { AppNeverSlowedRow(appUsage: $0, showsMeasuredTime: $0.id == apps.first?.id, neverSlows: model.neverSlowsBinding($0.app)) }
            }
            .disabled(!model.settings.slowsAppsToSaveBattery)
        }
        .onAppear { model.appUsageList.measureNow() }
    }
}
