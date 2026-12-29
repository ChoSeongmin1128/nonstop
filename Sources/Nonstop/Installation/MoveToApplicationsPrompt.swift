import AppKit

@MainActor
enum MoveToApplicationsPrompt {
    enum Outcome {
        // 다른 자리의 앱을 대신 열었으므로 이 앱은 끝내야 함
        case openedAnotherApp
        case stayedAfterAsking, didNotAsk
    }

    static func moveIfNeeded() async -> Outcome {
        let location = RunningAppLocation.current
        guard location.shouldMove() else { return .didNotAsk }
        let installer = ApplicationsFolderInstaller(source: location.originalURL)
        do {
            switch installer.nextStep(runningApp: ApplicationsFolderInstaller.otherRunningApp) {
            case .showRunningApp(let runningApp):
                try await ApplicationsFolderInstaller.show(runningApp: runningApp)
            case .openInstalledApp:
                try await installer.openInstalledApp()
            case .offerToMove:
                guard userAgreesToMove() else { return .stayedAfterAsking }
                try installer.install()
                try await installer.openInstalledApp()
            }
            return .openedAnotherApp
        } catch {
            show(error)
            return .stayedAfterAsking
        }
    }

    private static func userAgreesToMove() -> Bool {
        let alert = NSAlert()
        alert.messageText = String(localized: "Nonstop을 응용 프로그램 폴더로 옮길까요?")
        alert.informativeText = String(localized: "옮긴 뒤 다시 엽니다.")
        alert.addButton(withTitle: String(localized: "옮기기"))
        alert.addButton(withTitle: String(localized: "옮기지 않기")).keyEquivalent = "\u{1b}"
        return runInFront(alert) == .alertFirstButtonReturn
    }

    private static func show(_ error: Error) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Nonstop을 옮길 수 없습니다.")
        alert.informativeText = error.localizedDescription
        runInFront(alert)
    }

    // 독에 없는 앱은 두 번 눌러 열어도 Finder가 앞에 남음. 앱이 앞에 오지 않아도 창이 키를 받아 기본 버튼이 강조되게 함
    @discardableResult
    private static func runInFront(_ alert: NSAlert) -> NSApplication.ModalResponse {
        alert.window.styleMask.insert(.nonactivatingPanel)
        NSApp.activate()
        return alert.runModal()
    }
}
