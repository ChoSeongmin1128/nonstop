import SwiftUI

struct ScheduledWakeEditor: View {
    @Binding var draft: ScheduledWakeDraft
    let onCancel: () -> Void
    let onSave: () -> Void

    var body: some View {
        SettingEditorRow(confirmTitle: "저장", canConfirm: draft.canSave, onCancel: onCancel, onConfirm: onSave) {
            VStack(alignment: .leading, spacing: 8) {
                ClockTimeField(title: "시간", time: $draft.time)
                WeekdayPicker(selection: $draft.weekdays)
            }
        }
    }
}
