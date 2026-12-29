import AppKit
import NonstopCore
import Observation

@MainActor
final class AppSlowdownController {
    struct FollowedState: Equatable, Sendable {
        var isSavingBattery = false
        var identifiersOfAppsNeverSlowed: Set<String> = []
        var callingProcessesOfAgents: Set<ProcessIdentity> = []
    }

    static let checkInterval = Duration.seconds(5 * 60)
    private static let checkTolerance = Duration.seconds(30)
    // 목록을 읽은 뒤 새로 뜬 하위 프로세스가 있으면 다시 봄. 계속 새로 뜨는 때에도 끝나게 함
    private static let maximumPassCount = 5

    private let processControl: any ProcessControl
    private let file: SlowedProcessesFile
    private let appUsageList: AppUsageList
    private let readApp: (String) -> AppBundle
    private let findInstalledApp: (String) -> AppBundle?
    private let now: () -> Date
    private let reportToHelper: (SlowedProcesses?, @escaping (_ isReported: Bool) -> Void) -> Void
    private let uptime: () -> TimeInterval
    private var appsByPath: [String: AppBundle] = [:]
    private var state = FollowedState()
    private var slowedProcesses: SlowedProcesses?
    private var lastReport: SlowedProcesses?
    private var reportCount = 0
    private var identitiesKnownToHelper: Set<ProcessIdentity> = []
    private var usageMeter = AppUsageMeter()
    private var isQuitting = false

    init(
        processControl: any ProcessControl = MacProcessControl(),
        file: SlowedProcessesFile = SlowedProcessesFile(),
        appUsageList: AppUsageList,
        readApp: @escaping (String) -> AppBundle = AppBundle.init(path:),
        findInstalledApp: @escaping (String) -> AppBundle? = { AppBundle(installedWithIdentifier: $0) },
        now: @escaping () -> Date = { .now },
        uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
        reportToHelper: @escaping (SlowedProcesses?, @escaping (_ isReported: Bool) -> Void) -> Void
    ) {
        self.processControl = processControl
        self.file = file
        self.appUsageList = appUsageList
        self.readApp = readApp
        self.findInstalledApp = findInstalledApp
        self.now = now
        self.uptime = uptime
        self.reportToHelper = reportToHelper
        slowedProcesses = file.load()
        restoreOrSlowApps()
        appUsageList.measureNow = { [weak self] in self?.check() }
    }

    func startFollowing(_ model: AppModel) {
        Task { [weak self] in
            for await state in Observations({
                FollowedState(
                    isSavingBattery: model.status.isSavingBattery, identifiersOfAppsNeverSlowed: model.settings.identifiersOfAppsNeverSlowed,
                    callingProcessesOfAgents: Set(model.status.callingProcessesOfAgents.values.joined())
                )
            }) { self?.change(to: state) }
        }
        Task { [weak self] in
            while self != nil {
                self?.check()
                try? await Task.sleep(for: Self.checkInterval, tolerance: Self.checkTolerance, clock: .suspending)
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restoreOrSlowApps() }
        }
    }

    func change(to newState: FollowedState) {
        guard newState != state else { return }
        let isSavingBatteryChanged = newState.isSavingBattery != state.isSavingBattery
        state = newState
        restoreOrSlowApps()
        if isSavingBatteryChanged { TroubleshootingLog.shared.note(.slowdown, "\(newState.isSavingBattery ? "느리게 하기 시작" : "되돌림"). 느린 프로세스 \(slowedProcesses?.identities.count ?? 0)개") }
        showApps(in: ProcessSnapshot(processControl.processes))
    }

    func check() {
        restoreOrSlowApps()
        let snapshot = ProcessSnapshot(processControl.processes)
        usageMeter.measure(snapshot, uptime: uptime()) { snapshot.appPath(of: $0).map { app(atPath: $0).identifier } }
        showApps(in: snapshot)
    }

    func restoreBeforeQuitting() {
        isQuitting = true
        restoreOrSlowApps()
    }

    private var slowsApps: Bool { state.isSavingBattery && !isQuitting }

