import SwiftUI

struct SettingCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Color.readableSecondaryText)
    }
}
