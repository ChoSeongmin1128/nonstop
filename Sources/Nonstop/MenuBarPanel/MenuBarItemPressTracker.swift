import CoreGraphics

// macOS는 패널이 열린 동안 아이콘을 다시 누른 것을 앱에 알리지 않음. 누르는 순간 닫으면 같은 클릭으로 다시 열라고 할 수 있어, 어느 클릭이 열고 닫았는지 기억함
struct MenuBarItemPressTracker {
    // 마우스를 누르거나 키를 칠 때마다 커지는 수. 키보드로 여는 것은 닫은 클릭과 다른 입력으로 봄
    static func currentInputNumber() -> UInt32 {
        [CGEventType.leftMouseDown, .keyDown].reduce(0) { $0 &+ CGEventSource.counterForEventType(.combinedSessionState, eventType: $1) }
    }

    private var itemFrame = CGRect.zero
    private var inputThatOpenedPanel: UInt32?
    private var inputThatClosedPanel: UInt32?

    mutating func panelDidOpen(byInput inputNumber: UInt32, itemFrame: CGRect) {
        // 화면 맨 위 끝에서는 마우스 위치가 아이콘 틀의 위쪽 경계와 같아짐
        self.itemFrame = itemFrame.insetBy(dx: 0, dy: -1)
        inputThatOpenedPanel = inputNumber
        inputThatClosedPanel = nil
    }

    mutating func panelDidClose(byPressingItemWithInput inputNumber: UInt32) { inputThatClosedPanel = inputNumber }

    func isOnItem(_ location: CGPoint) -> Bool { itemFrame.contains(location) }
    func closesPanel(pressingItemWithInput inputNumber: UInt32) -> Bool { inputNumber != inputThatOpenedPanel }
    func hasClosedPanel(withInput inputNumber: UInt32) -> Bool { inputNumber == inputThatClosedPanel }
}
