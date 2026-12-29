import NonstopCore
import CoreGraphics
import Foundation

// 시스템 설정의 "백그라운드 앱 활동" 목록에서 Nonstop이 있는 줄
enum BackgroundActivitySettingsRow {
    // 새 백그라운드 항목 알림을 눌렀을 때 macOS가 여는 주소와 같은 형식. 2는 앱을 뜻하며, 공개 문서에는 없음
    static let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension?BackgroundItems?identifier=2.\(NonstopBundleIdentifier.app)")!

    // 다른 버전의 설정 창에서는 위치가 다를 수 있고 읽어서 확인할 수 없으므로, 재 본 버전에서만 줄을 가리킴
    static func isPositionMeasured(on version: OperatingSystemVersion) -> Bool { version.majorVersion == 27 && version.minorVersion == 3 }

    // 위 주소로 열면 그 줄이 목록 맨 위에 옴. macOS 27.3.1의 설정 창에서 잰 위치
    private static let rowTop: CGFloat = 52
    private static let rowHeight: CGFloat = 52
    private static let sidebarWidth: CGFloat = 232
    private static let listMargin: CGFloat = 20
    // 줄의 오른쪽 위 모서리에서 스위치 왼쪽 가운데까지
    static let switchOffsetFromTopRight = CGSize(width: 46, height: 18)

    static func frame(inWindow windowFrame: CGRect) -> CGRect {
        CGRect(x: windowFrame.minX + sidebarWidth + listMargin, y: windowFrame.maxY - rowTop - rowHeight, width: windowFrame.width - sidebarWidth - listMargin * 2, height: rowHeight)
    }

    // 앞뒤로 가는 버튼의 오른쪽. 여기를 눌러 창을 옮겨도 목록은 움직이지 않음
    static func draggableTitleBarFrame(inWindow windowFrame: CGRect) -> CGRect {
        let navigationButtonsWidth: CGFloat = 90, x = windowFrame.minX + sidebarWidth + navigationButtonsWidth
        return CGRect(x: x, y: windowFrame.maxY - rowTop, width: windowFrame.maxX - x, height: rowTop)
    }
}
