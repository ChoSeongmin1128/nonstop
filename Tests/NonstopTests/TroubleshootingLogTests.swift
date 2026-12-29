import Foundation
@testable import Nonstop
import NonstopCore
import Testing

struct TroubleshootingLogTests {
    private let folder = makeTemporaryTestFolder()

    private func fileNames() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }

    private func date(_ text: String) throws -> Date {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return try #require(formatter.date(from: text))
    }

    @Test func eachDayHasItsOwnFileThatOnlyTheUserCanRead() throws {
        let day = try date("2026-12-29 20:31")
        let log = TroubleshootingLog { day }
        log.note(.app, "시작하기 전")
        log.startWriting(to: folder, keepingDays: 30)
        log.note(.monitor, "밝기 70")
        log.note(.screen, "되돌림")
        #expect(try fileNames() == ["2026-12-29.log"])
        let file = folder.appending(path: "2026-12-29.log")
        #expect(try String(contentsOf: file, encoding: .utf8) == "20:31:00.000 모니터 | 밝기 70\n20:31:00.000 화면 | 되돌림\n")
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
    }

    @Test func filesOlderThanTheHistoryRetentionAreRemoved() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["2026-11-28.log", "2026-11-29.log", "2026-12-28.log", "2020-01-01.txt"] { try Data().write(to: folder.appending(path: name)) }
        let day = try date("2026-12-29 09:00")
        let log = TroubleshootingLog { day }
        log.startWriting(to: folder, keepingDays: nil)
        #expect(try fileNames().count == 4)
        log.keepDays(30)
        #expect(try fileNames() == ["2020-01-01.txt", "2026-11-29.log", "2026-12-28.log"])
    }

    @Test func statusTextLeavesOutNames() {
        var status = NonstopStatus()
        status.keepAwakeReasons = [
            KeepAwakeReason(.wifiConnected(networkName: "우리집")), KeepAwakeReason(.requestedByAgent(name: "비밀 에이전트", note: "비밀 일")), KeepAwakeReason(.turnedOnByUser)
        ]
        status.screenRequests = [AgentScreenRequest(agentName: "비밀 에이전트", endsAt: .now)]
        #expect(status.logText == "켜짐, [Wi-Fi 무기한, 에이전트 무기한, 수동 무기한], 배터리, 덮개 열림, 에이전트의 화면 요청 1개")
    }

    @Test func errorTextLeavesOutPaths() {
        let error = CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: "/Users/someone/secret", NSUnderlyingErrorKey: POSIXError(.ENOENT)])
        #expect(error.logText == "NSCocoaErrorDomain 260 (NSPOSIXErrorDomain 2)")
    }
}
