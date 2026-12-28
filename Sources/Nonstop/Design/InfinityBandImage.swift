import AppKit
import NonstopCore

extension NSImage {
    // 메뉴 막대 아이콘과 같은 띠를 틈 없이 이어 그린 모양
    @MainActor static let infinityBand: NSImage = {
        let image = NSImage(size: MobiusIcon.size, flipped: true) { _ in
            let band = NSBezierPath()
            MobiusIcon.unbrokenBand.enumerated().forEach { index, point in index == 0 ? band.move(to: point) : band.line(to: point) }
            band.close()
            band.lineWidth = MobiusIcon.unbrokenBandWidth
            band.lineJoinStyle = .round
            band.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
