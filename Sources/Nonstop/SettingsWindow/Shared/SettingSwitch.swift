import SwiftUI

struct SettingSwitch: View {
    let title: String
    var caption: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { SettingLabel(title: title, caption: caption) }
            .toggleStyle(.switch)
            .controlSize(.regular)
    }
}
