import AppKit
import NonstopCore
import Carbon.HIToolbox

enum RecordedShortcutKey: Equatable {
    case cancel
    case clear
    case needsModifier
    case usedBySystem
    case shortcut(GlobalShortcut)

    init(keyDownEvent event: NSEvent) {
        let shortcut = GlobalShortcut(keyDownEvent: event)
        self = switch (Int(event.keyCode), shortcut.modifiers.isEmpty) {
        case (kVK_Escape, true): .cancel
        case (kVK_Delete, true), (kVK_ForwardDelete, true): .clear
        default:
            if !shortcut.canBeRegisteredWithoutBlockingTyping { .needsModifier }
            else if shortcut.isUsedBySystem { .usedBySystem }
            else { .shortcut(shortcut) }
        }
    }
}
