import Foundation

public extension Error {
    // 설명 글에는 홈 폴더 경로처럼 사람을 알 수 있는 것이 들어갈 수 있어, 종류와 번호만 남김
    var logText: String {
        let error = self as NSError
        let cause = (error.userInfo[NSUnderlyingErrorKey] as? NSError).map { " (\($0.domain) \($0.code))" } ?? ""
        return "\(error.domain) \(error.code)\(cause)"
    }
}
