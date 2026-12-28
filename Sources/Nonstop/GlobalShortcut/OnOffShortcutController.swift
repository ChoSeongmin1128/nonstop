import NonstopCore
import Observation

@MainActor
final class OnOffShortcutController {
    private let registrar: GlobalShortcutRegistrar

    init(model: AppModel, onPress: @escaping () -> Void) {
        registrar = GlobalShortcutRegistrar(onPress: onPress)
        Task { [weak self, model] in
            for await shortcut in Observations({ Self.shortcutToRegister(for: model) }) {
                do { try self?.registrar.replaceRegisteredShortcut(with: shortcut) } catch { model.errorMessage = error.localizedDescription }
            }
        }
    }

    // 입력을 기다리는 동안 등록해 두면 지금 쓰는 단축키를 다시 누를 때 입력 대신 켜지거나 꺼짐
    static func shortcutToRegister(for model: AppModel) -> GlobalShortcut? {
        model.isRecordingOnOffShortcut ? nil : model.settings.onOffShortcut
    }
}
