import NonstopCore
import SwiftUI

struct WeekdayPicker: View {
    private static let buttonDiameter: CGFloat = 28

    @Binding var selection: Set<Weekday>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Weekday.allCases, id: \.self) { weekday in
                Toggle(isOn: isSelected(weekday)) { Text(weekday.shortTitle) }
                    .toggleStyle(CircleToggleStyle(diameter: Self.buttonDiameter))
                    .accessibilityLabel("\(weekday.shortTitle)요일")
            }
        }
    }

    private func isSelected(_ weekday: Weekday) -> Binding<Bool> {
        Binding { selection.contains(weekday) } set: { isSelected in
            if isSelected { selection.insert(weekday) } else { selection.remove(weekday) }
        }
    }
}
