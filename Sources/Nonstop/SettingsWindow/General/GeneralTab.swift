import NonstopCore
import SwiftUI

struct GeneralTab: View {
    private static let dependentRowInset: CGFloat = 16

    let model: AppModel
    @State private var isConfirmingReset = false
    @State private var opensAtLogin = false

    var body: some View {
        SettingsForm {
            automaticOffSection
            menuBarIconSection
            UpdateSection(appUpdate: model.appUpdate, canInstall: model.staysAwakeWhileRelaunching, currentVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
            Section {
                OnOffShortcutRow(model: model)
                SettingSwitch(title: String(localized: "로그인 시 열기"), isOn: $opensAtLogin)
            } footer: {
                HStack {
                    Button("설정 초기화…") { isConfirmingReset = true }
                    Button("Nonstop 종료", action: model.quitApp)
                }
            }
        }
        .onChange(of: opensAtLogin) { changeOpensAtLogin() }
        .onAppear { opensAtLogin = model.opensAtLogin }
        // 시스템 설정에서 바꾸고 돌아온 경우
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in opensAtLogin = model.opensAtLogin }
        .alert("설정을 초기화하겠습니까?", isPresented: $isConfirmingReset) {
            Button("초기화", role: .destructive, action: model.resetSettings)
            Button("취소", role: .cancel) {}
        } message: {
            Text("모든 설정이 기본값으로 돌아갑니다. 기록과 권한은 유지됩니다.")
        }
    }

    private var automaticOffSection: some View {
        let cutoff = model.settingBinding(\.lowBatteryCutoff)
        return Section("제한") {
            SettingSwitch(title: String(localized: "배터리 부족 시 끄기"), isOn: cutoff.isEnabled)
            Group {
                LowBatteryPercentRow(savedPercent: cutoff.wrappedValue.percent) { cutoff.wrappedValue.percent = $0 }
                SettingSwitch(title: String(localized: "전원 어댑터 연결 시 다시 켜기"), isOn: cutoff.turnsBackOnWhenPowerAdapterConnects)
            }
            .padding(.leading, Self.dependentRowInset)
            .disabled(!cutoff.wrappedValue.isEnabled)
            SettingSwitch(title: String(localized: "과열 시 끄기"), caption: String(localized: "모니터 없이 덮은 채 macOS가 과열로 성능을 제한할 때"), isOn: model.settingBinding(\.turnsOffWhenOverheated))
            SettingSegmentedPicker(title: String(localized: "식으면 다시 켜기"), options: TurningBackOnAfterCooling.allCases, optionTitle: \.title, selection: model.settingBinding(\.turningBackOnAfterCooling))
                .padding(.leading, Self.dependentRowInset)
                .disabled(!model.settings.turnsOffWhenOverheated)
            SettingSwitch(title: String(localized: "저전력 모드 시 끄기"), isOn: model.settingBinding(\.turnsOffWhenLowPowerModeTurnsOn))
        }
    }

    private var menuBarIconSection: some View {
        Section("메뉴 막대 아이콘") {
            SettingSwitch(title: String(localized: "애니메이션"), isOn: model.settingBinding(\.animatesMenuBarIcon))
            SettingSegmentedPicker(title: String(localized: "꺼짐 표시"), options: OffStateIconStyle.allCases, optionTitle: \.title, selection: model.settingBinding(\.offStateIconStyle))
        }
    }

    private func changeOpensAtLogin() {
        guard opensAtLogin != model.opensAtLogin else { return }
        model.opensAtLogin = opensAtLogin
        opensAtLogin = model.opensAtLogin
    }
}
