import NonstopCore

@MainActor
final class FakeSlowdownReportReceiver {
    private(set) var reports: [SlowedProcesses?] = []
    var repliesAtOnce = true
    private var unfinishedReports: [(Bool) -> Void] = []

    func receive(_ slowedProcesses: SlowedProcesses?, onFinish: @escaping (Bool) -> Void) {
        reports.append(slowedProcesses)
        if repliesAtOnce { onFinish(true) } else { unfinishedReports.append(onFinish) }
    }

    func finishReport(isReported: Bool) { unfinishedReports.removeFirst()(isReported) }
}
