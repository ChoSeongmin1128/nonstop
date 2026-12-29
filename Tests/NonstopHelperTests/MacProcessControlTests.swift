import Foundation
import NonstopCore
import Testing
@testable import Nonstop
@testable import NonstopHelperKit

// 실제로 느리게 하는 것은 이 시험이 직접 띄운 프로세스뿐임
@MainActor
struct MacProcessControlTests {
    private let control = MacProcessControl()

    private func launch(_ script: String) throws -> Process {
        try Process.run(URL(filePath: "/bin/sh"), arguments: ["-c", script])
    }

    private func running(_ pid: pid_t) -> RunningProcess? { control.processes.first { $0.identity.pid == pid } }

    private func children(of pid: pid_t) -> [RunningProcess] { control.processes.filter { $0.node.parentPID == pid } }

    @Test func slowsAndRestoresAProcessAndTheChildrenItStarts() async throws {
        let shell = try launch("sleep 0.3; sleep 30 & wait")
        defer { shell.terminate() }
        let process = try #require(running(shell.processIdentifier))
        #expect(!process.isSlowed)
        #expect(process.node.parentPID == getpid() && process.node.userID == getuid())
        #expect(control.setSlowed(true, for: process.identity))
        #expect(running(shell.processIdentifier)?.isSlowed == true)
        try await Task.sleep(for: .milliseconds(500))
        try await waitUntil { !children(of: shell.processIdentifier).isEmpty }
        let child = try #require(children(of: shell.processIdentifier).first)
        defer { kill(child.identity.pid, SIGTERM) }
        #expect(child.isSlowed)
        #expect(control.setSlowed(false, for: process.identity))
        #expect(running(child.identity.pid)?.isSlowed == true)
        #expect(control.setSlowed(false, for: child.identity))
        #expect([shell.processIdentifier, child.identity.pid].map { running($0)?.isSlowed } == [false, false])
    }

    @Test func theHelperRestoresAProcessTheAppSlowed() throws {
        let shell = try launch("sleep 30"), helperControl = MacSlowedProcessControl()
        defer { shell.terminate() }
        func seenByHelper() -> RunningProcess? { helperControl.processes.first { $0.identity.pid == shell.processIdentifier } }
        let process = try #require(seenByHelper())
        #expect(control.setSlowed(true, for: process.identity))
        #expect(seenByHelper()?.isSlowed == true)
        var olderProcess = process.identity
        olderProcess.startMicrosecondsSince1970 -= 1
        #expect(!helperControl.restore(olderProcess))
        #expect(helperControl.restore(process.identity))
        #expect(seenByHelper()?.isSlowed == false)
    }

    @Test func anotherProcessWithTheSameNumberIsNotTouched() throws {
        let shell = try launch("sleep 30")
        defer { shell.terminate() }
        var identity = try #require(ProcessIdentity.running(shell.processIdentifier))
        identity.startMicrosecondsSince1970 -= 1
        #expect(!control.setSlowed(true, for: identity))
        #expect(running(shell.processIdentifier)?.isSlowed == false)
    }

    @Test func measuresWhatEndedChildrenUsed() async throws {
        let shell = try launch("/bin/sh -c 'i=0; while [ $i -lt 100000 ]; do i=$((i+1)); done'; sleep 30")
        defer { shell.terminate() }
        try await waitUntil { (running(shell.processIdentifier)?.cpuSeconds ?? 0) > 0.03 }
        let cpuSeconds = try #require(running(shell.processIdentifier)?.cpuSeconds)
        #expect(cpuSeconds > 0.03 && cpuSeconds < 5)
    }

    @Test func readsPathsAndTheResponsibleProcess() throws {
        let own = try #require(running(getpid()))
        #expect(own.executablePath == Bundle.main.executablePath.map { URL(filePath: $0).resolvingSymlinksInPath().path })
        #expect(PrivateFrameworkFunction.responsibleProcess != nil)
        #expect(own.responsiblePID.map { $0 > 0 } == true)
    }
}
