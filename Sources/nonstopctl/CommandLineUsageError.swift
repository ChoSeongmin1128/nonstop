import Foundation

enum CommandLineUsageError: LocalizedError, Equatable {
    case unknownAction(String)
    case unknownOption(String)
    case missingOption(String)
    case missingValue(String)
    case unreadableValue(String, String)
    case conflictingOptions(String, String)

    var errorDescription: String? {
        switch self {
        case .unknownAction(let name): "알 수 없는 명령: \(name)"
        case .unknownOption(let name): "알 수 없는 옵션: \(name)"
        case .missingOption(let name): "필요한 옵션: \(name)"
        case .missingValue(let name): "값이 필요한 옵션: \(name)"
        case .unreadableValue(let name, let value): "읽을 수 없는 값: \(name) \(value)"
        case .conflictingOptions(let first, let second): "함께 쓸 수 없는 옵션: \(first), \(second)"
        }
    }
}
