import Foundation

extension [String] {
    public var listText: String {
        dropFirst().reduce(first ?? "") { String(localized: "\($0), \($1)", comment: "여러 항목을 쉼표로 이음. 예: 수동, 2시간") }
    }
}
