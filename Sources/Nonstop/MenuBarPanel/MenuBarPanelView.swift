import SwiftUI

struct MenuBarPanelView: View {
    let model: AppModel
    let openSettings: () -> Void
    let openApprovalSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PanelHeaderRow(statusText: statusText, isOn: model.status.isOn, turnOn: { model.turnOn() }, turnOff: { model.turnOff() })
                .disabled(model.isOffDueToLowBattery)
            if let message = model.errorMessage {
                ErrorMessageRow(message: message) { model.errorMessage = nil }
            }
            if model.isShowingApprovalGuide {
                separator
                ApprovalRequestSection(openSystemSettings: openApprovalSettings)
            } else {
                controls
            }
        }
    }

    @ViewBuilder private var controls: some View {
        if model.canKeepOnDespiteLowBattery {
            LowBatteryExtensionRow(
                batteryPercent: model.status.batteryPercent,
                extendedPercent: model.settings.lowBatteryCutoff.extendedPercent,
                keepOnDespiteLowBattery: model.keepOnDespiteLowBattery
            )
        }
        separator
        Group {
            ScreenModeGrid(
                selectedMode: model.settings.screenMode,
                isNonstopOn: model.status.isOn,
                selectMode: model.selectScreenMode
            )
            DurationSelector(model: model)
        }
        .disabled(model.isOffDueToLowBattery)
        separator
        HStack {
            if let version = model.appUpdate.versionReadyToInstall {
                ProminentGreenButton(title: String(localized: "\(version) 업데이트"), action: model.appUpdate.startInstalling)
                    .disabled(!model.staysAwakeWhileRelaunching)
            }
            Spacer()
            Button("설정…", action: openSettings).keyboardShortcut(",")
        }
            .padding(EdgeInsets(top: 7, leading: 12, bottom: 9, trailing: 12))
    }

    private var separator: some View { Divider().padding(.horizontal, LayoutMetrics.inset) }

    private var statusText: String {
        model.isShowingApprovalGuide ? String(localized: "권한 필요") : model.status.summaryText(lowBatteryCutoff: model.settings.lowBatteryCutoff, now: .now)
    }
}
