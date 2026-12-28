import NonstopCore
import SwiftUI

struct DurationsTab: View {
    let model: AppModel
    @State var draft: PanelDurationDraft?

    var body: some View {
        SettingsForm {
            Section {
                ForEach(model.settings.panelDurations, id: \.self, content: durationRow)
                if let draft = Binding($draft) {
                    PanelDurationEditor(draft: draft, existingDurations: model.settings.panelDurations, onCancel: { self.draft = nil }, onAdd: addDuration)
                }
            } header: {
                Text("패널에 표시")
            } footer: {
                HStack {
                    Button("시간 추가…") { draft = .length(HoursAndMinutesDraft()) }
                    Button("종료 시간 추가…") { draft = .endTime(ClockTime(timeOfDayIn: .now)) }
                }
                .disabled(draft != nil)
            }
        }
    }

    private func durationRow(_ duration: KeepAwakeDuration) -> some View {
        LabeledContent {
            if duration.isRemovableFromPanel {
                Button("삭제") { model.changeSettings { $0.removePanelDuration(duration) } }
                    .accessibilityLabel("\(duration.title()) 삭제")
            }
        } label: {
            SettingLabel(title: duration.title(), caption: duration.panelCaption)
        }
    }

    private func addDuration(_ duration: KeepAwakeDuration) {
        model.changeSettings { $0.addPanelDuration(duration) }
        draft = nil
    }
}
