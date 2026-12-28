import NonstopCore
import SwiftUI

struct ScreenModeIcon: View {
    private static let screenCenter = CGPoint(x: 13, y: 10.7)

    let mode: ScreenMode

    var body: some View {
        Canvas { context, _ in
            strokeLine(&context, Path(roundedRect: CGRect(x: 4.6, y: 4.4, width: 16.8, height: 12.6), cornerRadius: 2))
            strokeLine(&context, line(from: CGPoint(x: 2.2, y: 21), to: CGPoint(x: 23.8, y: 21)))
            switch mode {
            case .darkenWhenUnused: context.fill(moonPath, with: .foreground)
            case .keepDisplayOn: drawSun(&context)
            case .followMacOSSetting: drawClock(&context)
            }
        }
        .frame(width: 26, height: 26)
        .accessibilityHidden(true)
    }

    private var moonPath: Path {
        let center = Self.screenCenter, radius: CGFloat = 4.2
        let disc = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        return disc.subtracting(Path(ellipseIn: CGRect(x: center.x - radius + 2.9, y: center.y - radius - 1.7, width: radius * 1.8, height: radius * 1.8)))
    }

    private func drawSun(_ context: inout GraphicsContext) {
        let center = Self.screenCenter
        context.fill(Path(ellipseIn: CGRect(x: center.x - 1.9, y: center.y - 1.9, width: 3.8, height: 3.8)), with: .foreground)
        for ray in 0..<8 {
            let angle = CGFloat(ray) * .pi / 4, direction = CGPoint(x: cos(angle), y: sin(angle))
            strokeLine(&context, line(
                from: CGPoint(x: center.x + 3.3 * direction.x, y: center.y + 3.3 * direction.y),
                to: CGPoint(x: center.x + 4.5 * direction.x, y: center.y + 4.5 * direction.y)
            ), width: 1.2)
        }
    }

    private func drawClock(_ context: inout GraphicsContext) {
        let center = Self.screenCenter
        strokeLine(&context, Path(ellipseIn: CGRect(x: center.x - 3.7, y: center.y - 3.7, width: 7.4, height: 7.4)), width: 1.4)
        strokeLine(&context, Path {
            $0.move(to: CGPoint(x: center.x, y: center.y - 1.9))
            $0.addLine(to: CGPoint(x: center.x, y: center.y + 0.2))
            $0.addLine(to: CGPoint(x: center.x + 1.4, y: center.y + 1.2))
        }, width: 1.3)
    }

    private func line(from start: CGPoint, to end: CGPoint) -> Path {
        Path {
            $0.move(to: start)
            $0.addLine(to: end)
        }
    }

    private func strokeLine(_ context: inout GraphicsContext, _ path: Path, width: CGFloat = 1.6) {
        context.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}
