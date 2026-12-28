import SwiftUI

// T3 Code와 노크가 쓰는 Black Jade 테마의 초록. Assets.xcassets의 AccentColor와 같은 값
extension Color {
    static let accentGreen = Color(nsColor: .accentGreen)
    static let textOnAccentGreen = Color(nsColor: .textOnAccentGreen)
}

extension NSColor {
    static let accentGreen = NSColor(light: 0x2A7351, dark: 0x78B89B)
    static let textOnAccentGreen = NSColor(light: 0xFFFFFF, dark: 0x0C1410)

    private convenience init(light: Int, dark: Int) {
        self.init(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(rgb: dark) : NSColor(rgb: light) }
    }

    private convenience init(rgb: Int) {
        self.init(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }
}
