import AppKit
import SwiftUI

// preferredContentSize와 sizingOptions는 창 크기를 움직임 없이 바로 바꾸는 제약을 만들므로 쓰지 않고, 내용 높이를 직접 받아 창에 맞춤
@MainActor
final class SettingsTabViewController: NSTabViewController {
    private(set) var contentHeights: [SettingsTab: CGFloat] = [:]

    var selectedTab: SettingsTab {
        get { SettingsTab.allCases[selectedTabViewItemIndex] }
        set { selectedTabViewItemIndex = SettingsTab.allCases.firstIndex(of: newValue)! }
    }

    init(model: AppModel, wifiNetworkAccess: any WiFiNetworkAccess) {
        super.init(nibName: nil, bundle: nil)
        tabStyle = .toolbar
        for tab in SettingsTab.allCases {
            let content = SettingsTabContent(tab: tab, model: model, wifiNetworkAccess: wifiNetworkAccess) { [weak self] height in
                self?.contentHeights[tab] = height
                // 배치하는 도중에 창 크기를 바꾸면 내용 틀이 창과 어긋나므로 배치가 끝난 뒤에 바꿈
                RunLoop.main.perform(inModes: [.common]) { MainActor.assumeIsolated { self?.resizeWindowToSelectedTab() } }
            }
            addTabViewItem(makeTabViewItem(for: tab, content: content))
        }
    }

    required init?(coder: NSCoder) { nil }

    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)
        resizeWindowToSelectedTab()
    }

    private func makeTabViewItem(for tab: SettingsTab, content: SettingsTabContent) -> NSTabViewItem {
        let contentController = NSHostingController(rootView: content)
        contentController.sizingOptions = []
        contentController.title = tab.title
        let tabViewItem = NSTabViewItem(viewController: contentController)
        tabViewItem.label = tab.title
        tabViewItem.image = NSImage(systemSymbolName: tab.symbolName, accessibilityDescription: nil)
        return tabViewItem
    }

    func resizeWindowToSelectedTab() {
        guard let window = viewIfLoaded?.window, let contentHeight = contentHeights[selectedTab] else { return }
        var frame = window.frame
        frame.size = window.frameRect(forContentRect: NSRect(x: 0, y: 0, width: SettingsTabContent.width, height: contentHeight.rounded(.up))).size
        frame.origin.y = window.frame.maxY - frame.height
        if window.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            window.animator().setFrame(frame, display: true)
        } else {
            window.setFrame(frame, display: true)
        }
    }
}
