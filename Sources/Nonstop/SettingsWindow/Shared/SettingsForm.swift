import SwiftUI

struct SettingsForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ContentHeightLayout(maximumHeight: SettingsFormMetrics.maximumHeight) {
            Form { content }
                .formStyle(.grouped)
                .scrollBounceBehavior(.basedOnSize)
        }
    }
}

// 제네릭 형식에는 저장되는 static 값을 둘 수 없어 따로 둠
enum SettingsFormMetrics {
    static let maximumHeight: CGFloat = 560
}
