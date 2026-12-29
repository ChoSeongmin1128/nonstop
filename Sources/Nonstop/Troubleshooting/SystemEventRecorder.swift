import AppKit
import NonstopCore
import Observation

// 켜짐과 꺼짐, 맥과 화면의 잠자기, 화면이 연결되거나 빠진 때를 적음
@MainActor
final class SystemEventRecorder {
    private let log: TroubleshootingLog
    private var lastStatusText: String?
    private var lastDisplayText: String?

    init(log: TroubleshootingLog = .shared) { self.log = log }

    func startRecording(_ model: AppModel) {
        Task { [weak self] in
            for await status in Observations({ model.status }) { self?.record(status) }
        }
        Task { [log] in
            for await retention in Observations({ model.settings.historyRetention }) { log.keepDays(retention.numberOfDays) }
        }
        Task { [log] in
            for await message in Observations({ model.errorMessage }) { if let message { log.note(.app, "보여 준 오류: \(message)") } }
        }
        let notifications = NSWorkspace.shared.notificationCenter
        for (name, text) in [
            (NSWorkspace.willSleepNotification, "맥이 잠듦"), (NSWorkspace.didWakeNotification, "맥이 깨어남"),
            (NSWorkspace.screensDidSleepNotification, "화면이 잠듦"), (NSWorkspace.screensDidWakeNotification, "화면이 깨어남")
        ] {
            notifications.addObserver(forName: name, object: nil, queue: .main) { [log] _ in log.note(.screen, "\(text). \(OnlineDisplays.logText)") }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.recordDisplays() }
        }
        recordDisplays()
    }

    func record(_ status: NonstopStatus) {
        let text = status.logText
        guard text != lastStatusText else { return }
        lastStatusText = text
        log.note(.onOff, "\(text), 잔량 \(status.batteryPercent.map(String.init) ?? "모름")")
    }

    private func recordDisplays() {
        let text = OnlineDisplays.logText
        guard text != lastDisplayText else { return }
        lastDisplayText = text
        log.note(.screen, "연결된 화면: \(text)")
    }
}
