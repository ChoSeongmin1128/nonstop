import AppKit

// 버튼의 그림을 바꾸면 버튼 전체를 다시 그려 CPU를 9%쯤 쓰므로, 움직이는 동안에는 레이어의 내용만 바꿈(0.5%)
@MainActor
final class MenuBarMovingIconView: NSView {
    private let iconLayer = CALayer()
    private let tintedImages = NSMapTable<NSImage, CGImage>.weakToStrongObjects()
    private var templateImage: NSImage?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(iconLayer)
    }

    // 버튼의 폭은 그림을 넣은 뒤에 정해지므로 처음 크기를 믿지 않고 따라가게 함
    func cover(_ button: NSView) {
        translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(self)
        NSLayoutConstraint.activate([
            leadingAnchor.constraint(equalTo: button.leadingAnchor), trailingAnchor.constraint(equalTo: button.trailingAnchor),
            topAnchor.constraint(equalTo: button.topAnchor), bottomAnchor.constraint(equalTo: button.bottomAnchor),
        ])
    }

    @available(*, unavailable) required init?(coder: NSCoder) { nil }

    // 누르기와 손쉬운 사용은 아래의 버튼이 받음
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func isAccessibilityElement() -> Bool { false }

    override func viewDidChangeEffectiveAppearance() { redrawInNewLook() }
    override func viewDidChangeBackingProperties() { redrawInNewLook() }
    override func layout() {
        super.layout()
        showCurrentImage()
    }

    // nil이면 버튼이 그리게 하고 아무것도 보이지 않음
    func show(_ templateImage: NSImage?) {
        self.templateImage = templateImage
        showCurrentImage()
    }

    private func redrawInNewLook() {
        tintedImages.removeAllObjects()
        showCurrentImage()
    }

    private func showCurrentImage() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let templateImage else { return iconLayer.contents = nil }
        let size = templateImage.size
        iconLayer.frame = CGRect(x: ((bounds.width - size.width) / 2).rounded(), y: ((bounds.height - size.height) / 2).rounded(), width: size.width, height: size.height)
        iconLayer.contentsScale = displayScale
        iconLayer.contents = tintedImage(templateImage)
    }

    private var displayScale: CGFloat { window?.backingScaleFactor ?? 2 }

    private var iconColor: CGColor {
        var color = CGColor.black
        effectiveAppearance.performAsCurrentDrawingAppearance { color = NSColor.labelColor.cgColor }
        return color
    }

    private func tintedImage(_ templateImage: NSImage) -> CGImage? {
        if let image = tintedImages.object(forKey: templateImage) { return image }
        let pixelsWide = Int(templateImage.size.width * displayScale)
        let bitmaps = templateImage.representations.compactMap { $0 as? NSBitmapImageRep }
        guard let shape = (bitmaps.first { $0.pixelsWide == pixelsWide } ?? bitmaps.last)?.cgImage,
              let context = CGContext(data: nil, width: shape.width, height: shape.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let area = CGRect(x: 0, y: 0, width: shape.width, height: shape.height)
        context.draw(shape, in: area)
        context.setBlendMode(.sourceIn)
        context.setFillColor(iconColor)
        context.fill(area)
        guard let image = context.makeImage() else { return nil }
        tintedImages.setObject(image, forKey: templateImage)
        return image
    }
}
