import SwiftUI

struct WiFiNetworkNameEditor: View {
    @Bindable var entry: WiFiNetworkNameEntry
    let isAlreadyAdded: Bool
    let onAdd: (String) -> Void

    @FocusState private var isNameFieldFocused: Bool

    var body: some View {
        SettingEditorRow(confirmTitle: String(localized: "추가"), canConfirm: !entry.networkName.isEmpty && !isAlreadyAdded, onCancel: entry.finishEditing) {
            onAdd(entry.networkName)
        } fields: {
            VStack(alignment: .leading, spacing: 3) {
                TextField("네트워크 이름", text: $entry.typedText, prompt: Text("네트워크 이름"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
                    .focused($isNameFieldFocused)
                    .onAppear { isNameFieldFocused = true }
                if isAlreadyAdded { SettingCaption(text: String(localized: "이미 추가됨")) }
            }
        }
    }
}
