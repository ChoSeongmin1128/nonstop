import NonstopCore
import SwiftUI

struct DurationAfterWakeRow: View {
    private enum Choice: CaseIterable {
        case indefinite, length

        var title: String {
            switch self {
            case .indefinite: KeepAwakeDuration.indefinite.title()
            case .length: String(localized: "직접 설정")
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
        CommitOnFinishTextField(title: String(localized: "지속 시간"), savedText: DurationText.hoursAndMinutes(minutes), alignment: .center) { typedText in
            // 입력하던 중 무기한을 고르면 칸이 사라지면서 불리므로, 고른 값을 덮어쓰지 않음
            if case .minutes = duration, let typedMinutes = DurationText.minutes(typed: typedText) { duration = .minutes(typedMinutes) }
        }
        .frame(width: 110)
    }
}
