import AppKit
import Observation

// 줄의 위치는 읽을 수 없으므로, 사용자가 목록을 움직였을 수 있으면 가리키지 않음
@MainActor
@Observable
final class ApprovalGuideRowPointing {
    // 시스템 설정이 줄을 찾아 내려가는 동안에는 가리키지 않음
    static let defaultTimeToReachRow = Duration.seconds(1)

    private(set) var isRowMoved = false
    @ObservationIgnored var settingsWindow: SystemSettingsWindow?
    @ObservationIgnored private let timeToReachRow: Duration
    @ObservationIgnored private let isPositionKnown: Bool
    @ObservationIgnored private var startInstant = ContinuousClock.now
    @ObservationIgnored private var mouseMonitor: Any?

    init(timeToReachRow: Duration = defaultTimeToReachRow, version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) {
        self.timeToReachRow = timeToReachRow
        isPositionKnown = BackgroundActivitySettingsRow.isPositionMeasured(on: version)
    }

    var canPointAtRow: Bool { isPositionKnown && !isRowMoved && ContinuousClock.now - startInstant >= timeToReachRow }

    func start() {
        isRowMoved = false
        startInstant = .now
        guard mouseMonitor == nil else { return }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel, .leftMouseDown]) { [weak self] event in
            let location = NSEvent.mouseLocation
            self?.mouseWasUsed(isScroll: event.type == .scrollWheel, at: location, inWindow: NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: 0))
        }
    }

    func stop() {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        mouseMonitor = nil
    }

    // 다른 앱의 창이 시스템 설정을 덮고 있으면 같은 위치라도 목록은 움직이지 않음
    func mouseWasUsed(isScroll: Bool, at location: CGPoint, inWindow windowNumber: Int) {
        guard let settingsWindow, settingsWindow.number == windowNumber else { return }
        let rowFrame = BackgroundActivitySettingsRow.frame(inWindow: settingsWindow.frame)
        let isDraggingWindow = BackgroundActivitySettingsRow.draggableTitleBarFrame(inWindow: settingsWindow.frame).contains(location)
        if isScroll || !(rowFrame.contains(location) || isDraggingWindow) { isRowMoved = true }
    }
}
