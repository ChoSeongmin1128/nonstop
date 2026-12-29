import SwiftUI

struct LowBatteryExtensionRow: View {
    let batteryPercent: Int?
    let extendedPercent: Int
    let keepOnDespiteLowBattery: () -> Void

    var body: some View {
        HStack {
            if let batteryPercent { Text("배터리 \(batteryPercent)%") }
            Spacer()
            ProminentGreenButton(title: String(localized: "\(extendedPercent)%까지 켜기"), action: keepOnDespiteLowBattery)
        }
        .padding(EdgeInsets(top: 0, leading: LayoutMetrics.inset, bottom: 11, trailing: LayoutMetrics.inset))
    }
}
