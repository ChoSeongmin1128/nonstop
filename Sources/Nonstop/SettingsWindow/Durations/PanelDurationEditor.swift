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
        SettingEditorRow(confirmTitle: String(localized: "추가"), canConfirm: draft.duration != nil && !isAlreadyAdded, onCancel: onCancel) {
            draft.duration.map(onAdd)
        } fields: {
            VStack(alignment: .leading, spacing: 3) {
                durationFields
                if isAlreadyAdded {
                    SettingCaption(text: String(localized: "이미 추가됨"))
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
            ClockTimeField(title: String(localized: "종료 시간"), time: Binding { time } set: { draft = .endTime($0) })
        }
    }

    private func hoursAndMinutesFields(_ length: Binding<HoursAndMinutesDraft>) -> some View {
        let hours = String(localized: "시간(단위)", defaultValue: "시간"), minutes = String(localized: "분(단위)", defaultValue: "분")
        return HStack(spacing: 4) {
            TextField(hours, text: length.hoursText)
                .frame(width: 44)
                .focused($isHoursFieldFocused)
                .onAppear { isHoursFieldFocused = true }
            Text(hours).accessibilityHidden(true)
            TextField(minutes, text: length.minutesText)
                .frame(width: 44)
                .padding(.leading, 6)
            Text(minutes).accessibilityHidden(true)
        }
        .labelsHidden()
        .textFieldStyle(.roundedBorder)
        .multilineTextAlignment(.trailing)
    }
}
