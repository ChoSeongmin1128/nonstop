import NonstopCore
import Carbon.HIToolbox
import Foundation

struct GlobalShortcutRegistrationError: LocalizedError {
    let status: OSStatus

    var errorDescription: String? { String(localized: "키보드 단축키를 사용할 수 없습니다. (\(String(status)))") }
}

@MainActor
final class GlobalShortcutRegistrar {
    private static let signature: OSType = 0x4E73_7470
    private let onPress: () -> Void
    private var registeredHotKey: EventHotKeyRef?
    private var pressHandler: EventHandlerRef?

    init(onPress: @escaping () -> Void) { self.onPress = onPress }

    func replaceRegisteredShortcut(with shortcut: GlobalShortcut?) throws {
        unregister()
        guard let shortcut else { return }
        try installPressHandlerIfNeeded()
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        let status = RegisterEventHotKey(UInt32(shortcut.virtualKeyCode), shortcut.carbonModifierFlags, hotKeyID, GetEventDispatcherTarget(), 0, &registeredHotKey)
        guard status == noErr else { throw GlobalShortcutRegistrationError(status: status) }
    }

    private func unregister() {
        if let registeredHotKey { UnregisterEventHotKey(registeredHotKey) }
        registeredHotKey = nil
    }

    private func installPressHandlerIfNeeded() throws {
        guard pressHandler == nil else { return }
        var pressedEvent = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetEventDispatcherTarget(), { _, _, registrar in
            guard let registrar else { return OSStatus(eventNotHandledErr) }
            MainActor.assumeIsolated { Unmanaged<GlobalShortcutRegistrar>.fromOpaque(registrar).takeUnretainedValue().onPress() }
            return noErr
        }, 1, &pressedEvent, Unmanaged.passUnretained(self).toOpaque(), &pressHandler)
        guard status == noErr else { throw GlobalShortcutRegistrationError(status: status) }
    }

    isolated deinit {
        unregister()
        if let pressHandler { RemoveEventHandler(pressHandler) }
    }
}
