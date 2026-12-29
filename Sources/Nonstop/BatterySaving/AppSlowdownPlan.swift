import Darwin
import NonstopCore

struct AppSlowdownPlan {
    var userID = getuid()
    var nonstopPID = getpid()
    var identifiersOfAppsNeverSlowed: Set<String> = []
    // 에이전트가 켜 둔 동안, 그 명령을 실행한 프로세스들
    var callingProcessesOfAgents: Set<ProcessIdentity> = []

    func processesToSlow(in snapshot: ProcessSnapshot, appAtPath: (String) -> AppBundle) -> [RunningProcess] {
        let callingProcesses = snapshot.running(callingProcessesOfAgents)
        let pathsOfAgentApps = Set(callingProcesses.compactMap(snapshot.appPath))
        let topmostPIDsNeverSlowed = Set(callingProcesses.map(\.identity.pid) + [nonstopPID])
        return snapshot.processes.filter { process in
            guard process.node.userID == userID, !process.isAppExtension, let appPath = snapshot.appPath(of: process), !pathsOfAgentApps.contains(appPath) else { return false }
            let identifier = appAtPath(appPath).identifier
            return identifier != NonstopBundleIdentifier.app && !identifiersOfAppsNeverSlowed.contains(identifier)
                && topmostPIDsNeverSlowed.isDisjoint(with: snapshot.pidAndAncestors(of: process))
        }
    }
}
