import CoreGraphics
import Foundation

public struct MobiusIcon: Sendable {
    public static let size = CGSize(width: 22, height: 18)
    public static let gapLoopDuration: TimeInterval = 4.8
    public static let onOffTransitionDuration: TimeInterval = 0.45
    public static let unbrokenBandWidth: CGFloat = 2.4
    public static var unbrokenBand: [CGPoint] { MobiusPath.points(in: 0...1) }

    struct Stroke: Sendable {
        var points: [CGPoint]
        var width: CGFloat
        var opacity: CGFloat = 1
    }

    let band: Stroke
    let bandOverCrossing: Stroke
    let clearedAroundBandOverCrossing: Stroke
    let gapDimmings: [Stroke]
    let dimsBandOverCrossing: Bool
    let slash: Stroke?
    let clearedAroundSlash: Stroke?
    let opacity: CGFloat

    // onProgress는 꺼짐 0, 켜짐 1. gapPosition은 띠 한 바퀴를 1로 본 흐린 틈의 위치이고 nil이면 틈을 그리지 않음
    public init(onProgress: CGFloat, gapPosition: CGFloat?, offStateStyle: OffStateIconStyle) {
        let easedProgress = smoothStep(onProgress)
        let bandWidth = interpolate(1.55, 2.4, easedProgress)
        let gap = gapPosition.flatMap { MobiusGap(position: $0, easedOnProgress: easedProgress) }

        band = Stroke(points: MobiusPath.points(in: 0...1), width: bandWidth)
        bandOverCrossing = Stroke(points: MobiusPath.points(in: -0.12...0.12), width: bandWidth)
        clearedAroundBandOverCrossing = Stroke(points: MobiusPath.points(in: -0.0612...0.0612), width: bandWidth + 1.9)
        gapDimmings = gap?.dimmings.map { Stroke(points: MobiusPath.points(in: $0.range), width: bandWidth + 1, opacity: $0.removedFraction) } ?? []
        dimsBandOverCrossing = gap?.isNearerToBandOverCrossing ?? false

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
        paint([band], in: context)
        erase(gapDimmings, lineCap: .round, in: context)
        replaceCrossingWithBandOver(in: context)
        if let slash, let clearedAroundSlash {
            erase([clearedAroundSlash], lineCap: .round, in: context)
            paint([slash], in: context)
        }
        context.endTransparencyLayer()
    }

    // 교차점만 비우고 위로 지나는 띠를 더함. 더하는 만큼만 비우므로 이어지는 자리에 금이 생기지 않음
    private func replaceCrossingWithBandOver(in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setLineWidth(clearedAroundBandOverCrossing.width)
        context.setLineCap(.butt)
        context.addLines(between: clearedAroundBandOverCrossing.points)
        context.replacePathWithStrokedPath()
        context.clip()
        context.setBlendMode(.clear)
        context.fill(CGRect(origin: .zero, size: Self.size))
        context.setBlendMode(.plusLighter)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        paint([bandOverCrossing], in: context)
        if dimsBandOverCrossing { erase(gapDimmings, lineCap: .round, in: context) }
        context.endTransparencyLayer()
    }

    private func paint(_ strokes: [Stroke], in context: CGContext) { stroke(strokes, lineCap: .round, blendMode: .normal, in: context) }
    private func erase(_ strokes: [Stroke], lineCap: CGLineCap, in context: CGContext) { stroke(strokes, lineCap: lineCap, blendMode: .destinationOut, in: context) }

    private func stroke(_ strokes: [Stroke], lineCap: CGLineCap, blendMode: CGBlendMode, in context: CGContext) {
        context.saveGState()
        defer { context.restoreGState() }
        context.setBlendMode(blendMode)
        context.setLineCap(lineCap)
        for stroke in strokes {
            context.setAlpha(stroke.opacity)
            context.setLineWidth(stroke.width)
            context.addLines(between: stroke.points)
            context.strokePath()
        }
    }
}
