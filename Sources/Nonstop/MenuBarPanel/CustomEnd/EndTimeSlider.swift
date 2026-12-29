import NonstopCore
import SwiftUI

struct EndTimeSlider: View {
    private static let knobDiameter: CGFloat = 22
    private static let trackHeight: CGFloat = 8
    private static let barHeight: CGFloat = 30
    private static let markLabelHeight: CGFloat = 15
    private static let hiddenLabelEdgeWidth: CGFloat = 32
    private static let minimumMidnightLabelEdgeWidth: CGFloat = 10

    let scale: EndTimeScale
    let endDate: Date
    let spokenValue: String
    let onDrag: (Date) -> Void
    let onFinish: (Date) -> Void

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .topLeading) {
                bar(width: width)
                ForEach(scale.marks) { mark in markLabel(mark, width: width) }
            }
        }
        .frame(height: Self.barHeight + Self.markLabelHeight)
        .accessibilityRepresentation {
            Slider(value: Binding { scale.fraction(of: endDate) } set: { onFinish(scale.endDate(atFraction: $0)) }, in: 0...1, step: EndTimeScale.step / EndTimeScale.length) { Text("종료 시간") }
                .accessibilityValue(spokenValue)
        }
    }

    private func bar(width: CGFloat) -> some View {
        let knobCenter = x(of: endDate, width: width), centerY = Self.barHeight / 2
        return ZStack {
            Capsule().fill(.quaternary).frame(width: width, height: Self.trackHeight).position(x: width / 2, y: centerY)
            Capsule().fill(Color.accentGreen).frame(width: knobCenter, height: Self.trackHeight).position(x: knobCenter / 2, y: centerY)
            ForEach(scale.marks.filter(\.isMidnight)) { mark in
                Capsule().fill(.secondary).frame(width: 2, height: Self.knobDiameter).position(x: x(of: mark.date, width: width), y: centerY)
            }
            Circle().fill(.white).shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
                .frame(width: Self.knobDiameter, height: Self.knobDiameter)
                .position(x: knobCenter, y: centerY)
        }
        .frame(width: width, height: Self.barHeight)
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { onDrag(endDate(atX: $0.location.x, width: width)) }
            .onEnded { onFinish(endDate(atX: $0.location.x, width: width)) })
        .focusable()
        .onKeyPress(keys: [.leftArrow, .downArrow, .rightArrow, .upArrow]) { press in
            onFinish(scale.endDate(steppingFrom: endDate, by: [.rightArrow, .upArrow].contains(press.key) ? 1 : -1))
            return .handled
        }
    }

    @ViewBuilder private func markLabel(_ mark: EndTimeScale.Mark, width: CGFloat) -> some View {
        let markX = x(of: mark.date, width: width)
        let isTooCloseToEdge = markX < Self.hiddenLabelEdgeWidth || markX > width - Self.hiddenLabelEdgeWidth / 2
        let edgeWidth = max(Self.minimumMidnightLabelEdgeWidth, mark.isMidnight ? Self.boldLabelWidth(mark.label) / 2 : 0)
        if mark.isMidnight || !isTooCloseToEdge {
            Button(mark.label) { onFinish(mark.date) }
                .buttonStyle(.plain)
                .focusable(false)
                .font(.subheadline)
                .fontWeight(mark.isMidnight ? .bold : .regular)
                .foregroundStyle(mark.isMidnight ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.readableSecondaryText))
                .fixedSize()
                .position(x: min(max(markX, edgeWidth), width - edgeWidth), y: Self.barHeight + Self.markLabelHeight / 2)
        }
    }

    private static func boldLabelWidth(_ label: String) -> CGFloat {
        let size = NSFont.preferredFont(forTextStyle: .subheadline).pointSize
        return (label as NSString).size(withAttributes: [.font: NSFont.boldSystemFont(ofSize: size)]).width
    }

    private func x(of date: Date, width: CGFloat) -> CGFloat {
        Self.knobDiameter / 2 + scale.fraction(of: date) * (width - Self.knobDiameter)
    }

    private func endDate(atX x: CGFloat, width: CGFloat) -> Date {
        scale.endDate(atFraction: (x - Self.knobDiameter / 2) / (width - Self.knobDiameter))
    }
}
