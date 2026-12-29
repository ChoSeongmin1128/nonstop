import Foundation
import NonstopCore

// 잰 때마다 그 사이에 쓴 양을 앱별로 더해 두고, 지난 1시간 것만 남김. 시각은 맥이 잠든 시간을 뺀 것임
struct AppUsageMeter {
    static let measuredTime: TimeInterval = 60 * 60

    private struct Interval {
        let start: TimeInterval
        let end: TimeInterval
        let cpuSecondsByApp: [String: TimeInterval]
    }

    private struct Measured {
        let cpuSeconds: TimeInterval
        let appIdentifier: String?
        let ancestors: Set<ProcessIdentity>
    }

    private var lastMeasurement: (uptime: TimeInterval, processes: [ProcessIdentity: Measured])?
    private var intervals: [Interval] = []

    mutating func measure(_ snapshot: ProcessSnapshot, uptime: TimeInterval, appIdentifier: (RunningProcess) -> String?) {
        let identitiesByPID = Dictionary(snapshot.processes.map { ($0.identity.pid, $0.identity) }) { first, _ in first }
        let processes = Dictionary(snapshot.processes.map { process in
            let ancestors = Set(snapshot.pidAndAncestors(of: process).dropFirst().compactMap { identitiesByPID[$0] })
            return (process.identity, Measured(cpuSeconds: process.cpuSeconds, appIdentifier: appIdentifier(process), ancestors: ancestors))
        }) { first, _ in first }
        defer { lastMeasurement = (uptime, processes) }
        guard let lastMeasurement, uptime > lastMeasurement.uptime else { return }
        intervals.removeAll { $0.end <= uptime - Self.measuredTime }
        intervals.append(Interval(start: lastMeasurement.uptime, end: uptime, cpuSecondsByApp: Self.cpuSecondsByApp(from: lastMeasurement.processes, to: processes)))
    }

    // CPU 하나를 계속 쓴 것이 1임(활성 상태 보기의 100%). 아직 잰 것이 없으면 없음
    func averageCPUUsageByApp() -> [String: Double]? {
        let measuredSeconds = intervals.reduce(0) { $0 + $1.end - $1.start }
        guard measuredSeconds > 0 else { return nil }
        return intervals.reduce(into: [:]) { usage, interval in
            for (app, cpuSeconds) in interval.cpuSecondsByApp { usage[app, default: 0] += cpuSeconds / measuredSeconds }
        }
    }

    private static func cpuSecondsByApp(from old: [ProcessIdentity: Measured], to new: [ProcessIdentity: Measured]) -> [String: TimeInterval] {
        var cpuSeconds: [String: TimeInterval] = [:]
        for (identity, process) in new {
            if let app = process.appIdentifier { cpuSeconds[app, default: 0] += process.cpuSeconds - (old[identity]?.cpuSeconds ?? 0) }
        }
        // 끝난 프로세스가 전에 쓴 양은 남아 있는 상위 프로세스의 값에 다시 더해지므로 뺌
        for (identity, process) in old where new[identity] == nil {
            if let app = process.appIdentifier, process.ancestors.contains(where: { new[$0] != nil }) { cpuSeconds[app, default: 0] -= process.cpuSeconds }
        }
        return cpuSeconds.mapValues { max($0, 0) }
    }
}
