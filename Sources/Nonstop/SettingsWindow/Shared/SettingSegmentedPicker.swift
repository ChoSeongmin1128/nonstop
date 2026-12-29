import SwiftUI

struct SettingSegmentedPicker<Option: Hashable>: View {
    let title: String
    var caption: String?
    var textBeforeOptions: String?
    let options: [Option]
    let optionTitle: (Option) -> String
    @Binding var selection: Option

    var body: some View {
        LabeledContent {
            HStack {
                if let textBeforeOptions { Text(textBeforeOptions).foregroundStyle(Color.readableSecondaryText) }
                Picker(title, selection: $selection) {
                    ForEach(options, id: \.self) { Text(optionTitle($0)).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .fixedSize()
        } label: {
            SettingLabel(title: title, caption: caption)
        }
    }
}
