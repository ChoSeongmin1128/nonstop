import AppKit
import SwiftUI

struct SettingLabel: View {
    let title: String
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
            if let caption { SettingCaption(text: caption) }
        }
        // 설명이 있어 두 줄이 되어도 오른쪽 컨트롤을 세로 가운데에 맞춤
        .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + Self.baselineBelowLineCenter }
    }

    nonisolated private static let baselineBelowLineCenter: CGFloat = {
        let bodyFont = NSFont.preferredFont(forTextStyle: .body)
        return (bodyFont.ascender + bodyFont.descender) / 2
    }()
}
