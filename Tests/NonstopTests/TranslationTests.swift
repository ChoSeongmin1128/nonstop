import Foundation
import Testing

struct TranslationTests {
    private static let languages = ["en", "ja", "ko", "zh-Hans"]

    @Test func catalogHasExactlyTheStringsUsedInCode() throws {
        let uses = try StringsUsedInCode.extracted.get().all
        let catalog = try StringCatalog(named: "Localizable")
        let usedKeys = Set(uses.map(\.key)), catalogKeys = Set(catalog.strings.keys)
        #expect(usedKeys.count > 100)
        #expect(usedKeys.subtracting(catalogKeys).sorted() == [], "카탈로그에 없음")
        #expect(catalogKeys.subtracting(usedKeys).sorted() == [], "코드에서 쓰지 않음")
        for use in uses {
            // 번역을 못 찾을 때 나오는 원문이 카탈로그의 한국어와 같아야 함
            let korean = catalog.strings[use.key]?.localizations?["ko"]?.stringUnit?.value
            #expect(korean.map(withoutPositions) == withoutPositions(use.value ?? use.key), "\(use.key)")
        }
    }

    @Test(arguments: ["Localizable", "InfoPlist"])
    func everyStringIsTranslatedWithTheSamePlaceholders(catalogName: String) throws {
        let catalog = try StringCatalog(named: catalogName)
        #expect(catalog.sourceLanguage == "ko")
        for (key, entry) in catalog.strings {
            let localizations = entry.localizations ?? [:]
            #expect(localizations.keys.sorted() == Self.languages, "\(key)")
            let koreanPlaceholders = try placeholders(in: #require(localizations["ko"]?.stringUnit, "\(key)").value)
            for (language, localization) in localizations {
                #expect(!localization.units.isEmpty, "\(language) \(key)")
                for unit in localization.units {
                    #expect(unit.state == "translated" && !unit.value.isEmpty, "\(language) \(key)")
                    #expect(placeholders(in: unit.value) == koreanPlaceholders, "\(language) \(key): \(unit.value)")
                }
                if let plural = localization.variations?.plural { #expect(plural["other"] != nil, "\(language) \(key)") }
            }
        }
    }

    @Test func noKoreanTextIsLeftOutOfTranslation() throws {
        let usesByFile = try StringsUsedInCode.extracted.get().usesByFile
        // 여기의 한국어는 화면에 보이는 글이 아니라 입력한 글에서 찾는 말과 기록에 적는 말임
        for file in StringsUsedInCode.sourceFiles(in: "Sources") where file.lastPathComponent != "EndTimeText+TypedText.swift" && !file.path.contains("/Troubleshooting/") {
            let translatedLines = Dictionary(grouping: usesByFile[file.path] ?? [], by: \.location.startingLine)
            var isInsideTranslatedBlock = false
            for (index, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
                let uses = translatedLines[index + 1] ?? []
                if line.contains("\"\"\"") {
                    isInsideTranslatedBlock = !isInsideTranslatedBlock && !uses.isEmpty
                    continue
                }
                if isInsideTranslatedBlock || line.contains("logger.") || line.contains(".note(") { continue }
                let koreanLiterals = stringLiterals(in: line).filter { !$0.isDefaultValueOrComment && hasKorean($0.text) }
                #expect(koreanLiterals.count <= uses.filter { hasKorean($0.key) }.count, "\(file.lastPathComponent):\(index + 1) \(line)")
            }
        }
    }

    @Test func appDeclaresEveryLanguageAndFallsBackToEnglish() throws {
        let infoPlist = try #require(NSDictionary(contentsOf: packageFolder.appending(path: "Resources/Info.plist")))
        #expect((infoPlist["CFBundleLocalizations"] as? [String])?.sorted() == Self.languages)
        #expect(infoPlist["CFBundleDevelopmentRegion"] as? String == "en")
        for key in try StringCatalog(named: "InfoPlist").strings.keys { #expect(infoPlist[key] != nil, "\(key)") }
    }

    @Test func compiledEnglishFollowsItsPluralsAndWordOrder() throws {
        let folder = makeTemporaryTestFolder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let catalog = packageFolder.appending(path: "Resources/Localizable.xcstrings")
        let compiler = try Process.run(URL(filePath: "/usr/bin/xcrun"), arguments: ["xcstringstool", "compile", catalog.path, "--output-directory", folder.path])
        compiler.waitUntilExit()
        let english = try #require(Bundle(url: folder.appending(path: "en.lproj")))
        #expect(String(localized: "\(1)일", bundle: english, locale: Locale(identifier: "en_US")) == "1 day")
        #expect(String(localized: "\(30)일", bundle: english, locale: Locale(identifier: "en_US")) == "30 days")
        #expect(String(localized: "\("tomorrow") \("12:50 AM")", bundle: english) == "12:50 AM tomorrow")
    }

    private func hasKorean(_ text: String) -> Bool { text.contains(/[가-힣]/) }

    private func withoutPositions(_ text: String) -> String { text.replacing(/%\d+\$/, with: "%") }

    // 자리의 순번과 종류. %1$@처럼 순번이 없으면 나온 차례를 씀
    private func placeholders(in text: String) -> [Int: String] {
        var found: [Int: String] = [:], nextPosition = 1
        for match in text.matches(of: /%(?:%|(?:(\d+)\$)?(@|[a-z]+)?)/) where match.0 != "%%" {
            found[match.1.flatMap { Int($0) } ?? nextPosition] = String(match.2 ?? "잘못된 %")
            nextPosition += 1
        }
        return found
    }

    private struct Literal {
        let text: String
        let isDefaultValueOrComment: Bool
    }

    // 한 줄에 든 문자열을 \(...) 안의 것까지 나눔
    private func stringLiterals(in line: String) -> [Literal] {
        var literals: [Literal] = [], rest = Substring(line)
        func readCode(untilClosingParenthesis: Bool) {
            var depth = 0, code = ""
            while let character = rest.popFirst() {
                if character == "\"" { readLiteral(after: code); code = ""; continue }
                if character == "/", rest.first == "/" { rest = ""; return }
                if character == "(" { depth += 1 }
                if character == ")" {
                    if untilClosingParenthesis, depth == 0 { return }
                    depth -= 1
                }
                code.append(character)
            }
        }
        func readLiteral(after code: String) {
            var text = ""
            while let character = rest.popFirst(), character != "\"" {
                guard character == "\\" else { text.append(character); continue }
                if rest.popFirst() == "(" { readCode(untilClosingParenthesis: true) }
            }
            literals.append(Literal(text: text, isDefaultValueOrComment: code.hasSuffix("defaultValue: ") || code.hasSuffix("comment: ")))
        }
        readCode(untilClosingParenthesis: false)
        return literals
    }
}
