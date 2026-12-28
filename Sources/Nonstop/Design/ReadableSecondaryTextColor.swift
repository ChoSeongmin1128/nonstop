import SwiftUI

extension Color {
    // 시스템의 보조 글자색은 라이트에서 대비가 4.5:1에 못 미침
    static let readableSecondaryText = Color.primary.opacity(0.75)
}
