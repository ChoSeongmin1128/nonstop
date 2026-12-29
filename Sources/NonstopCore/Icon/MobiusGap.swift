import CoreGraphics

// 띠를 따라 흐르는 흐린 부분. 띠를 잘라 내지 않고 밝기만 낮춤
struct MobiusGap {
    private static let dimmestOpacity: CGFloat = 0.28
    private static let numberOfDimmings = 12

    private let center: CGFloat
    private let dimmestOpacity: CGFloat

    init?(position: CGFloat, easedOnProgress: CGFloat) {
        guard easedOnProgress > 0.3 else { return nil }
        center = fractionalPart(Self.speedingThroughCrossing(position))
        dimmestOpacity = interpolate(1, Self.dimmestOpacity, smoothStep((easedOnProgress - 0.3) / 0.7))
    }

    // 흐린 부분이 교차점에 머물면 끊긴 곳이 잘 보이지 않으므로 그 근처를 빨리 지나감
    private static func speedingThroughCrossing(_ position: CGFloat) -> CGFloat { position + 0.04 * sin(4 * .pi * position) }

    // 위로 지나는 띠는 0에서, 아래로 지나는 띠는 0.5에서 교차함
    var isNearerToBandOverCrossing: Bool { abs(center - 0.5) > 0.25 }

    // 조금씩 짧아지는 범위를 차례로 덜어 내면 양쪽 끝에서 가운데로 고르게 흐려짐
    var dimmings: [(range: ClosedRange<CGFloat>, removedFraction: CGFloat)] {
        func opacity(afterDimming number: Int) -> CGFloat { interpolate(1, dimmestOpacity, CGFloat(number) / CGFloat(Self.numberOfDimmings)) }
        return (1...Self.numberOfDimmings).map { number in
            let length = interpolate(0.20, 0.045, CGFloat(number - 1) / CGFloat(Self.numberOfDimmings - 1))
            return (center - length / 2...center + length / 2, 1 - opacity(afterDimming: number) / opacity(afterDimming: number - 1))
        }
    }
}
