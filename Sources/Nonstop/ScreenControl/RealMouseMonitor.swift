import AppKit

// 에이전트가 만든 마우스 입력에 검은 화면이 풀리지 않도록, 장치에서 온 입력만 알림. 장치에서 온 이벤트에는 만든 프로세스가 없음
@MainActor
final class RealMouseMonitor {
    // 마우스를 쓰는 동안 이벤트마다 깨어나지 않게 쉼. 어두워지기까지의 가장 짧은 시간(5분)에 비해 짧아 판단이 달라지지 않음
    private static let pauseAfterUse = Duration.seconds(5)
    private static let watchedEvents: NSEvent.EventTypeMask = [
        .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .scrollWheel,
    ]

    private var eventMonitors: [Any] = []
    private var onUse: (@MainActor () -> Void)?
    private var pause: Task<Void, Never>?

    func start(onUse: @escaping @MainActor () -> Void) {
        stop()
        self.onUse = onUse
        watch()
    }

    func stop() {
        pause?.cancel()
        pause = nil
        onUse = nil
        stopWatching()
    }

    static func isFromDevice(_ event: NSEvent) -> Bool { event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == 0 }

    private func watch() {
        let otherApps = NSEvent.addGlobalMonitorForEvents(matching: Self.watchedEvents) { [weak self] event in
            MainActor.assumeIsolated { self?.noteUse(by: event) }
        }
        let thisApp = NSEvent.addLocalMonitorForEvents(matching: Self.watchedEvents) { [weak self] event in
            MainActor.assumeIsolated { self?.noteUse(by: event) }
            return event
        }
        eventMonitors = [otherApps, thisApp].compactMap(\.self)
    }

    private func stopWatching() {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
    }

    private func noteUse(by event: NSEvent) {
        guard pause == nil, Self.isFromDevice(event) else { return }
        pause = Task { [weak self] in
            self?.stopWatching()
            do { try await Task.sleep(for: Self.pauseAfterUse) } catch { return }
            self?.pause = nil
            self?.watch()
        }
        onUse?()
    }
}
