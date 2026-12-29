import AppKit
import SwiftUI
import Testing

// NONSTOP_SHOTS에 폴더를 주면 화면을 띄우지 않고 그린 그림을 저장함. 활성 창이 아니어서 켜진 스위치도 회색으로 그려짐
extension Trait where Self == ConditionTrait {
    static var savesPicturesOnly: Self { .enabled(if: ProcessInfo.processInfo.environment["NONSTOP_SHOTS"] != nil, "그림을 저장할 때만 돌림") }
}

@MainActor
func saveSnapshot(_ name: String, _ view: some View, size: CGSize? = nil) throws {
    guard ProcessInfo.processInfo.environment["NONSTOP_SHOTS"] != nil else { return }
    for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        host.frame.size = size ?? host.fittingSize
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: .now + 0.1)
        try saveBitmap("\(name)-\(suffix)", of: host)
    }
}

@MainActor
func saveBitmap(_ name: String, of view: NSView) throws {
    guard let folder = ProcessInfo.processInfo.environment["NONSTOP_SHOTS"], let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: image)
    try image.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: "\(name).png"))
}
