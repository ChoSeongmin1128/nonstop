import NonstopCore
import SwiftUI

struct ScreenModeTile: View {
    private static let labelsBrokenByMeaning: [ScreenMode: LocalizedStringKey] = [
        .darkenWhenUnused: "입력 없으면\n어둡게",
        .keepDisplayOn: "화면\n항상 켬",
        .followMacOSSetting: "화면\n꺼짐 허용",
    ]

    let mode: ScreenMode
    let isSelected: Bool
    let isActive: Bool
    var showsNameOnOneLine = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ScreenModeIcon(mode: mode)
                    .frame(width: LayoutMetrics.tile.width, height: LayoutMetrics.tile.height)
                    .foregroundStyle(isSelected && isActive ? AnyShapeStyle(Color.textOnAccentGreen) : AnyShapeStyle(.primary))
                    .background(isSelected && isActive ? AnyShapeStyle(Color.accentGreen) : AnyShapeStyle(.quaternary), in: .rect(cornerRadius: LayoutMetrics.tileRadius))
                    .overlay { if isSelected && !isActive { RoundedRectangle(cornerRadius: LayoutMetrics.tileRadius).strokeBorder(.secondary, lineWidth: 2) } }
                label
                    .font(.subheadline)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .multilineTextAlignment(.center)
                    .lineLimit(showsNameOnOneLine ? 1 : 2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mode.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var label: Text {
        if !showsNameOnOneLine, let label = Self.labelsBrokenByMeaning[mode] { Text(label) } else { Text(mode.name) }
    }
}
