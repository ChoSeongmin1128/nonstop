import Foundation
import NonstopCore
@testable import Nonstop
@testable import NonstopHelperKit

@MainActor
final class FakeProcessControl: ProcessControl, SlowedProcessControl {
    private(set) var processes: [RunningProcess] = []
    var pidsThatCannotBeChanged: Set<pid_t> = []
    var onChange: (ProcessIdentity) -> Void = { _ in }
    private(set) var changeCount = 0
    private var nextStart: Int64

    // 시험의 시각보다 먼저 뜬 프로세스로 시작함
    init(startingAt start: Date = december2026(28, 9, 0)) { nextStart = Int64(start.timeIntervalSince1970 * 1_000_000) }

    static func app(atPath path: String) -> AppBundle {
        let name = URL(filePath: path).deletingPathExtension().lastPathComponent
        return AppBundle(identifier: name == "Nonstop" ? NonstopBundleIdentifier.app : name, name: name, path: path)
    }

    var slowedPIDs: Set<pid_t> { Set(processes.filter(\.isSlowed).map(\.identity.pid)) }

    @discardableResult
    func start(_ pid: pid_t, _ path: String, parent: pid_t = 1, responsible: pid_t? = nil, userID: uid_t = getuid(), at date: Date? = nil) -> ProcessIdentity {
        if let date { nextStart = Int64(date.timeIntervalSince1970 * 1_000_000) }
        nextStart += 1
        let identity = ProcessIdentity(pid: pid, startMicrosecondsSince1970: nextStart)
        // 느려진 프로세스가 띄운 것은 느린 채로 시작함
        let isParentSlowed = processes.first { $0.identity.pid == parent }?.isSlowed ?? false
        processes.append(RunningProcess(node: ProcessTree.Node(identity: identity, parentPID: parent, userID: userID), executablePath: path, responsiblePID: responsible ?? pid, isSlowed: isParentSlowed))
        return identity
    }

    // 끝난 프로세스가 띄운 것은 launchd의 것이 됨
    func end(_ pid: pid_t) {
        processes.removeAll { $0.identity.pid == pid }
        for index in processes.indices where processes[index].node.parentPID == pid { processes[index].node.parentPID = 1 }
    }

    func change(_ pid: pid_t, _ change: (inout RunningProcess) -> Void) {
        for index in processes.indices where processes[index].identity.pid == pid { change(&processes[index]) }
    }

    func restore(_ process: ProcessIdentity) -> Bool { setSlowed(false, for: process) }

    func setSlowed(_ isSlowed: Bool, for process: ProcessIdentity) -> Bool {
        guard let index = processes.firstIndex(where: { $0.identity == process }), !pidsThatCannotBeChanged.contains(process.pid) else { return false }
        processes[index].isSlowed = isSlowed
        changeCount += 1
        onChange(process)
        return true
    }
}
