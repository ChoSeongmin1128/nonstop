import SwiftUI

struct CircleToggleStyle: ToggleStyle {
    let diameter: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .fontWeight(configuration.isOn ? .semibold : .regular)
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(Color.textOnAccentGreen) : AnyShapeStyle(.primary))
                .frame(width: diameter, height: diameter)
                .background(configuration.isOn ? AnyShapeStyle(Color.accentGreen) : AnyShapeStyle(.quaternary), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? [.isToggle, .isSelected] : .isToggle)
    }
}
