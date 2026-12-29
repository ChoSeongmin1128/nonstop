import Foundation
@testable import Nonstop
import Testing

struct KeepDisplaysOnRequestTests {
    @Test(arguments: [
        ("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "Video Wake Lock"),
        ("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "Blink Wake Lock"),
        ("/opt/homebrew/bin/mpv", "mpv"),
        ("", ""),
    ])
    func videoAndUnknownAppsKeepTheScreenOn(executablePath: String, reason: String) {
        #expect(KeepDisplaysOnRequest(executablePath: executablePath, reason: reason).isForVideoOrMeeting)
    }

    @Test(arguments: [
        ("/usr/bin/caffeinate", "caffeinate command-line tool"),
        ("/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "Capturing"),
        ("/opt/chrome-headless-shell/chrome-headless-shell", "Capturing"),
        ("/Applications/Parsec.app/Contents/MacOS/parsecd", "MTY_AppStayAwake"),
    ])
    func commandsAndScreenCaptureDoNotKeepTheScreenOn(executablePath: String, reason: String) {
        #expect(!KeepDisplaysOnRequest(executablePath: executablePath, reason: reason).isForVideoOrMeeting)
    }

    @Test(arguments: [("com.carriez.rustdesk", false), ("com.example.player", true)])
    func remoteControlAppsAreFoundByTheirIdentifier(identifier: String, isForVideoOrMeeting: Bool) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let contents = folder.appending(path: "Some App.app/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": identifier], format: .xml, options: 0).write(to: contents.appending(path: "Info.plist"))
        let request = KeepDisplaysOnRequest(executablePath: contents.appending(path: "MacOS/Some App").path, reason: "Disabling display sleep")
        #expect(request.isForVideoOrMeeting == isForVideoOrMeeting)
    }
}
