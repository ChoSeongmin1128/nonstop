import CoreGraphics

// 띠 한 바퀴의 위치를 0부터 1까지로 나타냄. 0과 0.5가 가운데 교차점
enum MobiusPath {
    static func point(at position: CGFloat) -> CGPoint {
        evenlySpacedPoints[Int((fractionalPart(position) * CGFloat(evenlySpacedPoints.count)).rounded()) % evenlySpacedPoints.count]
    }

    static func points(in range: ClosedRange<CGFloat>) -> [CGPoint] {
        let length = range.upperBound - range.lowerBound
        let segmentCount = max(2, Int((length * 150).rounded(.up)))
        return (0...segmentCount).map { point(at: range.lowerBound + length * CGFloat($0) / CGFloat(segmentCount)) }
    }

    private static let evenlySpacedPoints = resampledByLength(outline, count: 400)

    private static let outline: [CGPoint] = {
        let center = CGPoint(x: 11, y: 9), radius: CGFloat = 3.9, loopOffset: CGFloat = 5.5
        let tangent = radius * CGFloat(0.5).squareRoot()
        let leftLoop = CGPoint(x: center.x - loopOffset, y: center.y), rightLoop = CGPoint(x: center.x + loopOffset, y: center.y)
        return line(from: center, to: CGPoint(x: leftLoop.x + tangent, y: center.y - tangent))
            + arc(around: leftLoop, radius: radius, from: -.pi / 4, to: -.pi * 7 / 4)
            + line(from: CGPoint(x: leftLoop.x + tangent, y: center.y + tangent), to: center)
            + line(from: center, to: CGPoint(x: rightLoop.x - tangent, y: center.y - tangent))
            + arc(around: rightLoop, radius: radius, from: -.pi * 3 / 4, to: .pi * 3 / 4)
            + line(from: CGPoint(x: rightLoop.x - tangent, y: center.y + tangent), to: center)
            + [center]
    }()

    private static func line(from start: CGPoint, to end: CGPoint) -> [CGPoint] {
        (0..<40).map { interpolate(start, end, CGFloat($0) / 40) }
    }

    private static func arc(around center: CGPoint, radius: CGFloat, from startAngle: CGFloat, to endAngle: CGFloat) -> [CGPoint] {
        (0..<120).map {
            let angle = interpolate(startAngle, endAngle, CGFloat($0) / 120)
            return CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
        }
    }

    private static func resampledByLength(_ points: [CGPoint], count: Int) -> [CGPoint] {
        var lengthsFromStart: [CGFloat] = [0]
        for (previous, next) in zip(points, points.dropFirst()) {
            lengthsFromStart.append(lengthsFromStart.last! + hypot(next.x - previous.x, next.y - previous.y))
        }
        var segment = 0
        return (0..<count).map { index in
            let target = lengthsFromStart.last! * CGFloat(index) / CGFloat(count)
            while lengthsFromStart[segment + 1] < target { segment += 1 }
            let segmentLength = lengthsFromStart[segment + 1] - lengthsFromStart[segment]
            let fraction = segmentLength > 0 ? (target - lengthsFromStart[segment]) / segmentLength : 0
            return interpolate(points[segment], points[segment + 1], fraction)
        }
    }
}
