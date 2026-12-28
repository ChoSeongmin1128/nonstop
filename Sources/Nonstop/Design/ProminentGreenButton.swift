import SwiftUI

struct ProminentGreenButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        // 글자색은 버튼 밖에서 주면 시스템이 흰색으로 바꿈
        Button(action: action) { Text(title).foregroundStyle(Color.textOnAccentGreen) }
            .buttonStyle(.borderedProminent)
            .tint(.accentGreen)
    }
}
