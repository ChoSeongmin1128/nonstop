import NonstopCore
import Foundation
import Testing
@testable import nonstopctl

struct CommandLineRequestTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func request(_ line: String) throws(CommandLineUsageError) -> CommandLineRequest {
        try CommandLineRequest(arguments: line.split(separator: " ").map(String.init), now: date(28, 18, 0), calendar: calendar)
    }

    @Test func readsStatusAndHelp() throws {
        #expect(try request("status") == CommandLineRequest(action: .readStatus))
        #expect(try request("status --json") == CommandLineRequest(action: .readStatus, printsJSON: true))
        #expect(try request("") == CommandLineRequest(action: .showHelp))
        #expect(try request("on --help") == CommandLineRequest(action: .showHelp))
    }

    @Test func readsTheEndOfTurningOn() throws {
        let twoHours = AgentKeepAwakeRequest(agentName: "Claude", note: "build", endsAt: date(28, 20, 0))
        #expect(try request("on --agent Claude --for 2h --note build") == CommandLineRequest(action: .turnOn(twoHours)))
        #expect(try request("on --agent Claude --for 90m").action == .turnOn(AgentKeepAwakeRequest(agentName: "Claude", endsAt: date(28, 19, 30))))
        #expect(try request("on --agent Claude --until 05:34").action == .turnOn(AgentKeepAwakeRequest(agentName: "Claude", endsAt: date(29, 5, 34))))
        #expect(try request("on --agent Claude --until 2026-12-30T10:00:00+09:00").action == .turnOn(AgentKeepAwakeRequest(agentName: "Claude", endsAt: date(30, 10, 0))))
        #expect(try request("off --agent Claude").action == .turnOff(agentName: "Claude"))
    }

    @Test func readsScreenRequests() throws {
        let tenMinutes = AgentScreenRequest(agentName: "Claude", note: "demo", endsAt: date(28, 18, 10))
        #expect(try request("screen on --agent Claude --for 10m --note demo").action == .turnScreenOn(tenMinutes))
        #expect(try request("screen off --agent Claude").action == .endScreenRequest(agentName: "Claude"))
        #expect(try request("screen on --help").action == .showHelp)
    }

    @Test(arguments: [
        ("on --for 2h", CommandLineUsageError.missingOption("--agent")),
        ("on --agent Claude", .missingOption("--for 또는 --until")),
        ("on --agent Claude --for 2h --until 10:00", .conflictingOptions("--for", "--until")),
        ("on --agent Claude --for soon", .unreadableValue("--for", "soon")),
        ("on --agent Claude --for 90", .unreadableValue("--for", "90")),
        ("on --agent Claude --for 1.5", .unreadableValue("--for", "1.5")),
        ("on --agent Claude --until 10", .unreadableValue("--until", "10")),
        ("on --agent --for 2h", .missingValue("--agent")),
        ("off", .missingOption("--agent")),
        ("status --verbose yes", .unknownOption("--verbose")),
        ("status extra", .unknownOption("extra")),
        ("toggle", .unknownAction("toggle")),
        ("screen", .unknownAction("screen")),
        ("screen dim --agent Claude", .unknownAction("screen dim")),
        ("screen on --agent Claude", .missingOption("--for 또는 --until")),
        ("screen off", .missingOption("--agent")),
    ])
    func explainsWrongUsage(line: String, expected: CommandLineUsageError) {
        #expect(throws: expected) { try request(line) }
    }

    @Test func turningOnTellsWhichProcessesRanTheCommand() {
        func node(_ pid: pid_t, parent: pid_t) -> ProcessTree.Node { .init(identity: ProcessIdentity(pid: pid, startMicrosecondsSince1970: Int64(pid)), parentPID: parent, userID: 501) }
        let tree = ProcessTree([node(1, parent: 0), node(10, parent: 1), node(11, parent: 10), node(12, parent: 11), node(20, parent: 1)])
        let request = AgentKeepAwakeRequest(agentName: "Claude", endsAt: date(28, 20, 0))
        #expect(request.withCallingProcesses(of: 12, in: tree).callingProcesses.map(\.pid) == [11, 10])
        #expect(request.withCallingProcesses(of: getpid(), in: .current()).callingProcesses.first?.pid == getppid())
    }

    @Test func reportsWhetherItIsSavingBattery() throws {
        var status = NonstopStatus()
        status.savesBatteryWhileOn = true
        #expect(StatusReport(status).text() == "꺼짐")
        #expect(try StatusReport(status).json().contains("\"isSavingBattery\" : false"))
        status.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]
        #expect(StatusReport(status).text() == "켜짐\n- 수동, 무기한\n배터리 절약 중")
        #expect(try StatusReport(status).json().contains("\"isSavingBattery\" : true"))
    }

    @Test func reportsStatusAsTextAndJSON() throws {
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드"), endsAt: date(29, 5, 34)), KeepAwakeReason(.powerAdapterConnected)]
        status.batteryPercent = 78
        #expect(StatusReport(status).text(timeZone: calendar.timeZone, now: date(28, 18, 0)) == "켜짐\n- Claude, 야간 빌드, 12-29 05:34까지\n- 전원 어댑터 연결됨, 무기한")
        let json = try #require(JSONSerialization.jsonObject(with: Data(StatusReport(status).json().utf8)) as? [String: Any])
        #expect(json["isOn"] as? Bool == true)
        #expect(json["batteryPercent"] as? Int == 78)
        #expect((json["reasons"] as? [[String: Any]])?.first?["endsAt"] as? String == "2026-12-28T20:34:00Z")
        status.screenRequests = [AgentScreenRequest(agentName: "Codex", endsAt: date(28, 18, 10))]
        #expect(StatusReport(status).text(timeZone: calendar.timeZone, now: date(28, 18, 0)).hasSuffix("\n화면 켬\n- Codex, 12-28 18:10까지"))
        status.sleepSettingFailure = .couldNotTurnOn
        #expect(try StatusReport(status).json().contains("\"sleepSettingFailure\" : \"couldNotTurnOn\""))
        status.screenRequests[0].endsAt = calendar.date(byAdding: .year, value: 1, to: date(28, 18, 10))!
        #expect(StatusReport(status).text(timeZone: calendar.timeZone, now: date(28, 18, 0)).hasSuffix("- Codex, 2027-12-28 18:10까지"))
        status.automaticOffReason = .lowBattery
        #expect(StatusReport(status).text(timeZone: calendar.timeZone, now: date(28, 18, 0)).hasPrefix("꺼짐, 배터리 부족"))
    }
}
