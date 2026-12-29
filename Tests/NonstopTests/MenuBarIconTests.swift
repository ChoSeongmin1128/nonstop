import AppKit
import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct MenuBarIconTests {
    private func motion(isOn: Bool, startingFrom startsOn: Bool, frames: Int) -> MenuBarIconMotion {
        var motion = MenuBarIconMotion(isOn: startsOn)
        motion.startTransition(toOn: isOn)
        for _ in 0..<frames { motion.advanceOneFrame() }
        return motion
    }

    @Test func gapReturnsToItsStartAfterOneLoop() {
        let start = MenuBarIconMotion(isOn: true)
        #expect(motion(isOn: true, startingFrom: true, frames: MenuBarIconMotion.framesPerGapLoop) == start)
        #expect(motion(isOn: true, startingFrom: true, frames: MenuBarIconMotion.framesPerGapLoop / 2).gapPosition == 0.5)
    }

    @Test func turningOnAndOffTakesTheTransitionDuration() {
        let frames = Int((MobiusIcon.onOffTransitionDuration / MenuBarIconMotion.frameDuration - 0.001).rounded(.up))
        #expect(!motion(isOn: true, startingFrom: false, frames: frames - 1).isLoopingWhileOn)
        #expect(motion(isOn: true, startingFrom: false, frames: frames).isLoopingWhileOn)
        #expect(!motion(isOn: false, startingFrom: true, frames: frames - 1).isAtRest)
        #expect(motion(isOn: false, startingFrom: true, frames: frames).isAtRest)
    }

    @Test func frameTimerRunsOnlyWhileTheIconMovesAndDisplayIsAwake() {
        let animator = MenuBarIconAnimator { _, _ in }
        #expect(!animator.isFrameTimerRunning)
        animator.show(.init(isOn: true))
        #expect(animator.isFrameTimerRunning)
        animator.isIconHidden = true
        #expect(!animator.isFrameTimerRunning)
        animator.isIconHidden = false
        #expect(animator.isFrameTimerRunning)
        for _ in 0..<20 { animator.showNextFrame() }
        animator.show(.init(isOn: false))
        #expect(animator.isFrameTimerRunning)
        for _ in 0..<20 { animator.showNextFrame() }
        #expect(!animator.isFrameTimerRunning)
        animator.show(.init(isOn: true, isAnimated: false))
        #expect(!animator.isFrameTimerRunning)
    }

    @Test func gapLoopImagesAreReused() {
        var images: [NSImage] = []
        let animator = MenuBarIconAnimator { image, _ in images.append(image) }
        animator.show(.init(isOn: true, isAnimated: false))
        animator.show(.init(isOn: true))
        let framesPerLoop = MenuBarIconMotion.framesPerGapLoop
        for _ in 0..<(2 * framesPerLoop) { animator.showNextFrame() }
        #expect(images[images.count - 1] === images[images.count - 1 - framesPerLoop])
        #expect(Set(images.suffix(framesPerLoop).map(ObjectIdentifier.init)).count == framesPerLoop)
        animator.show(.init(isOn: false, isAnimated: false))
    }

    @Test(arguments: [(NSAppearance.Name.darkAqua, 255), (.aqua, 0)])
    func movingIconFollowsTheMenuBarColorAndLeavesClicksToTheButton(appearance: NSAppearance.Name, brightness: Int) throws {
        let view = MenuBarMovingIconView(frame: CGRect(origin: .zero, size: CGSize(width: 40, height: 24)))
        view.appearance = NSAppearance(named: appearance)
        view.show(MenuBarIconRenderer.templateImage(of: MobiusIcon(onProgress: 1, gapPosition: 0.3, offStateStyle: .slashed)))
        let iconLayer = try #require(view.layer?.sublayers?.first)
        let bitmap = NSBitmapImageRep(cgImage: iconLayer.contents as! CGImage)
        let opaquePixels = (0..<bitmap.pixelsWide).flatMap { x in (0..<bitmap.pixelsHigh).compactMap { y in bitmap.colorAt(x: x, y: y) } }.filter { $0.alphaComponent > 0.8 }
        #expect(!opaquePixels.isEmpty)
        #expect(opaquePixels.allSatisfy { Int(($0.redComponent * 255).rounded()) == brightness })
        #expect(view.hitTest(CGPoint(x: 20, y: 12)) == nil)
        view.show(nil)
        #expect(iconLayer.contents == nil)
    }

    @Test func gapDimsTheBandWithoutChangingItsShape() {
        func opacities(gapPosition: CGFloat?) -> [CGFloat] {
            let bitmap = MenuBarIconRenderer.bitmap(of: MobiusIcon(onProgress: 1, gapPosition: gapPosition, offStateStyle: .slashed), displayScale: 2)
            return (0..<bitmap.pixelsWide).flatMap { x in (0..<bitmap.pixelsHigh).map { y in bitmap.colorAt(x: x, y: y)!.alphaComponent } }
        }
        let still = opacities(gapPosition: nil)
        for frame in 0..<MenuBarIconMotion.framesPerGapLoop {
            let moving = opacities(gapPosition: CGFloat(frame) / CGFloat(MenuBarIconMotion.framesPerGapLoop))
            #expect(zip(still, moving).allSatisfy { still, moving in moving > still * 0.25 - 0.02 && moving < still + 0.02 }, "\(frame)번째 장")
            #expect(zip(still, moving).contains { still, moving in still > 0.98 && moving < 0.35 }, "\(frame)번째 장")
        }
    }

    @Test(.savesPicturesOnly) func iconSnapshots() throws {
        guard let folder = ProcessInfo.processInfo.environment["NONSTOP_SHOTS"] else { return }
        let onIcons = [0.1, 0.3, 0.5, 0.75].map { ("on-\(Int($0 * 100))", MobiusIcon(onProgress: 1, gapPosition: $0, offStateStyle: .slashed)) }
        let icons = onIcons + [
            ("on-still", MobiusIcon(onProgress: 1, gapPosition: nil, offStateStyle: .slashed)),
            ("off-slashed", MobiusIcon(onProgress: 0, gapPosition: nil, offStateStyle: .slashed)),
            ("off-dimmed", MobiusIcon(onProgress: 0, gapPosition: nil, offStateStyle: .dimmed)),
        ]
        for (name, icon) in icons {
            for displayScale in [1, 2] {
                let bitmap = MenuBarIconRenderer.bitmap(of: icon, displayScale: displayScale)
                try bitmap.representation(using: .png, properties: [:])?.write(to: URL(filePath: folder).appending(path: "icon-\(name)@\(displayScale)x.png"))
            }
        }
        try saveSnapshot("icon-in-menu-bar", HStack(spacing: 12) {
            ForEach(icons, id: \.0) { Image(nsImage: MenuBarIconRenderer.templateImage(of: $0.1)) }
        }.frame(height: 30).padding(.horizontal))
    }
}
