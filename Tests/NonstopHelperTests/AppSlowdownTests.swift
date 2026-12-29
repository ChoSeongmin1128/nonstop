import Foundation
import NonstopCore
import Testing
@testable import Nonstop

// 터미널(10)에서 셸(12)을 거쳐 에이전트(13)와 빌드(14)가, 그림 앱(20)에서 하위 프로세스(21)와 XPC 서비스(22)가 도는 맥
@MainActor
struct AppSlowdownTests {
    private static let everyAppProcess: Set<pid_t> = [10, 12, 13, 14, 20, 21, 22], terminalProcesses: Set<pid_t> = [10, 12, 13, 14]
    private static let saving = AppSlowdownController.FollowedState(isSavingBattery: true)

    private let processControl = FakeProcessControl()
    private let file = SlowedProcessesFile(url: FileManager.default.temporaryDirectory.appending(path: "NonstopHelperTests/\(UUID().uuidString)/slowed-processes.json"))
    private let appUsageList = AppUsageList()
    private let agent: ProcessIdentity
    private let helper = FakeSlowdownReportReceiver()
    private let now = december2026(28, 18, 0)

    init() {
        processControl.start(10, "/Applications/Terminal.app/Contents/MacOS/Terminal")
        processControl.start(11, "/usr/bin/login", parent: 10, userID: 0)
        processControl.start(12, "/bin/zsh", parent: 11)
        agent = processControl.start(13, "/Users/me/.local/bin/agent", parent: 12)
        processControl.start(14, "/usr/bin/clang", parent: 13)
        processControl.start(20, "/Applications/Drawing.app/Contents/MacOS/Drawing")
        processControl.start(21, "/Applications/Drawing.app/Contents/Frameworks/Drawing Helper.app/Contents/MacOS/Drawing Helper", parent: 20)
        processControl.start(22, "/System/Library/Frameworks/WebKit.framework/XPCServices/WebContent.xpc/Contents/MacOS/WebContent", responsible: 20)
        processControl.start(30, "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock")
        processControl.start(31, "/usr/libexec/trustd")
        processControl.start(32, "/opt/homebrew/bin/postgres")
        processControl.start(33, "/Applications/Drawing.app/Contents/PlugIns/Thumbnail.appex/Contents/MacOS/Thumbnail", responsible: 20)
        processControl.start(40, "/Applications/Nonstop.app/Contents/MacOS/Nonstop")
        processControl.start(41, "/Applications/Nonstop.app/Contents/MacOS/nonstopctl", parent: 40)
        processControl.start(50, "/Applications/Other User.app/Contents/MacOS/Other User", userID: getuid() + 1)
    }

    private func makeController(uptime: @escaping () -> TimeInterval = { 0 }) -> AppSlowdownController {
        AppSlowdownController(processControl: processControl, file: file, appUsageList: appUsageList, readApp: FakeProcessControl.app, findInstalledApp: { AppBundle(identifier: $0, name: $0, path: "/Applications/\($0).app") }, now: { now }, uptime: uptime) { helper.receive($0, onFinish: $1) }
    }

    @Test func slowsEveryAppButNotMacOSOrNonstop() {
        let controller = makeController()
        #expect(processControl.changeCount == 0)
        controller.change(to: Self.saving)
        #expect(processControl.slowedPIDs == Self.everyAppProcess)
        controller.change(to: .init())
        #expect(processControl.slowedPIDs.isEmpty)
        #expect(file.load() == nil)
    }

    @Test(arguments: [
        ("/System/Applications/Mail.app/Contents/MacOS/Mail", false), ("/System/Volumes/Preboot/Cryptexes/App/System/Applications/Safari.app/Contents/MacOS/Safari", false),
        ("/System/Library/CoreServices/Finder.app/Contents/MacOS/Finder", true), ("/System/Volumes/Preboot/Cryptexes/App/usr/libexec/SafariLaunchAgent", true),
        ("/usr/libexec/trustd", true), ("/Applications/Figma.app/Contents/MacOS/Figma", false), ("/opt/homebrew/bin/node", false),
    ])
    func knowsWhatMacOSRunsByItself(path: String, isPartOfMacOS: Bool) throws {
        processControl.start(70, path)
        #expect(try #require(processControl.processes.last).isPartOfMacOS == isPartOfMacOS)
    }

