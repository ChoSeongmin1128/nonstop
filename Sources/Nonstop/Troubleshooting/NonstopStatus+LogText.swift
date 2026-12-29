import Foundation
import NonstopCore

extension NonstopStatus {
    // 1%마다 적지 않도록 배터리 잔량은 뺌
    var logText: String {
        let reasons = keepAwakeReasons.map { reason in
            [reason.trigger.logText, reason.endsAt.map { "\(dayAndTimeText(of: $0))까지" } ?? "무기한"].joined(separator: " ")
        }
        return [
            isOn ? "켜짐" : "꺼짐",
            reasons.isEmpty ? nil : "[\(reasons.joined(separator: ", "))]",
            automaticOffReason.map { "끈 까닭 \($0.rawValue)" },
            sleepSettingFailure.map { "잠자기 설정 실패 \($0.rawValue)" },
            isKeptOnDespiteLowBattery ? "배터리가 부족해도 켬" : nil,
            isPowerAdapterConnected ? "어댑터 연결" : "배터리",
            isLidClosed ? "덮개 닫힘" : "덮개 열림",
            screenRequests.isEmpty ? nil : "에이전트의 화면 요청 \(screenRequests.count)개"
        ].compactMap(\.self).joined(separator: ", ")
    }

    private func dayAndTimeText(of date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.month, .day, .hour, .minute, .second], from: date)
        return String(format: "%02d-%02d %02d:%02d:%02d", parts.month!, parts.day!, parts.hour!, parts.minute!, parts.second!)
    }
}

private extension KeepAwakeReason.Trigger {
    var logText: String {
        switch self {
        case .turnedOnByUser: "수동"
        case .powerAdapterConnected: "어댑터"
        case .wifiConnected: "Wi-Fi"
        case .requestedByAgent: "에이전트"
        case .scheduledWake(let time): "깨우기 \(time.hour):\(time.minute)"
        }
    }
}
