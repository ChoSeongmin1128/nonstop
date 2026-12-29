import Foundation

struct StringCatalog: Decodable {
    struct Entry: Decodable {
        let localizations: [String: Localization]?
    }

    struct Localization: Decodable {
        struct StringUnit: Decodable { let state: String, value: String }
        struct Variations: Decodable { let plural: [String: Localization] }

        let stringUnit: StringUnit?
        let variations: Variations?

        // 영어처럼 수에 따라 갈리면 여러 개임
        var units: [StringUnit] { stringUnit.map { [$0] } ?? variations?.plural.values.flatMap(\.units) ?? [] }
    }

    let sourceLanguage: String
    let strings: [String: Entry]

    init(named name: String) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: packageFolder.appending(path: "Resources/\(name).xcstrings")))
    }
}

let packageFolder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
