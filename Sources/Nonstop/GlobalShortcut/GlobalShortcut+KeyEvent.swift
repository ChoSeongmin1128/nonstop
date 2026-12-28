import AppKit
import NonstopCore
import Carbon.HIToolbox

extension GlobalShortcut {
    init(keyDownEvent event: NSEvent) {
        let flags: [(NSEvent.ModifierFlags, Modifier)] = [(.control, .control), (.option, .option), (.shift, .shift), (.command, .command)]
        self.init(virtualKeyCode: event.keyCode, modifiers: Set(flags.filter { event.modifierFlags.contains($0.0) }.map(\.1)))
    }

    // 글자 키를 그대로 등록하면 다른 앱에서 그 글자를 입력할 수 없음
    var canBeRegisteredWithoutBlockingTyping: Bool {
        !modifiers.isDisjoint(with: [.control, .option, .command]) || KeyboardKeyName.functionKeyNames[Int(virtualKeyCode)] != nil
    }

    var carbonModifierFlags: UInt32 {
        let flags: [Modifier: Int] = [.control: controlKey, .option: optionKey, .shift: shiftKey, .command: cmdKey]
        return modifiers.reduce(0) { $0 | UInt32(flags[$1] ?? 0) }
    }

    var isUsedBySystem: Bool {
        var systemShortcuts: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&systemShortcuts) == noErr, let shortcuts = systemShortcuts?.takeRetainedValue() as? [[String: Any]] else { return false }
        return shortcuts.contains {
            $0[kHISymbolicHotKeyEnabled] as? Bool == true
                && $0[kHISymbolicHotKeyCode] as? Int == Int(virtualKeyCode)
                && $0[kHISymbolicHotKeyModifiers] as? Int == Int(carbonModifierFlags)
        }
    }
}
