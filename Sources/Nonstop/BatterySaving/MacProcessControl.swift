import Darwin
import NonstopCore
import os

struct MacProcessControl: ProcessControl {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "MacProcessControl")

    var processes: [RunningProcess] {
        ProcessTree.current().nodes.map { node in
            let pid = node.identity.pid
            return RunningProcess(
                node: node, executablePath: ProcessSpeed.executablePath(of: pid), responsiblePID: PrivateFrameworkFunction.responsibleProcess?(pid),
                isSlowed: ProcessSpeed.isSlowedByAnotherProcess(pid), cpuSeconds: Self.cpuSeconds(of: pid)
            )
        }
    }

    func setSlowed(_ isSlowed: Bool, for process: ProcessIdentity) -> Bool {
        guard ProcessIdentity.running(process.pid) == process else { return false }
        if isSlowed ? setpriority(PRIO_DARWIN_PROCESS, id_t(process.pid), PRIO_DARWIN_BG) == 0 : ProcessSpeed.restore(process) { return true }
        let failure = errno
        if failure != ESRCH { Self.logger.error("프로세스 \(process.pid)의 속도를 바꾸지 못함 \(failure)") }
        return false
    }

    private static func cpuSeconds(of pid: pid_t) -> Double {
        var usage = rusage_info_v1()
        let result = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V1, $0) }
        }
        guard result == 0 else { return 0 }
        return Double(usage.ri_user_time + usage.ri_system_time + usage.ri_child_user_time + usage.ri_child_system_time) * secondsPerMachTick
    }

    private static let secondsPerMachTick: Double = {
        var timebase = mach_timebase_info()
        mach_timebase_info(&timebase)
        return Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000
    }()
}
