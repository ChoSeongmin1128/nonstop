import Darwin
import NonstopCore

// 프로세스마다 어느 앱의 일인지. macOS가 스스로 하는 일과 앱에 속하지 않은 프로세스는 없음
struct ProcessApps {
    private let appPathsByPID: [pid_t: String]

    init(_ processes: [RunningProcess], ancestorsByPID: [pid_t: [pid_t]]) {
        let processesByPID = Dictionary(processes.map { ($0.identity.pid, $0) }) { first, _ in first }
        // 터미널에서 다른 앱을 띄웠으면 터미널의 일로 봄
        func topmostAppPath(startingAt pid: pid_t) -> String? {
            ([pid] + (ancestorsByPID[pid] ?? [])).reversed().lazy.compactMap { processesByPID[$0] }.first { $0.pathOfOutermostApp != nil && !$0.isPartOfMacOS }?.pathOfOutermostApp
        }
        appPathsByPID = processesByPID.compactMapValues { process in
            let pid = process.identity.pid
            if let path = topmostAppPath(startingAt: pid) { return path }
            let topmostPID = ancestorsByPID[pid]?.last ?? pid
            let responsiblePIDs = [process.responsiblePID, processesByPID[topmostPID]?.responsiblePID].compactMap(\.self)
            return responsiblePIDs.lazy.compactMap(topmostAppPath).first
        }
    }

    func appPath(of pid: pid_t) -> String? { appPathsByPID[pid] }
}
