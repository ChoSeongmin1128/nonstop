import Foundation

// "내일 [오전 10:00]까지"처럼 입력 칸이 든 문장을 언어의 어순대로 나눈 조각
enum CustomEndSentencePart: Hashable {
    case day
    case timeField
    case words(String)

    private static let dayMark: Character = "\u{1}", timeFieldMark: Character = "\u{2}"

    static var allInOrder: [Self] {
        parts(of: String(localized: "\(String(dayMark)) \(String(timeFieldMark))까지", comment: "끝나는 날과 시각 입력 칸. 예: 내일 [오전 10:00]까지"))
    }

    static func parts(of sentence: String) -> [Self] {
        var parts: [Self] = [], words = ""
        func finishWords() {
            let trimmedWords = words.trimmingCharacters(in: .whitespaces)
            if !trimmedWords.isEmpty { parts.append(.words(trimmedWords)) }
            words = ""
        }
        for character in sentence {
            switch character {
            case dayMark: finishWords(); parts.append(.day)
            case timeFieldMark: finishWords(); parts.append(.timeField)
            default: words.append(character)
            }
        }
        finishWords()
        return parts
    }
}
