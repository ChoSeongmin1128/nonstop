import NonstopCore
import Darwin

struct ProcessSnapshot {
    let processes: [RunningProcess]
    private let ancestorsByPID: [pid_t: [pid_t]]
    private let apps: ProcessApps

    init(_ processes: [RunningProcess]) {
        self.processes = processes
        let tree = ProcessTree(processes.map(\.node))
        ancestorsByPID = Dictionary(processes.map { ($0.identity.pid, tree.ancestors(of: $0.identity.pid).map(\.identity.pid)) }) { first, _ in first }
        apps = ProcessApps(processes, ancestorsByPID: ancestorsByPID)
    }

    func appPath(of process: RunningProcess) -> String? { apps.appPath(of: process.identity.pid) }

    func pidAndAncestors(of process: RunningProcess) -> [pid_t] { [process.identity.pid] + (ancestorsByPID[process.identity.pid] ?? []) }

    func running(_ identities: some Sequence<ProcessIdentity>) -> [RunningProcess] {
        let wanted = Set(identities)
        return processes.filter { wanted.contains($0.identity) }
    }
}
