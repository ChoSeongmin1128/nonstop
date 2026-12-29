import Foundation

// 낮춘 밝기는 앱이 죽어도 저절로 돌아오지 않으므로, 낮추기 전 값을 파일에 두고 다음에 열 때 되돌림
struct BrightnessBeforeDarkening: Codable, Equatable {
    var builtInDisplay: Float?
    var externalMonitors: [String: Int] = [:]
    var turnedOffMonitors: Set<String>?

    var isEmpty: Bool { builtInDisplay == nil && externalMonitors.isEmpty }

    // 예전 버전이 저장한 파일에는 껐는지가 없으므로 껐던 것으로 봄
    func wasTurnedOff(_ monitorID: String) -> Bool { turnedOffMonitors?.contains(monitorID) ?? true }

    mutating func forget(_ monitorID: String) {
        externalMonitors[monitorID] = nil
        turnedOffMonitors?.remove(monitorID)
    }
}

struct BrightnessFile {
    static let defaultURL = URL.applicationSupportDirectory.appending(path: "Nonstop/brightness-before-darkening.json")

    var url = defaultURL

    func load() -> BrightnessBeforeDarkening {
        (try? JSONDecoder().decode(BrightnessBeforeDarkening.self, from: Data(contentsOf: url))) ?? BrightnessBeforeDarkening()
    }

    // 돌려주는 값은 저장했는지임. 저장하지 못한 밝기를 낮추면 되돌릴 수 없음
    @discardableResult
    func save(_ brightness: BrightnessBeforeDarkening) -> Bool {
        guard !brightness.isEmpty else {
            try? FileManager.default.removeItem(at: url)
            return true
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(brightness).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
