import SwiftUI

// Nonstop 줄을 초록 테두리로 두르고, 켤 스위치 바로 왼쪽에 「켜기」 표지를 둠
struct ApprovalGuideRowHighlightView: View {
    private static let borderDistanceFromRow: CGFloat = 4
    private static let signHeight: CGFloat = 30
    private static let gapBetweenSignAndSwitch: CGFloat = 6

    static func frame(inWindow windowFrame: CGRect) -> CGRect {
        BackgroundActivitySettingsRow.frame(inWindow: windowFrame).insetBy(dx: -borderDistanceFromRow, dy: -borderDistanceFromRow)
    }

    private struct SignPointingRight: Shape {
        static let tipWidth: CGFloat = 13

        func path(in rect: CGRect) -> Path {
            Path {
                let tip = CGPoint(x: rect.maxX, y: rect.midY), topRight = CGPoint(x: rect.maxX - Self.tipWidth, y: rect.minY), bottomRight = CGPoint(x: topRight.x, y: rect.maxY)
                $0.move(to: CGPoint(x: rect.minX, y: rect.midY))
                $0.addArc(tangent1End: rect.origin, tangent2End: topRight, radius: 7)
                $0.addArc(tangent1End: topRight, tangent2End: tip, radius: 4)
                $0.addArc(tangent1End: tip, tangent2End: bottomRight, radius: 2)
                $0.addArc(tangent1End: bottomRight, tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: 4)
                $0.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: rect.origin, radius: 7)
                $0.closeSubpath()
            }
        }
    }

    var isMoving = true
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color.accentGreen.opacity(0.16))
            .strokeBorder(Color.accentGreen, lineWidth: 3)
            .overlay(alignment: .topTrailing) {
                turnOnSign
                    .phaseAnimator(reducesMotion || !isMoving ? [0] : [0, -8]) { sign, offset in sign.offset(x: offset) } animation: { _ in .easeInOut(duration: 0.6) }
                    .padding(.trailing, Self.borderDistanceFromRow + BackgroundActivitySettingsRow.switchOffsetFromTopRight.width + Self.gapBetweenSignAndSwitch)
                    .padding(.top, Self.borderDistanceFromRow + BackgroundActivitySettingsRow.switchOffsetFromTopRight.height - Self.signHeight / 2)
            }
            .accessibilityHidden(true)
    }

    private var turnOnSign: some View {
        Text("켜기")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(Color.textOnAccentGreen)
            .padding(.leading, 14)
            .padding(.trailing, SignPointingRight.tipWidth + 6)
            .frame(height: Self.signHeight)
            .background(Color.accentGreen, in: SignPointingRight())
    }
}
