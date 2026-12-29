import NonstopCore
import SwiftUI

struct OnOffShortcutRow: View {
    @Bindable var model: AppModel
    @State private var rejectedShortcutCaption: String?
    @State private var keyDownMonitor: Any?

    var body: some View {
        LabeledContent {
            HStack(spacing: 6) {
                Button(recordButtonTitle) { model.isRecordingOnOffShortcut ? stopRecording() : startRecording() }
                    .monospacedDigit()
                if model.settings.onOffShortcut != nil, !model.isRecordingOnOffShortcut {
                    Button("지우기", systemImage: "xmark.circle.fill") { model.changeSettings { $0.onOffShortcut = nil } }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }
            }
        } label: {
            SettingLabel(title: String(localized: "켜기/끄기"), caption: rejectedShortcutCaption)
        }
        .onDisappear(perform: stopRecording)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in stopRecording() }
    }

    private var recordButtonTitle: String {
        if model.isRecordingOnOffShortcut { return String(localized: "지금 키 입력") }
        return model.settings.onOffShortcut?.displayText ?? String(localized: "키보드 단축키 추가")
    }

    private func startRecording() {
        rejectedShortcutCaption = nil
        model.isRecordingOnOffShortcut = true
        keyDownMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            record(RecordedShortcutKey(keyDownEvent: event))
            return nil
        }
    }

    private func stopRecording() {
        if let keyDownMonitor { NSEvent.removeMonitor(keyDownMonitor) }
        keyDownMonitor = nil
        model.isRecordingOnOffShortcut = false
    }

    private func record(_ key: RecordedShortcutKey) {
        switch key {
        case .cancel:
            stopRecording()
        case .clear:
            model.changeSettings { $0.onOffShortcut = nil }
            stopRecording()
        case .needsModifier:
            break
        case .usedBySystem:
            rejectedShortcutCaption = String(localized: "다른 동작에 사용되는 단축키")
            stopRecording()
        case .shortcut(let shortcut):
            model.changeSettings { $0.onOffShortcut = shortcut }
            stopRecording()
        }
    }
}
