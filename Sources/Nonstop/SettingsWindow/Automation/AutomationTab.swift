import NonstopCore
import SwiftUI

struct AutomationTab: View {
    let model: AppModel
    let wifiNetworkAccess: any WiFiNetworkAccess
    @State private var networkNameEntry: WiFiNetworkNameEntry

    init(model: AppModel, wifiNetworkAccess: any WiFiNetworkAccess, networkNameEntry: WiFiNetworkNameEntry? = nil) {
        self.model = model
        self.wifiNetworkAccess = wifiNetworkAccess
        _networkNameEntry = State(initialValue: networkNameEntry ?? WiFiNetworkNameEntry(wifiNetworkAccess: wifiNetworkAccess))
    }

    var body: some View {
        SettingsForm {
            Section {
                SettingSwitch(title: String(localized: "전원 어댑터 연결"), isOn: model.settingBinding(\.turnsOnWhenPowerAdapterConnects))
                ForEach(model.settings.wifiAutoOnRules, content: wifiRuleRow)
                if networkNameEntry.isEditing {
                    WiFiNetworkNameEditor(
                        entry: networkNameEntry,
                        isAlreadyAdded: model.settings.hasWiFiAutoOnRule(for: networkNameEntry.networkName),
                        onAdd: addWiFiRule
                    )
                }
                if needsLocationPermission { locationPermissionRow }
            } header: {
                Text("다음 조건일 때 켜기")
            } footer: {
                Button("Wi-Fi 추가…", action: networkNameEntry.startEditing).disabled(networkNameEntry.isEditing)
            }
        }
        .onChange(of: wifiNetworkAccess.locationPermission) { networkNameEntry.fillInConnectedNetworkIfEmpty() }
    }

    private func wifiRuleRow(_ rule: WiFiAutoOnRule) -> some View {
        let title = String(localized: "Wi-Fi: \(rule.networkName)")
        return LabeledContent(title) {
            HStack(spacing: 12) {
                Button("삭제") { model.changeSettings { $0.wifiAutoOnRules.removeAll { $0.id == rule.id } } }
                    .accessibilityLabel("\(title) 삭제")
                SettingSwitch(title: title, isOn: Binding { rule.isEnabled } set: { isEnabled in
                    model.changeSettings { $0.wifiAutoOnRules.changeElement(id: rule.id) { $0.isEnabled = isEnabled } }
                })
                .labelsHidden()
            }
        }
    }

    private var needsLocationPermission: Bool {
        let usesWiFi = !model.settings.wifiAutoOnRules.isEmpty
        return switch wifiNetworkAccess.locationPermission {
        case .allowed: false
        case .denied: usesWiFi || networkNameEntry.isEditing
        case .notRequested: usesWiFi && !networkNameEntry.isEditing
        }
    }

    private var locationPermissionRow: some View {
        LabeledContent("위치 접근 권한 필요") {
            if wifiNetworkAccess.locationPermission == .denied {
                Button("시스템 설정 열기", action: wifiNetworkAccess.openLocationPermissionSettings)
            } else {
                Button("허용…", action: wifiNetworkAccess.requestLocationPermission)
            }
        }
    }

    private func addWiFiRule(for networkName: String) {
        model.changeSettings { $0.addWiFiAutoOnRule(for: networkName) }
        networkNameEntry.finishEditing()
    }
}