    @Test func nothingIsSlowedUntilTheHelperKnowsIt() {
        let controller = makeController()
        helper.repliesAtOnce = false
        controller.change(to: Self.saving)
        controller.check()
        #expect(helper.reports.map { $0?.identities.count } == [Self.everyAppProcess.count])
        #expect(processControl.slowedPIDs.isEmpty)
        helper.finishReport(isReported: false)
        #expect(processControl.slowedPIDs.isEmpty)
        controller.check()
        helper.finishReport(isReported: true)
        #expect(processControl.slowedPIDs == Self.everyAppProcess)
        controller.change(to: .init())
        #expect(processControl.slowedPIDs.isEmpty)
        #expect(helper.reports.last == .some(nil))
    }

    @Test func aLateAnswerDoesNotSlowAnything() {
        let controller = makeController()
        helper.repliesAtOnce = false
        controller.change(to: Self.saving)
        controller.change(to: .init())
        helper.finishReport(isReported: true)
        helper.finishReport(isReported: true)
        #expect(processControl.changeCount == 0)
    }

    @Test func appsChosenByTheUserAreNotSlowed() {
        let controller = makeController()
        controller.change(to: .init(isSavingBattery: true, identifiersOfAppsNeverSlowed: ["Drawing"]))
        #expect(processControl.slowedPIDs == Self.terminalProcesses)
        controller.change(to: .init(isSavingBattery: true, identifiersOfAppsNeverSlowed: ["Terminal"]))
        #expect(processControl.slowedPIDs == [20, 21, 22])
    }

    @Test func theAppAnAgentKeepsTheMacOnFromIsNotSlowed() {
        let controller = makeController()
        controller.change(to: Self.saving)
        controller.change(to: .init(isSavingBattery: true, callingProcessesOfAgents: [agent]))
        #expect(processControl.slowedPIDs == [20, 21, 22])
        controller.change(to: Self.saving)
        #expect(processControl.slowedPIDs == Self.everyAppProcess)
    }

    // 터미널이 끝나 에이전트가 launchd의 것이 되어도, 그 아래에서 도는 일은 느려지지 않음
    @Test func anAgentThatOutlivesItsAppIsNotSlowed() {
        let controller = makeController()
        processControl.change(13) { $0.responsiblePID = 20 }
        processControl.end(12)
        controller.change(to: .init(isSavingBattery: true, callingProcessesOfAgents: [agent]))
        #expect(processControl.slowedPIDs == [10])
    }

    @Test func aReusedNumberOfAnAgentDoesNotProtectAnotherApp() {
        let controller = makeController()
        let olderProcess = ProcessIdentity(pid: 20, startMicrosecondsSince1970: 1)
        controller.change(to: .init(isSavingBattery: true, callingProcessesOfAgents: [olderProcess]))
        #expect(processControl.slowedPIDs == Self.everyAppProcess)
    }

    @Test func newAppsAreSlowedAndTheirChildrenAreRestored() {
        let controller = makeController()
        controller.change(to: Self.saving)
        processControl.start(60, "/Applications/New.app/Contents/MacOS/New", at: now + 60)
        processControl.start(23, "/usr/bin/python3", parent: 20)
        processControl.start(24, "/usr/bin/python3", parent: 23)
        #expect(processControl.slowedPIDs.isSuperset(of: [23, 24]))
        controller.check()
        #expect(processControl.slowedPIDs == Self.everyAppProcess.union([23, 24, 60]))
        // 적어 두기 전에 부모가 끝난 것
        processControl.start(25, "/usr/bin/python3", parent: 24)
        processControl.end(24)
        controller.change(to: .init())
        #expect(processControl.slowedPIDs.isEmpty)
    }

    @Test func childrenStartedWhileRestoringAreRestored() {
        let controller = makeController()
        controller.change(to: Self.saving)
        var hasStarted = false
        processControl.onChange = { [processControl] _ in
            guard !hasStarted else { return }
            hasStarted = true
            processControl.start(26, "/usr/bin/python3", parent: 21, at: now + 60)
        }
        controller.change(to: .init())
        #expect(hasStarted)
        #expect(processControl.slowedPIDs.isEmpty)
    }

    @Test func whatWasAlreadySlowStaysSlow() {
        processControl.change(20) { $0.isSlowed = true }
        processControl.change(33) { $0.isSlowed = true }
        let controller = makeController()
        controller.change(to: Self.saving)
        // macOS는 확장 기능을 아무 때나 새로 띄우고 스스로 느리게 함
        processControl.start(34, "/Applications/Drawing.app/Contents/PlugIns/Preview.appex/Contents/MacOS/Preview", responsible: 20, at: now + 60)
        processControl.change(34) { $0.isSlowed = true }
        controller.check()
        controller.change(to: .init())
        #expect(processControl.slowedPIDs == [20, 33, 34])
    }

