import Foundation
import NonstopCore

extension KeepAwakeDuration {
    var panelCaption: String? {
        guard case .untilClockTime(let time) = self else { return nil }
        return String(localized: "다음에 돌아오는 \(time.displayText())까지")
    }
}
