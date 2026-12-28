import SwiftUI

struct ApprovalGuideCardView: View {
    let canPointAtRow: Bool
    let goBack: () -> Void
    let showRow: () -> Void

    var body: some View {
        HStack(spacing: 11) {
            Button(action: goBack) {
                Image(systemName: "chevron.left")
                    .fontWeight(.semibold)
                    .frame(width: 26, height: 26)
                    .background(.quaternary, in: .circle)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("뒤로")
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 26, height: 26).accessibilityHidden(true)
            Text("Nonstop을 켜십시오").fontWeight(.semibold)
            Spacer(minLength: 0)
            if !canPointAtRow { Button("목록에서 보기", action: showRow) }
        }
        .frame(height: 26)
        .padding(.vertical, 11)
        .padding(.horizontal, LayoutMetrics.inset)
        .frame(width: 408, alignment: .leading)
    }
}
