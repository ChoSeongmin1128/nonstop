import Observation

@MainActor
@Observable
final class AppUsageList {
    struct AppUsage: Identifiable, Equatable {
        var app: AppBundle
        // CPU 하나를 계속 쓴 것이 1임
        var averageCPUUsage: Double?
        var isUsedByAgent = false

        var id: String { app.identifier }
    }

    private(set) var apps: [AppUsage] = []
    @ObservationIgnored var measureNow: () -> Void = {}

    func show(_ newApps: [AppUsage]) {
        let sortedApps = newApps.sorted { left, right in
            let leftUsage = left.averageCPUUsage ?? 0, rightUsage = right.averageCPUUsage ?? 0
            return leftUsage == rightUsage ? left.app.name.localizedStandardCompare(right.app.name) == .orderedAscending : leftUsage > rightUsage
        }
        if sortedApps != apps { apps = sortedApps }
    }
}
