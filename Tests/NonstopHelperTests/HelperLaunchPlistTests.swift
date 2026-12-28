import NonstopCore
import Foundation
import Testing

struct HelperLaunchPlistTests {
    private static let resourcesFolder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "Resources")

    private func plist(named name: String) throws -> [String: Any] {
        let data = try Data(contentsOf: Self.resourcesFolder.appending(path: name))
        return try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    @Test func identifiersMatchTheCode() throws {
        let helper = try plist(named: "\(NonstopBundleIdentifier.helper).plist")
        #expect(helper["Label"] as? String == NonstopBundleIdentifier.helper)
        #expect(helper["MachServices"] as? [String: Bool] == [NonstopBundleIdentifier.helper: true])
        #expect(helper["BundleProgram"] as? String == "Contents/MacOS/NonstopHelper")
        #expect(helper["RunAtLoad"] as? Bool == true)
        #expect(helper["KeepAlive"] as? [String: Bool] == ["SuccessfulExit": false])
        #expect(helper["AssociatedBundleIdentifiers"] as? [String] == [NonstopBundleIdentifier.app])
        #expect(try plist(named: "Info.plist")["CFBundleIdentifier"] as? String == NonstopBundleIdentifier.app)
    }
}
