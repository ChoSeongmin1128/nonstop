import CoreGraphics

func interpolate(_ start: CGFloat, _ end: CGFloat, _ fraction: CGFloat) -> CGFloat { start + (end - start) * fraction }

func interpolate(_ start: CGPoint, _ end: CGPoint, _ fraction: CGFloat) -> CGPoint {
    CGPoint(x: interpolate(start.x, end.x, fraction), y: interpolate(start.y, end.y, fraction))
}

func smoothStep(_ value: CGFloat) -> CGFloat {
    let clamped = min(max(value, 0), 1)
    return clamped * clamped * (3 - 2 * clamped)
}

func fractionalPart(_ value: CGFloat) -> CGFloat { value - value.rounded(.down) }
