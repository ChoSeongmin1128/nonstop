import AppKit
import NonstopCore
import Carbon.HIToolbox
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct OnOffShortcutTests {
    private func recordedKey(_ virtualKeyCode: Int, _ modifierFlags: NSEvent.ModifierFlags = []) -> RecordedShortcutKey {
        RecordedShortcutKey(keyDownEvent: NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifierFlags, timestamp: 0, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(virtualKeyCode)
        )!)
    }

    @Test func plainLettersNeedAModifier() {
        #expect(recordedKey(kVK_ANSI_A) == .needsModifier)
        #expect(recordedKey(kVK_ANSI_A, .shift) == .needsModifier)
        #expect(recordedKey(kVK_ANSI_A, [.control, .option]) == .shortcut(GlobalShortcut(virtualKeyCode: UInt16(kVK_ANSI_A), modifiers: [.control, .option])))
        #expect(recordedKey(kVK_F19) == .shortcut(GlobalShortcut(virtualKeyCode: UInt16(kVK_F19), modifiers: [])))
    }

    @Test func escapeCancelsAndDeleteClears() {
        #expect(recordedKey(kVK_Escape) == .cancel)
        #expect(recordedKey(kVK_Delete) == .clear)
    }

    @Test func displayTextFollowsTheMenuOrder() {
        #expect(GlobalShortcut(virtualKeyCode: UInt16(kVK_ANSI_A), modifiers: [.command, .shift, .option, .control]).displayText == "⌃⌥⇧⌘A")
        #expect(GlobalShortcut(virtualKeyCode: UInt16(kVK_LeftArrow), modifiers: [.command]).displayText == "⌘←")
    }

    @Test func shortcutIsNotRegisteredWhileRecordingANewOne() {
        let model = makeModelWithTemporarySettings()
        let shortcut = GlobalShortcut(virtualKeyCode: UInt16(kVK_F19), modifiers: [.control])
        model.changeSettings { $0.onOffShortcut = shortcut }
        #expect(OnOffShortcutController.shortcutToRegister(for: model) == shortcut)
        model.isRecordingOnOffShortcut = true
        #expect(OnOffShortcutController.shortcutToRegister(for: model) == nil)
    }

    @Test func shortcutIsSavedAndCanBeRegisteredAgain() throws {
        let shortcut = GlobalShortcut(virtualKeyCode: UInt16(kVK_F19), modifiers: [.control, .option, .shift, .command])
        #expect(try JSONDecoder().decode(GlobalShortcut.self, from: JSONEncoder().encode(shortcut)) == shortcut)
        let registrar = GlobalShortcutRegistrar {}
        try registrar.replaceRegisteredShortcut(with: shortcut)
        try registrar.replaceRegisteredShortcut(with: shortcut)
        try registrar.replaceRegisteredShortcut(with: nil)
    }

    @Test(.savesPicturesOnly) func onOffShortcutRowSnapshot() throws {
        let withShortcut = makeModelWithTemporarySettings()
        withShortcut.changeSettings { $0.onOffShortcut = GlobalShortcut(virtualKeyCode: UInt16(kVK_ANSI_A), modifiers: [.control, .option]) }
        let recording = makeModelWithTemporarySettings()
        recording.isRecordingOnOffShortcut = true
        try saveSnapshot("on-off-shortcut-row", Form { ForEach([makeModelWithTemporarySettings(), withShortcut, recording].indices, id: \.self) { index in
            OnOffShortcutRow(model: [makeModelWithTemporarySettings(), withShortcut, recording][index])
        } }.formStyle(.grouped), size: CGSize(width: 480, height: 190))
    }
}
