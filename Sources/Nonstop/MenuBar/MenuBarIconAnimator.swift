import AppKit
import NonstopCore

@MainActor
final class MenuBarIconAnimator {
    struct IconState: Equatable, Sendable {
        var isOn = false
        var isAnimated = true
        var offStateStyle = OffStateIconStyle.slashed
    }

    private let showImage: (NSImage) -> Void
    private var iconState = IconState()
    private var motion = MenuBarIconMotion(isOn: false)
    private var gapLoopImages = [NSImage?](repeating: nil, count: MenuBarIconMotion.framesPerGapLoop)
    private var frameTimer: Timer?

    var isDisplayAsleep = false { didSet { startOrStopFrameTimer() } }
    var isFrameTimerRunning: Bool { frameTimer != nil }

    init(showImage: @escaping (NSImage) -> Void) {
        self.showImage = showImage
        showImage(currentImage())
    }

    func show(_ newState: IconState) {
        guard newState != iconState else { return }
        iconState = newState
        if iconState.isAnimated { motion.startTransition(toOn: iconState.isOn) } else { motion = MenuBarIconMotion(isOn: iconState.isOn) }
        showImage(currentImage())
        startOrStopFrameTimer()
    }

    func showNextFrame() {
        motion.advanceOneFrame()
        showImage(currentImage())
        startOrStopFrameTimer()
    }

    private func startOrStopFrameTimer() {
        let needsFrames = iconState.isAnimated && !motion.isAtRest && !isDisplayAsleep
        if !needsFrames {
            frameTimer?.invalidate()
            frameTimer = nil
        } else if frameTimer == nil {
            let timer = Timer(timeInterval: MenuBarIconMotion.frameDuration, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.showNextFrame() }
            }
            timer.tolerance = MenuBarIconMotion.frameDuration / 5
            RunLoop.main.add(timer, forMode: .common)
            frameTimer = timer
        }
    }

    private func currentImage() -> NSImage {
        let isGapVisible = iconState.isAnimated && !motion.isAtRest
        guard isGapVisible, motion.isLoopingWhileOn else { return image(gapPosition: isGapVisible ? motion.gapPosition : nil) }
        if let image = gapLoopImages[motion.gapFrameIndex] { return image }
        let image = image(gapPosition: motion.gapPosition)
        gapLoopImages[motion.gapFrameIndex] = image
        return image
    }

    private func image(gapPosition: CGFloat?) -> NSImage {
        MenuBarIconRenderer.templateImage(of: MobiusIcon(onProgress: motion.onProgress, gapPosition: gapPosition, offStateStyle: iconState.offStateStyle))
    }
}
