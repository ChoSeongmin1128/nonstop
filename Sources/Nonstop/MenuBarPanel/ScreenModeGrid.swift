import NonstopCore
import SwiftUI

struct ScreenModeGrid: View {
    let selectedMode: ScreenMode
    let isNonstopOn: Bool
    let selectMode: (ScreenMode) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            ForEach(ScreenMode.allCases) { mode in
                ScreenModeTile(mode: mode, isSelected: mode == selectedMode, isActive: isNonstopOn) { selectMode(mode) }
            }
        }
        .padding(EdgeInsets(top: 8, leading: 10, bottom: 11, trailing: 10))
    }
}
