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
    static func all() -> [CGDirectDisplayID] {
        var count: UInt32 = 0
        CGGetOnlineDisplayList(0, nil, &count)
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetOnlineDisplayList(count, &displays, &count)
        return Array(displays.prefix(Int(count)))
    }
}
