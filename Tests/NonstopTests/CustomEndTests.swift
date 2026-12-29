import AppKit
import NonstopCore
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct CustomEndTests {
    private func scale(_ day: Int, _ hour: Int, _ minute: Int) -> EndTimeScale {
        EndTimeScale(now: december2026(day, hour, minute), calendar: seoul, locale: koreanLocale)
    }

    private func finishPendingTasks() async { for _ in 0..<20 { await Task.yield() } }

    @Test func barMovesByHalfHoursAndNeverSelectsThePast() {
        let evening = scale(28, 18, 0)
        #expect(evening.endDate(atFraction: 0.5) == december2026(29, 6, 0))
        #expect(evening.endDate(atFraction: 0.126) == december2026(28, 21, 0))
        #expect(evening.endDate(atFraction: -1) == december2026(28, 18, 30))
        #expect(evening.endDate(atFraction: 2) == december2026(29, 18, 0))
        #expect(scale(28, 23, 40).endDate(atFraction: 1) == december2026(29, 23, 30))
        #expect(scale(28, 23, 40).endDate(atFraction: 0) == december2026(29, 0, 0))
    }

    @Test func steppingGoesToTheNextHalfHour() {
        let evening = scale(28, 18, 0)
        #expect(evening.endDate(steppingFrom: december2026(28, 21, 34), by: 1) == december2026(28, 22, 0))
        #expect(evening.endDate(steppingFrom: december2026(28, 21, 34), by: -1) == december2026(28, 21, 30))
        #expect(evening.endDate(steppingFrom: december2026(28, 21, 30), by: -1) == december2026(28, 21, 0))
        #expect(evening.endDate(steppingFrom: december2026(30, 10, 34), by: -1) == december2026(29, 18, 0))
    }

    @Test func marksShowTheNextMidnightAsADay() {
        #expect(scale(28, 18, 0).marks.map(\.label) == ["내일", "오전 6시", "정오"])
        #expect(scale(28, 23, 40).marks.map(\.label) == ["내일", "오전 6시", "정오", "오후 6시"])
        #expect(scale(28, 9, 0).marks.map(\.label) == ["정오", "오후 6시", "내일", "오전 6시"])
        #expect(scale(28, 18, 0).fraction(of: december2026(30, 10, 34)) == 1)
    }

    @Test func sentencePartsFollowTheWordOrder() {
        #expect(CustomEndSentencePart.allInOrder == [.day, .timeField, .words("까지")])
        #expect(CustomEndSentencePart.parts(of: "Until \u{2} \u{1}") == [.words("Until"), .timeField, .day])
    }

    @Test func choosingACustomEndKeepsTheCurrentEnd() async {
        let helper = FakeHelperConnection()
        let model = makeModelWithTemporarySettings(helper: helper)
        model.turnOn(for: .minutes(90))
        await finishPendingTasks()
        let currentEndDate = model.status.lastEndingReason?.endsAt
        model.turnOnUntilCustomEnd()
        await finishPendingTasks()
        #expect(currentEndDate != nil)
        #expect(helper.sentCommands.last == currentEndDate.map { .turnOn(.untilDate($0)) })
        #expect(model.isCustomEndSelected)
    }

    @Test func passedCustomEndIsReplacedByTheLatestLength() {
        let now = december2026(28, 18, 0)
        let model = makeModelWithTemporarySettings(now: { now })
        #expect(model.customEndDate(at: now) == december2026(28, 20, 0))
        model.changeCustomEnd(to: december2026(28, 21, 34))
        #expect(model.customEndDate(at: now) == december2026(28, 21, 34))
        #expect(model.customEndDate(at: december2026(29, 9, 0)) == december2026(29, 12, 34))
    }

    @Test func changingTheCustomEndWhileOffDoesNotTurnOn() async {
        let helper = FakeHelperConnection()
        let model = makeModelWithTemporarySettings(helper: helper)
        model.changeCustomEnd(to: .now + 3600)
        await finishPendingTasks()
        #expect(helper.sentCommands.isEmpty)
        #expect(model.isCustomEndSelected)
    }

    private final class EditorFixture {
        var endDate: Date
        var finishedEndDates: [Date] = []
        let window: NSWindow

        @MainActor init(length: TimeInterval) {
            // 시험하는 동안 분이 바뀌면 남은 길이가 1분 줄어 보임
            let secondsLeftInMinute = 60 - Date.now.timeIntervalSince(Date.now.startOfMinute)
            if secondsLeftInMinute < 5 { Thread.sleep(forTimeInterval: secondsLeftInMinute + 0.1) }
            endDate = Date.now.startOfMinute + length
            window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 284, height: 90), styleMask: [.titled], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: CustomEndEditor(endDate: { [unowned self] _ in endDate }, changeEndDate: { [unowned self] in finishedEndDates.append($0) }).frame(width: 284))
            window.layoutIfNeeded()
        }

        @MainActor var fields: [NSTextField] {
            func textFields(in view: NSView) -> [NSTextField] { (view as? NSTextField).map { [$0] } ?? view.subviews.flatMap(textFields) }
            return textFields(in: window.contentView!).filter(\.isEditable).sorted { $0.convert(NSPoint.zero, to: nil).x < $1.convert(NSPoint.zero, to: nil).x }
        }
    }

    // await로 기다리면 다른 시험의 창과 포커스가 섞일 수 있어 실행 루프를 직접 돌림
    private func waitUntil(_ isSatisfied: () -> Bool) {
        let deadline = Date.now + 5
        repeat { RunLoop.main.run(until: .now + 0.1) } while !isSatisfied() && Date.now < deadline
    }

    private func type(_ text: String, into fieldIndex: Int, of editor: EditorFixture) throws {
        editor.window.makeFirstResponder(editor.fields[fieldIndex])
        let fieldEditor = try #require(editor.fields[fieldIndex].currentEditor() as? NSTextView)
        fieldEditor.selectAll(nil)
        fieldEditor.insertText(text, replacementRange: fieldEditor.selectedRange())
        waitUntil { true }
    }

    @Test func typingALengthMovesTheEndTimeAndFinishesOnReturn() throws {
        let editor = EditorFixture(length: 3 * 3600)
        #expect(editor.fields.map(\.stringValue).last == DurationText.hoursAndMinutes(180))
        try type("1시간 34분", into: 1, of: editor)
        #expect(editor.finishedEndDates.isEmpty)
        #expect(editor.fields[0].stringValue == EndTimeText.timeOfDay(Date.now.startOfMinute + 94 * 60))
        (editor.fields[1].currentEditor() as? NSTextView)?.insertNewline(nil)
        waitUntil { !editor.finishedEndDates.isEmpty }
        #expect(editor.finishedEndDates.count == 1)
        let secondsFromExpectedEnd: TimeInterval = editor.finishedEndDates[0].timeIntervalSince(.now) - 94 * 60
        #expect(abs(secondsFromExpectedEnd) <= 60)
    }

    @Test func unreadableTextGoesBackToTheShownValue() throws {
        let editor = EditorFixture(length: 3 * 3600)
        try type("가나", into: 1, of: editor)
        editor.window.makeFirstResponder(nil)
        waitUntil { editor.fields[1].stringValue == DurationText.hoursAndMinutes(180) }
        #expect(editor.finishedEndDates.isEmpty)
        #expect(editor.fields[1].stringValue == DurationText.hoursAndMinutes(180))
    }

    @Test(arguments: [180, 1439, 2434, 59999])
    func fieldsShowLongValuesWithoutCuttingThem(minutes: Int) {
        let editor = EditorFixture(length: TimeInterval(minutes * 60))
        for field in editor.fields {
            let textWidth = (field.stringValue as NSString).size(withAttributes: [.font: field.font!]).width
            #expect(field.frame.width >= textWidth, "\(field.stringValue) \(field.frame.width) < \(textWidth)")
        }
        let rightEdges = editor.fields.map { $0.convert($0.bounds, to: nil).maxX }
        #expect(rightEdges.allSatisfy { $0 <= 284 })
    }

    @Test(.savesPicturesOnly) func customEndSnapshots() throws {
        let lengths: [(String, Int)] = [("3-hours", 180), ("with-minutes", 214), ("almost-24-hours", 1439), ("over-24-hours", 2434)]
        for (name, minutes) in lengths {
            let endDate = Date.now.startOfMinute + TimeInterval(minutes * 60)
            try saveSnapshot("custom-end-\(name)", CustomEndEditor(endDate: { _ in endDate }, changeEndDate: { _ in }).frame(width: 284).padding(12).environment(\.controlActiveState, .key))
        }
    }
}
