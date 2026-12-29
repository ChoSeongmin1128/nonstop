import Foundation
import NonstopCore

struct SlowedProcessesFile {
    static let defaultURL = URL.applicationSupportDirectory.appending(path: "Nonstop/slowed-processes.json")

    var url = defaultURL

    func load() -> SlowedProcesses? { try? JSONDecoder().decode(SlowedProcesses.self, from: Data(contentsOf: url)) }

    // 돌려주는 값은 저장했는지임. 적지 못한 프로세스를 느리게 하면 되돌리지 못할 수 있음
    func save(_ slowedProcesses: SlowedProcesses) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(slowedProcesses).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    func remove() { try? FileManager.default.removeItem(at: url) }
}
