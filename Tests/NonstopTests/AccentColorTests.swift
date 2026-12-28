import AppKit
import Testing
@testable import Nonstop

@MainActor
struct AccentColorTests {
    private struct AssetColorSet: Decodable {
        struct Entry: Decodable {
            struct Appearance: Decodable { let value: String }
            struct Color: Decodable { let components: [String: String] }
            let appearances: [Appearance]?
            let color: Color
        }
        let colors: [Entry]
    }

    private func components(of color: NSColor, in appearance: NSAppearance.Name) -> [Int] {
        var resolved = color
        NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance { resolved = color.usingColorSpace(.sRGB)! }
        return [resolved.redComponent, resolved.greenComponent, resolved.blueComponent].map { Int(($0 * 255).rounded()) }
    }

    private func luminance(_ components: [Int]) -> Double {
        let linear = components.map { value in
            let fraction = Double(value) / 255
            return fraction <= 0.04045 ? fraction / 12.92 : pow((fraction + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    @Test func textOnAccentGreenIsReadable() {
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            let luminances = [NSColor.accentGreen, .textOnAccentGreen].map { luminance(components(of: $0, in: appearance)) }.sorted()
            #expect((luminances[1] + 0.05) / (luminances[0] + 0.05) >= 4.5)
        }
    }

    @Test func assetCatalogUsesTheSameGreen() throws {
        let file = URL(filePath: #filePath).appending(path: "../../../Resources/Assets.xcassets/AccentColor.colorset/Contents.json").standardized
        for entry in try JSONDecoder().decode(AssetColorSet.self, from: Data(contentsOf: file)).colors {
            let assetComponents = ["red", "green", "blue"].map { Int(entry.color.components[$0]!.dropFirst(2), radix: 16)! }
            #expect(assetComponents == components(of: .accentGreen, in: entry.appearances == nil ? .aqua : .darkAqua))
        }
    }
}
