import SwiftUI

struct ErrorMessageRow: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill").accessibilityLabel("오류")
            Text(message).lineLimit(3)
            Spacer(minLength: 0)
            Button(action: dismiss) { Image(systemName: "xmark").frame(width: 20, height: 20).contentShape(.rect) }
                .buttonStyle(.borderless)
                .accessibilityLabel("닫기")
        }
        .font(.callout)
        .padding(EdgeInsets(top: 0, leading: LayoutMetrics.inset, bottom: 11, trailing: LayoutMetrics.inset))
    }
}
