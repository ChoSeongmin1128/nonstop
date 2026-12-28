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
        let frames = Int((MobiusIcon.onOffTransitionDuration / MenuBarIconMotion.frameDuration).rounded(.up))
        #expect(!motion(isOn: true, startingFrom: false, frames: frames - 1).isLoopingWhileOn)
        #expect(motion(isOn: true, startingFrom: false, frames: frames).isLoopingWhileOn)
        #expect(!motion(isOn: false, startingFrom: true, frames: frames - 1).isAtRest)
        #expect(motion(isOn: false, startingFrom: true, frames: frames).isAtRest)
    }

    @Test func frameTimerRunsOnlyWhileTheIconMovesAndDisplayIsAwake() {
        let animator = MenuBarIconAnimator { _ in }
        #expect(!animator.isFrameTimerRunning)
        animator.show(.init(isOn: true))
        #expect(animator.isFrameTimerRunning)
        animator.isDisplayAsleep = true
        #expect(!animator.isFrameTimerRunning)
        animator.isDisplayAsleep = false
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
        let animator = MenuBarIconAnimator { images.append($0) }
        animator.show(.init(isOn: true, isAnimated: false))
        animator.show(.init(isOn: true))
        let framesPerLoop = MenuBarIconMotion.framesPerGapLoop
        for _ in 0..<(2 * framesPerLoop) { animator.showNextFrame() }
        #expect(images[images.count - 1] === images[images.count - 1 - framesPerLoop])
        #expect(Set(images.suffix(framesPerLoop).map(ObjectIdentifier.init)).count == framesPerLoop)
        animator.show(.init(isOn: false, isAnimated: false))
    }

    @Test func iconSnapshots() throws {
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
