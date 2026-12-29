import Foundation

enum HelperConnectionError: LocalizedError {
    case notConnected

    var errorDescription: String? { String(localized: "백그라운드 도우미에 연결할 수 없습니다.") }
}
