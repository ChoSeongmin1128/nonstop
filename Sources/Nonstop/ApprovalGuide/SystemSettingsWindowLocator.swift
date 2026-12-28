import AppKit

struct SystemSettingsWindow: Equatable {
    let number: Int
    let frame: CGRect
}

@MainActor
enum SystemSettingsWindowLocator {
    enum WindowState: Equatable {
        case systemSettingsNotRunning
        // 다른 앱을 보고 있거나 설정 창이 최소화됨
        case notInFront
        case inFront(SystemSettingsWindow)
    }

    static func currentWindowState() -> WindowState {
        guard let systemSettings = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first else { return .systemSettingsNotRunning }
        guard NSWorkspace.shared.frontmostApplication == systemSettings, let primaryScreen = NSScreen.screens.first else { return .notInFront }
        let windowsOnScreen = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return largestWindow(ofProcess: systemSettings.processIdentifier, in: windowsOnScreen, primaryScreenHeight: primaryScreen.frame.height).map(WindowState.inFront) ?? .notInFront
    }

    static func largestWindow(ofProcess processID: pid_t, in windowsOnScreen: [[String: Any]], primaryScreenHeight: CGFloat) -> SystemSettingsWindow? {
        windowsOnScreen
            .filter { $0[kCGWindowOwnerPID as String] as? pid_t == processID && $0[kCGWindowLayer as String] as? Int == 0 }
            .compactMap { window in
                guard let number = window[kCGWindowNumber as String] as? Int, let bounds = window[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds) else { return nil }
                return SystemSettingsWindow(number: number, frame: flippedToBottomLeftOrigin(frame, primaryScreenHeight: primaryScreenHeight))
            }
            .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
    }

    static func flippedToBottomLeftOrigin(_ frame: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: frame.minX, y: primaryScreenHeight - frame.maxY, width: frame.width, height: frame.height)
    }
}
