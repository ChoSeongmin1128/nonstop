import CoreGraphics

enum BuiltInDisplay {
    // 덮으면 목록에서 빠지거나 macOS가 밝기를 0으로 낮춤
    static var litDisplay: CGDirectDisplayID? { OnlineDisplays.all().first { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsAsleep($0) == 0 } }

    static func level(of display: CGDirectDisplayID) -> Float? {
        var level: Float = 0
        guard PrivateFrameworkFunction.canChangeBrightness?(display) == true, PrivateFrameworkFunction.getBrightness?(display, &level) == 0 else { return nil }
        return level
    }

    static func setLevel(_ level: Float, of display: CGDirectDisplayID) { _ = PrivateFrameworkFunction.setBrightness?(display, level) }
}

enum OnlineDisplays {
    // 모니터 없이 덮으면 macOS가 자리만 채우는 화면을 하나 만들고, 제조사와 모델에 이 글자를 적음(27.3.1에서 확인)
    static let placeholderVendorNumber = fourCharacterCode("unkn")
    static let placeholderModelNumber = fourCharacterCode("virt")

    static var hasExternalDisplay: Bool {
        all().contains { isExternal(isBuiltIn: CGDisplayIsBuiltin($0) != 0, vendorNumber: CGDisplayVendorNumber($0), modelNumber: CGDisplayModelNumber($0)) }
    }

    static func isExternal(isBuiltIn: Bool, vendorNumber: UInt32, modelNumber: UInt32) -> Bool {
        !isBuiltIn && !(vendorNumber == placeholderVendorNumber && modelNumber == placeholderModelNumber)
    }

    // 0은 앱이 검게 한 것이고 1이 평소임
    static func maximumGamma(of display: CGDirectDisplayID) -> Float? {
        let capacity = CGDisplayGammaTableCapacity(display)
        var red = [CGGammaValue](repeating: 0, count: Int(capacity)), green = red, blue = red, count: UInt32 = 0
        guard CGGetDisplayTransferByTable(display, capacity, &red, &green, &blue, &count) == .success else { return nil }
        return (red + green + blue).max()
    }

    private static func fourCharacterCode(_ text: String) -> UInt32 { text.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    static func all() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &displays, &count)
        return Array(displays.prefix(Int(count)))
    }
}
