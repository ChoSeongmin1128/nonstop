import SwiftUI

struct PanelHeaderRow: View {
    let statusText: String
    let isOn: Bool
    let turnOn: () -> Void
    let turnOff: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("Nonstop").font(.title3).fontWeight(.semibold)
                Text(statusText).font(.subheadline).foregroundStyle(Color.readableSecondaryText)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Toggle("Nonstop", isOn: Binding { isOn } set: { $0 ? turnOn() : turnOff() })
                .toggleStyle(.switch)
                .tint(.accentGreen)
                .labelsHidden()
        }
        .padding(EdgeInsets(top: 12, leading: LayoutMetrics.inset, bottom: 11, trailing: LayoutMetrics.inset))
    }
}