    private func restoreOrSlowApps() {
        guard slowsApps || slowedProcesses != nil else { return }
        var slowed = slowedProcesses ?? SlowedProcesses(beganAt: now())
        var unknownToHelper: Set<ProcessIdentity> = []
        for _ in 0..<Self.maximumPassCount { if !restoreOrSlowRunningProcesses(&slowed, &unknownToHelper) { break } }
        slowedProcesses = slowsApps || !slowed.identities.isEmpty ? slowed : nil
        // 느리게 하지 못했거나 이미 되돌린 것은 다시 열 때 건드리지 않게 뺌
        if slowedProcesses == nil { file.remove() } else if slowed != file.load() { _ = file.save(slowed) }
        report(slowedProcesses?.adding(unknownToHelper)) { [weak self] in
            if !unknownToHelper.isEmpty { self?.restoreOrSlowApps() }
        }
    }

    // 앱이 갑자기 끝나도 도우미가 되돌릴 수 있도록, 도우미가 받았다고 답한 프로세스만 느리게 함
    private func report(_ slowedProcesses: SlowedProcesses?, onSuccess: @escaping () -> Void) {
        guard slowedProcesses != lastReport else { return }
        lastReport = slowedProcesses
        identitiesKnownToHelper.formIntersection(slowedProcesses?.identities ?? [])
        reportCount += 1
        let reportNumber = reportCount
        reportToHelper(slowedProcesses) { [weak self] isReported in
            guard let self, reportNumber == reportCount else { return }
            guard isReported else { return lastReport = nil }
            identitiesKnownToHelper = slowedProcesses?.identities ?? []
            onSuccess()
        }
    }

    // 돌려주는 값은 바뀐 프로세스가 있는지임
    private func restoreOrSlowRunningProcesses(_ slowed: inout SlowedProcesses, _ unknownToHelper: inout Set<ProcessIdentity>) -> Bool {
        let snapshot = ProcessSnapshot(processControl.processes)
        let processesToSlow = slowsApps ? plan.processesToSlow(in: snapshot, appAtPath: app) : []
        let identitiesToSlow = Set(processesToSlow.map(\.identity))
        let slowedByNonstop = snapshot.processes.filter(slowed.contains)
        let toRestore = slowedByNonstop.filter { !identitiesToSlow.contains($0.identity) }
        let notYetSlowed = processesToSlow.filter { !$0.isSlowed }
        let toSlow = notYetSlowed.filter { identitiesKnownToHelper.contains($0.identity) }
        unknownToHelper = Set(notYetSlowed.map(\.identity)).subtracting(identitiesKnownToHelper)
        let saved = slowed
        slowed.identities = Set((slowedByNonstop + toSlow).map(\.identity))
        let isSaved = slowed == saved || file.save(slowed)
        let restored = toRestore.filter { processControl.setSlowed(false, for: $0.identity) }
        let notSlowed = toSlow.filter { !isSaved || !processControl.setSlowed(true, for: $0.identity) }
        slowed.identities.subtract((restored + notSlowed).map(\.identity))
        return !restored.isEmpty || notSlowed.count < toSlow.count
    }

    private var plan: AppSlowdownPlan {
        AppSlowdownPlan(identifiersOfAppsNeverSlowed: state.identifiersOfAppsNeverSlowed, callingProcessesOfAgents: state.callingProcessesOfAgents)
    }

    private func showApps(in snapshot: ProcessSnapshot) {
        let averageCPUUsageByApp = usageMeter.averageCPUUsageByApp()
        let identifiersUsedByAgents = Set(snapshot.running(state.callingProcessesOfAgents).compactMap(snapshot.appPath).map { app(atPath: $0).identifier })
        let slowableProcesses = AppSlowdownPlan().processesToSlow(in: snapshot, appAtPath: app)
        var apps = Dictionary(slowableProcesses.compactMap(snapshot.appPath).map(app).map { ($0.identifier, $0) }) { first, _ in first }
        for app in appsByPath.values where averageCPUUsageByApp?[app.identifier] ?? 0 > 0 && app.identifier != NonstopBundleIdentifier.app { apps[app.identifier] = apps[app.identifier] ?? app }
        for identifier in state.identifiersOfAppsNeverSlowed where apps[identifier] == nil { apps[identifier] = findInstalledApp(identifier) }
        appUsageList.show(apps.values.map { app in
            AppUsageList.AppUsage(app: app, averageCPUUsage: averageCPUUsageByApp.map { $0[app.identifier] ?? 0 }, isUsedByAgent: identifiersUsedByAgents.contains(app.identifier))
        })
    }

    private func app(atPath path: String) -> AppBundle {
        if let app = appsByPath[path] { return app }
        let app = readApp(path)
        appsByPath[path] = app
        return app
    }
}
