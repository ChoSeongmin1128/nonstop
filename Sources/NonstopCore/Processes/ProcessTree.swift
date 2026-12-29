import Darwin

public struct ProcessTree: Sendable {
    public struct Node: Hashable, Sendable {
        public var identity: ProcessIdentity
        public var parentPID: pid_t
        public var userID: uid_t

        public init(identity: ProcessIdentity, parentPID: pid_t, userID: uid_t) {
            self.identity = identity
            self.parentPID = parentPID
            self.userID = userID
        }
    }

    private static let launchdPID: pid_t = 1
    private let nodesByPID: [pid_t: Node]

    public init(_ nodes: [Node]) { nodesByPID = Dictionary(nodes.map { ($0.identity.pid, $0) }) { first, _ in first } }

    public static func current() -> ProcessTree { ProcessTree(readRunningNodes()) }

    public var nodes: [Node] { Array(nodesByPID.values) }

    // 바로 위 부모부터 launchd가 띄운 맨 위 프로세스까지
    public func ancestors(of pid: pid_t) -> [Node] {
        var ancestors: [Node] = [], visitedPIDs: Set = [pid]
        var next = nodesByPID[pid].flatMap { nodesByPID[$0.parentPID] }
        while let node = next, node.identity.pid > Self.launchdPID, visitedPIDs.insert(node.identity.pid).inserted {
            ancestors.append(node)
            next = nodesByPID[node.parentPID]
        }
        return ancestors
    }

    private static func readRunningNodes() -> [Node] {
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_ALL], byteCount = 0
        // 크기를 물은 뒤 늘어난 프로세스가 있으면 ENOMEM이 되므로 다시 물음
        repeat {
            guard sysctl(&name, UInt32(name.count), nil, &byteCount, nil, 0) == 0 else { return [] }
            var processes = [kinfo_proc](repeating: kinfo_proc(), count: byteCount / MemoryLayout<kinfo_proc>.stride)
            if sysctl(&name, UInt32(name.count), &processes, &byteCount, nil, 0) == 0 {
                return processes.prefix(byteCount / MemoryLayout<kinfo_proc>.stride).filter { $0.kp_proc.p_stat != SZOMB }.map(Node.init)
            }
        } while errno == ENOMEM
        return []
    }
}

extension ProcessIdentity {
    public static func running(_ pid: pid_t) -> ProcessIdentity? {
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid], process = kinfo_proc(), byteCount = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&name, UInt32(name.count), &process, &byteCount, nil, 0) == 0, byteCount > 0, process.kp_proc.p_stat != SZOMB else { return nil }
        return ProcessTree.Node(process).identity
    }
}

extension ProcessTree.Node {
    fileprivate init(_ process: kinfo_proc) {
        let start = process.kp_proc.p_starttime
        self.init(
            identity: ProcessIdentity(pid: process.kp_proc.p_pid, startMicrosecondsSince1970: Int64(start.tv_sec) * 1_000_000 + Int64(start.tv_usec)),
            parentPID: process.kp_eproc.e_ppid,
            userID: process.kp_eproc.e_ucred.cr_uid
        )
    }
}
