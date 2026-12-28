import AppKit
import NonstopCore
import Carbon.HIToolbox

enum KeyboardKeyName {
    static let functionKeyNames: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7",
        kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14",
        kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static let symbolKeyNames: [Int: String] = [
        kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥", kVK_Space: "Space", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_Escape: "⎋", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    static func displayText(forVirtualKeyCode virtualKeyCode: UInt16) -> String {
        functionKeyNames[Int(virtualKeyCode)] ?? symbolKeyNames[Int(virtualKeyCode)] ?? latinCharacter(forVirtualKeyCode: virtualKeyCode)
    }

    // 한글 입력 중에도 자판에 적힌 영문자로 보이도록 ASCII 자판 배열로 바꿈
    private static func latinCharacter(forVirtualKeyCode virtualKeyCode: UInt16) -> String {
        guard let inputSource = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layoutPointer = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData)
        else { return "" }
        let layoutData = Unmanaged<CFData>.fromOpaque(layoutPointer).takeUnretainedValue() as Data
        var deadKeyState: UInt32 = 0, characterCount = 0
        var characters = [UniChar](repeating: 0, count: 4)
        layoutData.withUnsafeBytes { layout in
            _ = UCKeyTranslate(
                layout.bindMemory(to: UCKeyboardLayout.self).baseAddress, virtualKeyCode, UInt16(kUCKeyActionDisplay), 0,
                UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeyState, characters.count, &characterCount, &characters
            )
        }
        return String(utf16CodeUnits: characters, count: characterCount).uppercased()
    }
}

extension GlobalShortcut {
    var displayText: String { modifierSymbols + KeyboardKeyName.displayText(forVirtualKeyCode: virtualKeyCode) }
}
