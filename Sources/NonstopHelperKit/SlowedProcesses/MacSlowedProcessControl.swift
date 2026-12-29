import NonstopCore

public struct MacSlowedProcessControl: SlowedProcessControl {
    public init() {}

    public var processes: [RunningProcess] {
        ProcessTree.current().nodes.map { node in
            let pid = node.identity.pid
            return RunningProcess(node: node, executablePath: ProcessSpeed.executablePath(of: pid), isSlowed: ProcessSpeed.isSlowedByAnotherProcess(pid))
        }
    }

    public func restore(_ process: ProcessIdentity) -> Bool { ProcessSpeed.restore(process) }
}
