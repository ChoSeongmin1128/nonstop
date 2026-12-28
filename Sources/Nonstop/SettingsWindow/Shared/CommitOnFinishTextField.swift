import SwiftUI

// 입력을 마칠 때(Return, 포커스 이동, 화면 닫힘) 한 번만 넘기고, 받아들여지지 않은 글자는 원래 값으로 되돌림
struct CommitOnFinishTextField: View {
    let title: String
    let savedText: String
    var alignment = TextAlignment.leading
    var isFocusedOnAppear = false
    let onFinish: (String) -> Void

    @State private var editedText = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(title, text: $editedText)
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(alignment)
            .focused($isFocused)
            .onChange(of: savedText, initial: true) { editedText = savedText }
            .onChange(of: isFocused) { if !isFocused { finishEditing() } }
            .onSubmit(finishEditing)
            .onAppear { if isFocusedOnAppear { isFocused = true } }
            .onDisappear(perform: finishEditing)
    }

    private func finishEditing() {
        guard editedText != savedText else { return }
        onFinish(editedText)
        editedText = savedText
    }
}
