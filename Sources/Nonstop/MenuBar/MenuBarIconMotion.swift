import NonstopCore
import CoreGraphics
import Foundation

struct MenuBarIconMotion: Equatable {
    // 한 장마다 틈이 1pt쯤 움직임. 1배 화면의 한 픽셀이라 더 늘려도 달라 보이지 않음
    static let framesPerGapLoop = 64
    static let frameDuration = MobiusIcon.gapLoopDuration / Double(framesPerGapLoop)

    private(set) var isOn: Bool
    private(set) var onProgress: CGFloat
    private(set) var gapFrameIndex = 0

    init(isOn: Bool) {
        self.isOn = isOn
        onProgress = isOn ? 1 : 0
    }

    var isAtRest: Bool { !isOn && onProgress == 0 }
    var isLoopingWhileOn: Bool { isOn && onProgress == 1 }
    var gapPosition: CGFloat { CGFloat(gapFrameIndex) / CGFloat(Self.framesPerGapLoop) }

    mutating func startTransition(toOn: Bool) { isOn = toOn }

    mutating func advanceOneFrame() {
        let progressPerFrame = Self.frameDuration / MobiusIcon.onOffTransitionDuration
        onProgress = min(max(onProgress + (isOn ? progressPerFrame : -progressPerFrame), 0), 1)
        gapFrameIndex = isAtRest ? 0 : (gapFrameIndex + 1) % Self.framesPerGapLoop
    }
}
