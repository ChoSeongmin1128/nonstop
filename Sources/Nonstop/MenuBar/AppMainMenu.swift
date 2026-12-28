import AppKit

// 입력 칸의 복사와 붙여넣기 단축키는 메뉴에 항목이 있어야 동작함
@MainActor
enum AppMainMenu {
    static func make(openSettingsTarget: AnyObject, openSettingsAction: Selector) -> NSMenu {
        let settingsItem = NSMenuItem(title: "설정…", action: openSettingsAction, keyEquivalent: ",")
        settingsItem.target = openSettingsTarget
        let redoItem = NSMenuItem(title: "실행 복귀", action: Selector(("redo:")), keyEquivalent: "z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        let mainMenu = NSMenu()
        for (title, items) in [
            ("Nonstop", [settingsItem, NSMenuItem(title: "Nonstop 종료", action: #selector(NSApplication.terminate), keyEquivalent: "q")]),
            ("편집", [
                NSMenuItem(title: "실행 취소", action: Selector(("undo:")), keyEquivalent: "z"),
                redoItem,
                NSMenuItem(title: "오려두기", action: #selector(NSText.cut), keyEquivalent: "x"),
                NSMenuItem(title: "복사하기", action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
                NSMenuItem(title: "붙여넣기", action: #selector(NSText.paste), keyEquivalent: "v"),
                NSMenuItem(title: "전체 선택", action: #selector(NSText.selectAll), keyEquivalent: "a"),
            ]),
            ("윈도우", [NSMenuItem(title: "닫기", action: #selector(NSWindow.performClose), keyEquivalent: "w")]),
        ] {
            let submenu = NSMenu(title: title)
            submenu.items = items
            let submenuItem = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            submenuItem.submenu = submenu
            mainMenu.addItem(submenuItem)
        }
        return mainMenu
    }
}
