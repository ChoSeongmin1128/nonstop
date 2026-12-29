import SwiftUI

struct ApprovalRequestSection: View {
    let openSystemSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("백그라운드 활동 허용").font(.headline)
            Text("덮개를 닫아도 켜 두려면 한 번 허용해야 합니다.").font(.callout)
            ProminentGreenButton(title: String(localized: "시스템 설정 열기"), action: openSystemSettings)
                .keyboardShortcut(.defaultAction)
                .padding(.top, 7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LayoutMetrics.inset)
    }
}
