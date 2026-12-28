import AppKit
import NonstopCore

enum MenuBarIconRenderer {
    static let iconHeight: CGFloat = 21
    // 폭이 정수가 아니면 1배 화면에서 다시 확대되어 흐려짐
    static let imageSize = CGSize(width: (iconHeight * MobiusIcon.size.width / MobiusIcon.size.height).rounded(.up), height: iconHeight)

    static func templateImage(of icon: MobiusIcon) -> NSImage {
        let image = NSImage(size: imageSize)
        for displayScale in [1, 2] { image.addRepresentation(bitmap(of: icon, displayScale: displayScale)) }
        image.isTemplate = true
        return image
    }

    static func bitmap(of icon: MobiusIcon, displayScale: Int) -> NSBitmapImageRep {
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(imageSize.width) * displayScale, pixelsHigh: Int(imageSize.height) * displayScale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
        let iconScale = iconHeight / MobiusIcon.size.height
        context.scaleBy(x: CGFloat(displayScale), y: CGFloat(displayScale))
        context.translateBy(x: (imageSize.width - MobiusIcon.size.width * iconScale) / 2, y: imageSize.height)
        context.scaleBy(x: iconScale, y: -iconScale)
        icon.draw(in: context)
        bitmap.size = imageSize
        return bitmap
    }
}
