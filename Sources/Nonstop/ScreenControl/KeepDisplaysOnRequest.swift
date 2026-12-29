import Foundation

// 다른 앱이 화면을 켜 두라고 macOS에 요청한 것
struct KeepDisplaysOnRequest: Equatable {
    var executablePath: String
    var reason: String

    // 처음 보는 앱의 요청은 보던 영상이 꺼지지 않게 영상이나 회의로 봄
    var isForVideoOrMeeting: Bool {
        !isMadeByCommand && !isMadeByRemoteControlApp && !isForScreenCapture
    }

    private var isMadeByCommand: Bool { executableName == "caffeinate" }

    private var isMadeByRemoteControlApp: Bool {
        executableName == "parsecd" || appIdentifier.map(Self.remoteControlAppIdentifiers.contains) == true
    }

    // Chromium의 web_contents_impl.cc가 쓰는 말이고, Chromium으로 만든 앱에 공통임
    private var isForScreenCapture: Bool { reason == "Capturing" }

    private var executableName: String { (executablePath as NSString).lastPathComponent }

    private var appIdentifier: String? {
        guard let end = executablePath.range(of: ".app/")?.lowerBound else { return nil }
        return Bundle(path: executablePath[..<end] + ".app")?.bundleIdentifier
    }

    private static let remoteControlAppIdentifiers: Set = [
        "com.apple.ScreenSharing",
        "com.carriez.rustdesk",
        "com.microsoft.rdc.macos",
        "com.nomachine.nxdock",
        "com.philandro.anydesk",
        "com.splashtop.stb.macosx",
        "com.teamviewer.TeamViewer",
        "tv.parsec.www",
    ]
}
