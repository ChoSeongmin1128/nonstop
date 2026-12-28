import CoreGraphics

struct MobiusGap {
    let center: CGFloat
    let length: CGFloat

    init?(position: CGFloat, easedOnProgress: CGFloat) {
        guard easedOnProgress > 0.3 else { return nil }
        center = fractionalPart(Self.speedingThroughCrossing(position))
        length = 0.15 * smoothStep((easedOnProgress - 0.3) / 0.7)
    }

    // 틈이 교차점에 머물면 띠가 S로 보이므로 그 근처를 빨리 지나감
    private static func speedingThroughCrossing(_ position: CGFloat) -> CGFloat { position + 0.04 * sin(4 * .pi * position) }

    func rangesOutsideGap(from start: CGFloat, to end: CGFloat) -> [ClosedRange<CGFloat>] {
        var ranges = [start...end]
        for lap in -1...1 {
            let gapStart = center + CGFloat(lap) - length / 2, gapEnd = gapStart + length
            ranges = ranges.flatMap { range -> [ClosedRange<CGFloat>] in
                guard gapStart < range.upperBound, gapEnd > range.lowerBound else { return [range] }
                return [
                    range.lowerBound...max(range.lowerBound, gapStart),
                    min(range.upperBound, gapEnd)...range.upperBound,
                ]
            }
        }
        // 짧게 남은 조각은 둥근 끝 때문에 점으로 보임
        return ranges.filter { $0.upperBound - $0.lowerBound > 0.03 }
    }
}
