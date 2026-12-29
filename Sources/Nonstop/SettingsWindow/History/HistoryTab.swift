import NonstopCore
import SwiftUI

struct HistoryTab: View {
    let model: AppModel
    @State private var isConfirmingClear = false
    @State private var now = Date.now

    var body: some View {
        SettingsForm {
            Section {
                SettingSegmentedPicker(
                    title: String(localized: "보관 기간"),
                    caption: String(localized: "기본값 \(NonstopSettings().historyRetention.title)"),
                    options: HistoryRetention.allCases,
                    optionTitle: \.title,
                    selection: model.settingBinding(\.historyRetention)
                )
            }
            if model.history.isEmpty {
                Section { Text("기록 없음") } footer: { clearHistoryButton }
            } else {
                daySections
            }
        }
        .task(id: model.status) {
            now = .now
            await model.loadHistory()
        }
        .onChange(of: model.settings.historyRetention) { Task { await model.loadHistory() } }
        // 상태가 바뀌지 않는 기록(깨우기 실패 등)은 알림이 오지 않음
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in Task { await model.loadHistory() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in now = .now }
        .alert("기록을 지우겠습니까?", isPresented: $isConfirmingClear) {
            Button("지우기", role: .destructive) { Task { await model.clearHistory() } }
            Button("취소", role: .cancel) {}
        }
    }

    private var daySections: some View {
        let days = HistoryDay.newestFirst(from: model.history, now: now)
        return ForEach(days) { day in
            Section {
                HistoryEntryList(entries: day.entries)
            } header: {
                Text(day.title)
            } footer: {
                if day.id == days.last?.id { clearHistoryButton }
            }
        }
    }

    private var clearHistoryButton: some View {
        Button("기록 지우기…") { isConfirmingClear = true }.disabled(model.history.isEmpty)
    }
}
