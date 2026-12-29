// appcast.xml이 이 DMG를 가리키고, 앱에 든 공개키로 서명이 맞는지 검사함
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("appcast 검사 실패: \(message)\n".utf8))
    exit(1)
}

let arguments = CommandLine.arguments.dropFirst().map { $0 }
guard arguments.count == 4 else { fail("사용법: check-appcast.swift <appcast.xml> <DMG> <앱의 Info.plist> <DMG 주소>") }
let appcast = try XMLDocument(contentsOf: URL(filePath: arguments[0]))
let dmg = try Data(contentsOf: URL(filePath: arguments[1]))
let appInfo = try PropertyListSerialization.propertyList(from: Data(contentsOf: URL(filePath: arguments[2])), format: nil) as? [String: Any] ?? [:]

let items = try appcast.nodes(forXPath: "/rss/channel/item").compactMap { $0 as? XMLElement }
guard items.count == 1, let item = items.first else { fail("항목이 하나가 아님(\(items.count)개)") }
guard let enclosure = item.elements(forName: "enclosure").first else { fail("enclosure 없음") }

func expect(_ name: String, _ expected: String?, _ actual: String?) {
    guard let expected, expected == actual else { fail("\(name)이 \(actual ?? "없음")(필요한 값 \(expected ?? "없음"))") }
}
expect("sparkle:version", appInfo["CFBundleVersion"] as? String, item.elements(forName: "sparkle:version").first?.stringValue)
expect("sparkle:shortVersionString", appInfo["CFBundleShortVersionString"] as? String, item.elements(forName: "sparkle:shortVersionString").first?.stringValue)
expect("sparkle:minimumSystemVersion", appInfo["LSMinimumSystemVersion"] as? String, item.elements(forName: "sparkle:minimumSystemVersion").first?.stringValue)
expect("주소", arguments[3], enclosure.attribute(forName: "url")?.stringValue)
expect("크기", String(dmg.count), enclosure.attribute(forName: "length")?.stringValue)
if item.elements(forName: "description").first?.stringValue?.isEmpty ?? true { fail("릴리스 노트 없음") }

guard let signature = enclosure.attribute(forName: "sparkle:edSignature")?.stringValue.flatMap({ Data(base64Encoded: $0) }) else { fail("서명 없음") }
guard let publicKeyData = (appInfo["SUPublicEDKey"] as? String).flatMap({ Data(base64Encoded: $0) }) else { fail("앱에 SUPublicEDKey 없음") }
guard try Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData).isValidSignature(signature, for: dmg) else { fail("DMG 서명이 앱의 SUPublicEDKey와 맞지 않음") }
print("appcast 검사 통과")
