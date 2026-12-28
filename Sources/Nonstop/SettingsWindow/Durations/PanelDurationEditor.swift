import NonstopCore
import SwiftUI

struct PanelDurationEditor: View {
    @Binding var draft: PanelDurationDraft
    let existingDurations: [KeepAwakeDuration]
    let onCancel: () -> Void
    let onAdd: (KeepAwakeDuration) -> Void

    @FocusState private var isHoursFieldFocused: Bool

    private var isAlreadyAdded: Bool { draft.duration.map(existingDurations.contains) ?? false }

    var body: some View {
        SettingEditorRow(confirmTitle: "추가", canConfirm: draft.duration != nil && !isAlreadyAdded, onCancel: onCancel) {
            draft.duration.map(onAdd)
        } fields: {
            VStack(alignment: .leading, spacing: 3) {
                durationFields
                if isAlreadyAdded {
                    SettingCaption(text: "이미 추가됨")
                } else if let caption = draft.duration?.panelCaption {
                    SettingCaption(text: caption)
                }
            }
        }
    }

    @ViewBuilder private var durationFields: some View {
        switch draft {
        case .length(let length):
            hoursAndMinutesFields(Binding { length } set: { draft = .length($0) })
        case .endTime(let time):
            ClockTimeField(title: "종료 시간", time: Binding { time } set: { draft = .endTime($0) })
        }
    }

    private func hoursAndMinutesFields(_ length: Binding<HoursAndMinutesDraft>) -> some View {
        HStack(spacing: 4) {
            TextField("시간", text: length.hoursText)
                .frame(width: 44)
                .focused($isHoursFieldFocused)
                .onAppear { isHoursFieldFocused = true }
            Text("시간").accessibilityHidden(true)
            TextField("분", text: length.minutesText)
                .frame(width: 44)
                .padding(.leading, 6)
            Text("분").accessibilityHidden(true)
        }
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
    }
}
