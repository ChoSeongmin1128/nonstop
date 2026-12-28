import CoreGraphics
import Foundation

public struct MobiusIcon: Sendable {
    public static let size = CGSize(width: 22, height: 18)
    public static let gapLoopDuration: TimeInterval = 3.2
    public static let onOffTransitionDuration: TimeInterval = 0.45
    public static let unbrokenBandWidth: CGFloat = 2.4
    public static var unbrokenBand: [CGPoint] { MobiusPath.points(in: 0...1) }

    struct Stroke: Sendable {
        var points: [CGPoint]
        var width: CGFloat
    }

    let bandBelowCrossing: [Stroke]
    let bandOverCrossing: [Stroke]
    let clearedAroundBandOverCrossing: [Stroke]
    let slash: Stroke?
    let clearedAroundSlash: Stroke?
    let opacity: CGFloat

    // onProgress는 꺼짐 0, 켜짐 1. gapPosition은 띠 한 바퀴를 1로 본 틈의 위치이고 nil이면 틈을 그리지 않음
    public init(onProgress: CGFloat, gapPosition: CGFloat?, offStateStyle: OffStateIconStyle) {
        let easedProgress = smoothStep(onProgress)
        let bandWidth = interpolate(1.55, 2.4, easedProgress)
        let gap = gapPosition.flatMap { MobiusGap(position: $0, easedOnProgress: easedProgress) }

        let overCrossing: CGFloat = 0.085, clearedCrossing: CGFloat = 0.0612
        func strokes(from start: CGFloat, to end: CGFloat, width: CGFloat) -> [Stroke] {
            (gap?.rangesOutsideGap(from: start, to: end) ?? [start...end]).map { Stroke(points: MobiusPath.points(in: $0), width: width) }
        }
        bandBelowCrossing = strokes(from: overCrossing, to: 1 - overCrossing, width: bandWidth)
        bandOverCrossing = strokes(from: -overCrossing, to: overCrossing, width: bandWidth)
        clearedAroundBandOverCrossing = strokes(from: -clearedCrossing, to: clearedCrossing, width: bandWidth + 1.9)

        opacity = offStateStyle == .dimmed ? interpolate(0.36, 1, easedProgress) : 1

        let slashLength = 1 - smoothStep(onProgress * 1.6)
        if offStateStyle == .slashed, slashLength > 0.02 {
            let line = [CGPoint(x: 4, y: 15.6), CGPoint(x: 4 + 14 * slashLength, y: 15.6 - 13.2 * slashLength)]
            slash = Stroke(points: line, width: 1.55)
            clearedAroundSlash = Stroke(points: line, width: 4.4)
        } else {
            slash = nil
            clearedAroundSlash = nil
        }
    }

    // 원점이 왼쪽 위인 좌표계에 그림
    public func draw(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setAlpha(opacity)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setLineJoin(.round)
        paint(bandBelowCrossing, in: context)
        erase(clearedAroundBandOverCrossing, lineCap: .butt, in: context)
        paint(bandOverCrossing, in: context)
        if let slash, let clearedAroundSlash {
            erase([clearedAroundSlash], lineCap: .round, in: context)
            paint([slash], in: context)
        }
        context.endTransparencyLayer()
    }

    private func paint(_ strokes: [Stroke], in context: CGContext) { stroke(strokes, lineCap: .round, blendMode: .normal, in: context) }
    private func erase(_ strokes: [Stroke], lineCap: CGLineCap, in context: CGContext) { stroke(strokes, lineCap: lineCap, blendMode: .destinationOut, in: context) }

    private func stroke(_ strokes: [Stroke], lineCap: CGLineCap, blendMode: CGBlendMode, in context: CGContext) {
        context.setBlendMode(blendMode)
        context.setLineCap(lineCap)
        for stroke in strokes {
            context.setLineWidth(stroke.width)
            context.addLines(between: stroke.points)
            context.strokePath()
        }
    }
}
