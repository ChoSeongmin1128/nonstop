import NonstopCore
import SwiftUI

// 기록이 수천 개여도 보이는 줄만 만들도록, Form의 줄로 나누지 않고 한 줄 안에 지연 목록을 넣음
struct HistoryEntryList: View {
    private static let rowPadding: CGFloat = 8

    let entries: [HistoryEntry]

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
                if entry.id != entries.first?.id { Divider().padding(.vertical, Self.rowPadding) }
                entryRow(entry)
            }
        }
    }

    private func entryRow(_ entry: HistoryEntry) -> some View {
        LabeledContent {
            Text(EndTimeText.timeOfDay(entry.date)).foregroundStyle(.primary)
        } label: {
            SettingLabel(title: entry.title, caption: entry.detailText())
        }
        .accessibilityElement(children: .combine)
    }
}
