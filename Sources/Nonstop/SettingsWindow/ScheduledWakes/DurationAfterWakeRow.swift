import NonstopCore
import SwiftUI

struct DurationAfterWakeRow: View {
    private enum Choice: CaseIterable {
        case indefinite, length

        var title: String {
            switch self {
            case .indefinite: KeepAwakeDuration.indefinite.title()
            case .length: "직접 설정"
            }
        }
    }

    @Binding var duration: KeepAwakeDuration
    @State private var latestLengthInMinutes = 120

    var body: some View {
        LabeledContent("깨운 뒤 지속 시간") {
            HStack(spacing: 10) {
                if case .minutes(let minutes) = duration { lengthField(minutes: minutes) }
                Picker("깨운 뒤 지속 시간", selection: choice) {
                    ForEach(Choice.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    private var choice: Binding<Choice> {
        Binding { duration == .indefinite ? .indefinite : .length } set: { newChoice in
            if case .minutes(let minutes) = duration { latestLengthInMinutes = minutes }
            duration = newChoice == .indefinite ? .indefinite : .minutes(latestLengthInMinutes)
        }
    }

    private func lengthField(minutes: Int) -> some View {
        CommitOnFinishTextField(title: "지속 시간", savedText: DurationText.hoursAndMinutes(minutes), alignment: .center) { typedText in
            if let typedMinutes = DurationText.minutes(typed: typedText) { duration = .minutes(typedMinutes) }
        }
        .frame(width: 110)
    }
}
