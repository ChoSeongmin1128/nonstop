import SwiftUI

struct SettingEditorRow<Fields: View>: View {
    let confirmTitle: String
    let canConfirm: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder let fields: Fields

    var body: some View {
        LabeledContent {
            HStack {
                Button("취소", action: onCancel).keyboardShortcut(.cancelAction)
                Button(confirmTitle, action: onConfirm).keyboardShortcut(.defaultAction).disabled(!canConfirm)
            }
            .fixedSize()
        } label: {
            fields
        }
        .onSubmit { if canConfirm { onConfirm() } }
        .onExitCommand(perform: onCancel)
    }
}
