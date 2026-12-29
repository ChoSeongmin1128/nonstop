import SwiftUI

struct SettingsTabContent: View {
    static let width: CGFloat = 560

    let tab: SettingsTab
    let model: AppModel
    let wifiNetworkAccess: any WiFiNetworkAccess
    var onHeightChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        selectedTab
            .tint(.accentGreen)
            .frame(width: Self.width)
            // 창이 내용보다 1픽셀만 낮아도 글자가 한 줄로 잘리므로, 창 높이에 눌리지 않게 함
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height, action: onHeightChange)
            // 창 높이가 바뀌는 동안 내용이 위쪽에 붙어 있게 함
            .frame(maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder private var selectedTab: some View {
        switch tab {
        case .general: GeneralTab(model: model)
        case .durations: DurationsTab(model: model)
        case .screenModes: ScreenModesTab(model: model)
        case .battery: BatteryTab(model: model)
        case .automation: AutomationTab(model: model, wifiNetworkAccess: wifiNetworkAccess)
        case .scheduledWakes: ScheduledWakesTab(model: model)
        case .history: HistoryTab(model: model)
        }
    }
}
