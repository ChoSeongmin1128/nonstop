import NonstopCore
import SwiftUI

struct LowBatteryPercentRow: View {
    private static let title = String(localized: "배터리 잔량")
    private static let sliderRange = Double(LowBatteryCutoff.allowedPercents.lowerBound)...Double(LowBatteryCutoff.allowedPercents.upperBound)

    let savedPercent: Int
    let savePercent: (Int) -> Void
    @State private var draft: LowBatteryPercentDraft

    init(savedPercent: Int, savePercent: @escaping (Int) -> Void) {
        self.savedPercent = savedPercent
        self.savePercent = savePercent
        _draft = State(initialValue: LowBatteryPercentDraft(percent: savedPercent))
    }

    var body: some View {
        LabeledContent(Self.title) {
            HStack(spacing: 10) {
                slider
                HStack(spacing: 3) {
                    percentField
                    Text(verbatim: "%").accessibilityHidden(true)
                }
            }
        }
        .onChange(of: savedPercent) { draft = LowBatteryPercentDraft(percent: savedPercent) }
    }

    private var slider: some View {
        Slider(value: Binding { draft.sliderValue } set: { draft.moveSlider(to: $0).map(savePercent) }, in: Self.sliderRange) {
            Text(Self.title)
        } onEditingChanged: { isDragging in
            if isDragging { draft.startDragging() } else { savePercent(draft.finishDragging()) }
        }
        .labelsHidden()
        .frame(width: 170)
        .accessibilityValue(draft.percent.formatted(.percent))
    }

    private var percentField: some View {
        CommitOnFinishTextField(title: Self.title, savedText: "\(draft.percent)", alignment: .trailing) { typedText in
            LowBatteryPercentDraft.percent(fromTypedText: typedText).map(savePercent)
        }
        .frame(width: 44)
    }
}
