import SwiftUI

struct AppNeverSlowedRow: View {
    private static let iconSize: CGFloat = 24

    let appUsage: AppUsageList.AppUsage
    let showsMeasuredTime: Bool
    @Binding var neverSlows: Bool

    var body: some View {
        LabeledContent {
            HStack(spacing: 12) {
                if let usageText { Text(usageText).monospacedDigit().foregroundStyle(Color.readableSecondaryText) }
                SettingSwitch(title: appUsage.app.name, isOn: $neverSlows).labelsHidden()
            }
        } label: {
            HStack {
                Image(nsImage: appUsage.app.icon).resizable().frame(width: Self.iconSize, height: Self.iconSize).accessibilityHidden(true)
                SettingLabel(title: appUsage.app.name, caption: appUsage.isUsedByAgent ? String(localized: "에이전트가 쓰는 앱") : nil)
            }
        }
    }

    private var usageText: String? {
        guard let percent = appUsage.averageCPUUsage?.formatted(.percent.precision(.fractionLength(0))) else { return nil }
        return showsMeasuredTime ? String(localized: "지난 1시간 \(percent)") : percent
    }
}
