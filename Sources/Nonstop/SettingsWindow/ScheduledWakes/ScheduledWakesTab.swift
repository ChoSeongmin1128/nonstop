import NonstopCore
import SwiftUI

struct ScheduledWakesTab: View {
    let model: AppModel
    @State var draft: ScheduledWakeDraft?

    var body: some View {
        SettingsForm {
            Section {
                ForEach(model.settings.scheduledWakes) { wake in
                    if draft?.editedWakeID == wake.id { editor } else { wakeRow(wake) }
                }
                if let draft, draft.editedWakeID == nil { editor }
            } footer: {
                Button("깨우기 추가…") { draft = ScheduledWakeDraft(newWakeAt: ClockTime(timeOfDayIn: .now)) }.disabled(draft != nil)
            }
            Section { DurationAfterWakeRow(duration: model.settingBinding(\.durationAfterScheduledWake)) }
        }
        // 설정 초기화로 편집하던 항목이 없어지면 편집 칸도 함께 사라짐
        .onChange(of: model.settings.scheduledWakes) { _, scheduledWakes in
            if let editedWakeID = draft?.editedWakeID, !scheduledWakes.contains(where: { $0.id == editedWakeID }) { draft = nil }
        }
    }

    @ViewBuilder private var editor: some View {
        if let draft = Binding($draft) {
            ScheduledWakeEditor(draft: draft, onCancel: { self.draft = nil }, onSave: saveDraft)
        }
    }

    private func wakeRow(_ wake: ScheduledWake) -> some View {
        let title = wake.time.displayText()
        return LabeledContent {
            HStack(spacing: 12) {
                HStack {
                    Button("편집…") { draft = ScheduledWakeDraft(editing: wake) }
                        .disabled(draft != nil)
                        .accessibilityLabel("\(title) 편집")
                    Button("삭제") { model.changeSettings { $0.scheduledWakes.removeAll { $0.id == wake.id } } }
                        .accessibilityLabel("\(title) 삭제")
                }
                SettingSwitch(title: title, isOn: Binding { wake.isEnabled } set: { isEnabled in
                    model.changeSettings { $0.scheduledWakes.changeElement(id: wake.id) { $0.isEnabled = isEnabled } }
                })
                .labelsHidden()
            }
        } label: {
            SettingLabel(title: title, caption: wake.weekdaysText())
        }
    }

    private func saveDraft() {
        guard let draft else { return }
        model.changeSettings { draft.save(to: &$0) }
        self.draft = nil
    }
}