    @Test func anAppThatDiedWhileSlowingRestoresWhenItOpensAgain() {
        var controller = makeController()
        controller.change(to: Self.saving)
        processControl.start(27, "/usr/bin/python3", parent: 21, at: now + 60)
        #expect(processControl.slowedPIDs == Self.everyAppProcess.union([27]))
        controller = makeController()
        #expect(processControl.slowedPIDs.isEmpty)
        #expect(file.load() == nil)
        controller.change(to: Self.saving)
        #expect(processControl.slowedPIDs == Self.everyAppProcess.union([27]))
    }

    @Test func aReusedNumberIsNotRestored() {
        makeController().change(to: Self.saving)
        processControl.end(20)
        processControl.start(20, "/Applications/Mail.app/Contents/MacOS/Mail", at: now - 60)
        processControl.change(20) { $0.isSlowed = true }
        _ = makeController()
        #expect(processControl.slowedPIDs == [20])
    }

    @Test func nothingIsSlowedWhenItCannotBeWrittenDown() throws {
        let folder = file.url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data().write(to: folder)
        makeController().change(to: Self.saving)
        #expect(processControl.slowedPIDs.isEmpty)
    }

    @Test func whatCouldNotBeRestoredIsTriedAgain() {
        let controller = makeController()
        controller.change(to: Self.saving)
        processControl.pidsThatCannotBeChanged = [14]
        controller.change(to: .init())
        #expect(processControl.slowedPIDs == [14])
        #expect(file.load()?.identities.map(\.pid) == [14])
        processControl.pidsThatCannotBeChanged = []
        controller.check()
        #expect(processControl.slowedPIDs.isEmpty)
        #expect(file.load() == nil)
    }

    @Test func quittingRestoresAndDoesNotSlowAgain() {
        let controller = makeController()
        controller.change(to: Self.saving)
        controller.restoreBeforeQuitting()
        #expect(processControl.slowedPIDs.isEmpty)
        controller.change(to: .init(isSavingBattery: true, identifiersOfAppsNeverSlowed: ["Drawing"]))
        controller.check()
        #expect(processControl.slowedPIDs.isEmpty)
    }

    @Test func listsAppsByHowMuchTheyUsed() {
        var uptime: TimeInterval = 1000
        let controller = makeController { uptime }
        controller.check()
        #expect(appUsageList.apps.map(\.app.name) == ["Drawing", "Terminal"])
        #expect(appUsageList.apps.map(\.averageCPUUsage) == [nil, nil])
        uptime += 300
        processControl.change(14) { $0.cpuSeconds = 150 }
        processControl.change(22) { $0.cpuSeconds = 30 }
        processControl.change(31) { $0.cpuSeconds = 300 }
        processControl.change(40) { $0.cpuSeconds = 300 }
        controller.change(to: .init(identifiersOfAppsNeverSlowed: ["Remote"], callingProcessesOfAgents: [agent]))
        controller.check()
        #expect(appUsageList.apps.map(\.app.name) == ["Terminal", "Drawing", "Remote"])
        #expect(appUsageList.apps.map(\.averageCPUUsage) == [0.5, 0.1, 0])
        #expect(appUsageList.apps.map(\.isUsedByAgent) == [true, false, false])
    }

    // 끝난 하위 프로세스가 쓴 양은 상위 프로세스의 값에 더해지므로 두 번 세지 않음
    @Test func countsShortLivedChildrenOnce() {
        var meter = AppUsageMeter()
        func measure(at uptime: TimeInterval) { meter.measure(ProcessSnapshot(processControl.processes), uptime: uptime) { $0.identity.pid < 20 ? "Terminal" : nil } }
        processControl.change(14) { $0.cpuSeconds = 40 }
        measure(at: 0)
        #expect(meter.averageCPUUsageByApp() == nil)
        processControl.end(14)
        processControl.change(13) { $0.cpuSeconds = 70 }
        measure(at: 60)
        #expect(meter.averageCPUUsageByApp() == ["Terminal": 0.5])
        measure(at: 3630)
        #expect(meter.averageCPUUsageByApp()?["Terminal"].map { $0 < 0.01 && $0 > 0 } == true)
        measure(at: 3700)
        #expect(meter.averageCPUUsageByApp() == ["Terminal": 0])
    }
}
