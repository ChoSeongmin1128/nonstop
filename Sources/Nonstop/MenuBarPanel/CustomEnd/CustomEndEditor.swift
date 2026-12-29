import NonstopCore
import SwiftUI

struct CustomEndEditor: View {
    let endDate: (_ now: Date) -> Date
    let changeEndDate: (Date) -> Void

    @State private var unfinishedEndDate: Date?

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let now = timeline.date.startOfMinute
            let shownEndDate = unfinishedEndDate ?? endDate(now)
            let scale = EndTimeScale(now: now)
            let lengthText = DurationText.hoursAndMinutes(Int(shownEndDate.timeIntervalSince(now) / 60))
            let step = { (direction: Int) in finish(scale.endDate(steppingFrom: endDate(now), by: direction)) }
            VStack(spacing: 4) {
                HStack(spacing: 5) {
                    ForEach(CustomEndSentencePart.allInOrder, id: \.self) { part in
                        switch part {
                        case .day: dayText(EndTimeText.dayInSentence(of: shownEndDate, now: now))
                        case .timeField:
                            TypedEndField(
                                title: String(localized: "종료 시간"), shownText: EndTimeText.timeOfDay(shownEndDate), minimumWidth: 64,
                                readEndDate: { EndTimeText.nextDate(typed: $0, after: now) },
                                onType: { unfinishedEndDate = $0 }, onFinish: finish, onStep: step
                            )
                        case .words(let words): Text(words).fixedSize()
                        }
                    }
                    Spacer(minLength: 0)
                    TypedEndField(
                        title: String(localized: "지속 시간"), shownText: lengthText, minimumWidth: 64,
                        readEndDate: { DurationText.minutes(typed: $0).map { now + TimeInterval($0 * 60) } },
                        onType: { unfinishedEndDate = $0 }, onFinish: finish, onStep: step
                    )
                }
                EndTimeSlider(
                    scale: scale, endDate: shownEndDate,
                    spokenValue: String(localized: "\(EndTimeText.dayAndTime(shownEndDate, now: now))까지, \(lengthText)"),
                    onDrag: { unfinishedEndDate = $0 }, onFinish: finish
                )
            }
        }
        .padding(.horizontal, 2)
    }

    private func dayText(_ day: String) -> some View {
        Text(day)
            .fontWeight(.semibold)
            .fixedSize()
            .phaseAnimator([false, true, false], trigger: day) { text, isHighlighted in
                text.foregroundStyle(isHighlighted ? AnyShapeStyle(Color.accentGreen) : AnyShapeStyle(.primary))
            } animation: { _ in .easeOut(duration: 0.45) }
    }

    private func finish(_ endDate: Date) {
        unfinishedEndDate = nil
        changeEndDate(endDate)
    }
}
