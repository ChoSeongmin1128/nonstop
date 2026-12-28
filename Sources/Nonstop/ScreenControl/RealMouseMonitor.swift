import AppKit

// 에이전트가 만든 마우스 입력에 검은 화면이 풀리지 않도록, 장치에서 온 입력만 알림. 장치에서 온 이벤트에는 만든 프로세스가 없음
@MainActor
final class RealMouseMonitor {
    private static let watchedEvents: NSEvent.EventTypeMask = [
        .mouseMoved, .leftMouseDown, .rightMouseDown, .otherMouseDown, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged, .scrollWheel,
    ]

    private var eventMonitors: [Any] = []

    func start(onUse: @escaping @MainActor () -> Void) {
        stop()
        let otherApps = NSEvent.addGlobalMonitorForEvents(matching: Self.watchedEvents) { event in
            if Self.isFromDevice(event) { onUse() }
        }
        let thisApp = NSEvent.addLocalMonitorForEvents(matching: Self.watchedEvents) { event in
            if Self.isFromDevice(event) { onUse() }
            return event
        }
        eventMonitors = [otherApps, thisApp].compactMap(\.self)
    }

    func stop() {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
    }

    static func isFromDevice(_ event: NSEvent) -> Bool { event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID) == 0 }
}
