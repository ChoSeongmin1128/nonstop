import AppKit
import SwiftUI

// NONSTOP_SHOTS에 폴더를 주면 화면을 띄우지 않고 그린 그림을 저장함. 활성 창이 아니어서 켜진 스위치도 회색으로 그려짐
@MainActor
func saveSnapshot(_ name: String, _ view: some View, size: CGSize? = nil) throws {
    guard let folder = ProcessInfo.processInfo.environment["NONSTOP_SHOTS"] else { return }
    for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        host.frame.size = size ?? host.fittingSize
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: .now + 0.1)
        guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
        host.cacheDisplay(in: host.bounds, to: image)
        try image.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: "\(name)-\(suffix).png"))
    }
}
