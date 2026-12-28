import SwiftUI

struct TypedEndField: View {
    let title: String
    let shownText: String
    let minimumWidth: CGFloat
    let readEndDate: (String) -> Date?
    let onType: (Date?) -> Void
    let onFinish: (Date) -> Void
    let onStep: (Int) -> Void

    @State private var typedText: String?
    @FocusState private var isFocused: Bool

    var body: some View {
        // 보이지 않는 글자로 폭을 정해 긴 값도 잘리지 않음
        Text(typedText ?? shownText)
            .hidden()
            .accessibilityHidden(true)
            .padding(.horizontal, 2)
            .frame(minWidth: minimumWidth)
            .overlay {
                TextField(title, text: editedText)
                    .labelsHidden()
                    .textFieldStyle(.plain)
                    .multilineTextAlignment(.center)
                    .focused($isFocused)
                    .onSubmit {
                        finishTyping()
                        selectAllText()
                    }
                    .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                        finishTyping()
                        onStep(press.key == .upArrow ? 1 : -1)
                        return .handled
                    }
            }
            .lineLimit(1)
            .fixedSize()
            .monospacedDigit()
            .padding(.horizontal, 7)
            .frame(height: 26)
            .background(.quinary, in: .rect(cornerRadius: 7))
            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(isFocused ? AnyShapeStyle(Color.accentGreen) : AnyShapeStyle(.quaternary), lineWidth: isFocused ? 2 : 1) }
            .contentShape(.rect)
            .onTapGesture { isFocused = true }
            .onChange(of: isFocused) { isFocused ? selectAllText() : finishTyping() }
            .onDisappear(perform: finishTyping)
    }

    private var editedText: Binding<String> {
        Binding { typedText ?? shownText } set: { newText in
            guard newText != typedText ?? shownText else { return }
            typedText = newText
            onType(readEndDate(newText))
        }
    }

    private func finishTyping() {
        guard let typedText else { return }
        self.typedText = nil
        onType(nil)
        if let endDate = readEndDate(typedText) { onFinish(endDate) }
    }

    private func selectAllText() {
        DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
    }
}
