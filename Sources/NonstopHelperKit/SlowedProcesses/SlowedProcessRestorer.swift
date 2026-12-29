import Darwin
import NonstopCore

// 앱이 느리게 한 것을, 앱이 되돌리지 못하고 끝났을 때 대신 되돌림
@MainActor
struct SlowedProcessRestorer {
    // 되돌리는 사이에 느린 채로 새로 뜬 하위 프로세스가 있으면 다시 봄. 계속 새로 뜨는 때에도 끝나게 함
    private static let maximumPassCount = 5

    let control: any SlowedProcessControl
    private var slowedProcesses: SlowedProcesses?
    private var userID: uid_t?

    init(control: any SlowedProcessControl) { self.control = control }

    mutating func remember(_ slowedProcesses: SlowedProcesses?, ofUser userID: uid_t) {
        self.slowedProcesses = slowedProcesses
        self.userID = userID
    }

    mutating func restoreAll() {
        guard let slowedProcesses, let userID else { return }
        self.slowedProcesses = nil
        for _ in 0..<Self.maximumPassCount {
            let toRestore = control.processes.filter { $0.isSlowed && $0.node.userID == userID && slowedProcesses.contains($0) }
            if toRestore.filter({ control.restore($0.identity) }).isEmpty { break }
        }
    }
}
