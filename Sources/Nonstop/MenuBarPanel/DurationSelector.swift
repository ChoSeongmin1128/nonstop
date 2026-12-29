import NonstopCore
import SwiftUI

struct DurationSelector: View {
    private enum Segment: Hashable {
        case preset(KeepAwakeDuration)
        case customEnd

        var title: String {
            switch self {
            case .preset(let duration): duration.title()
            case .customEnd: String(localized: "직접 설정")
            }
        }
    }

    private static let maximumSegmentsPerRow = 4

    let model: AppModel

    var body: some View {
        VStack(spacing: 9) {
            ViewThatFits(in: .horizontal) {
                segmentRows.controlSize(.large)
                segmentRows.controlSize(.small)
            }
            if model.isCustomEndSelected {
                CustomEndEditor(endDate: model.customEndDate(at:), changeEndDate: { model.changeCustomEnd(to: $0) })
            }
        }
        .padding(EdgeInsets(top: 0, leading: 12, bottom: 11, trailing: 12))
    }

    private var segmentRows: some View {
        VStack(spacing: 6) {
            ForEach(segmentsByRow, id: \.self) { segments in
                Picker("지속 시간", selection: Binding { selectedSegment } set: { $0.map(select) }) {
                    ForEach(segments, id: \.self) { segmentLabel($0).tag(Optional($0)) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .buttonSizing(.flexible)
            }
        }
    }

    @ViewBuilder private func segmentLabel(_ segment: Segment) -> some View {
        if segment == .preset(.indefinite) {
            Image(nsImage: .infinityBand).accessibilityLabel(segment.title).help(segment.title)
        } else {
            Text(segment.title)
        }
    }

    private var segmentsByRow: [[Segment]] {
        let segments = model.settings.panelDurations.map(Segment.preset) + [.customEnd]
        let rowCount = (segments.count + Self.maximumSegmentsPerRow - 1) / Self.maximumSegmentsPerRow
        return (0..<rowCount).map { row in Array(segments[segments.count * row / rowCount..<segments.count * (row + 1) / rowCount]) }
    }

    private var selectedSegment: Segment? { model.isCustomEndSelected ? .customEnd : model.shownDuration.map(Segment.preset) }

    private func select(_ segment: Segment) {
        switch segment {
        case .preset(let duration): model.turnOn(for: duration)
        case .customEnd: model.turnOnUntilCustomEnd()
        }
    }
}
