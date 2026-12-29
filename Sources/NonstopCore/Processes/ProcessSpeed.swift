import Darwin

public enum ProcessSpeed {
    // sys/proc_info.h의 공개되지 않은 부분에 있음. getpriority는 다른 프로세스가 느리게 한 것을 0으로 돌려줌
    private static let slowedByAnotherProcessFlag: UInt32 = 0x10000

    public static func isSlowedByAnotherProcess(_ pid: pid_t) -> Bool {
        var info = proc_bsdshortinfo()
        let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
        return proc_pidinfo(pid, PROC_PIDT_SHORTBSDINFO, 0, &info, size) == size && info.pbsi_flags & slowedByAnotherProcessFlag != 0
    }

    // 돌려주는 값은 되돌렸는지임
    public static func restore(_ process: ProcessIdentity) -> Bool {
        // 목록을 읽은 뒤 끝나고 같은 번호로 새로 뜬 프로세스를 건드리지 않음
        ProcessIdentity.running(process.pid) == process && setpriority(PRIO_DARWIN_PROCESS, id_t(process.pid), 0) == 0
    }

    public static func executablePath(of pid: pid_t) -> String {
        var path = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &path, UInt32(path.count))
        return String(decoding: path.prefix(Int(max(length, 0))), as: UTF8.self)
    }
}
