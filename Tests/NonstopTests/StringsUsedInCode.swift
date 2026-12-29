import Foundation

// 컴파일러가 뽑은, 코드에서 번역을 찾는 글. 글자 비교로 찾으면 %@와 %lld를 구분할 수 없음
struct StringsUsedInCode {
    struct Use: Decodable {
        struct Location: Decodable { let startingLine: Int }

        let key: String
        let value: String?
        let location: Location
    }

    private struct ExtractedFile: Decodable {
        let source: String
        let tables: [String: [Use]]
    }

    struct ToolFailure: Error { let output: String }

    private(set) var usesByFile: [String: [Use]] = [:]

    static let extracted = Result { try StringsUsedInCode() }

    private init() throws {
        // 함께 쓰는 시험 폴더는 다른 시험 프로세스가 시작하면서 지울 수 있음
        let folder = FileManager.default.temporaryDirectory.appending(path: "NonstopStringsUsedInCode-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let minimumMacOS = try Self.minimumMacOS()
        // 이름이 같은 파일(main.swift)이 서로 덮어쓰지 않도록 모듈마다 폴더를 나눔
        for module in ["NonstopCore", "Nonstop", "nonstopctl"] {
            let output = folder.appending(path: module)
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            try Self.compile(module, into: output, modulesFolder: folder, minimumMacOS: minimumMacOS)
            for file in try FileManager.default.contentsOfDirectory(at: output, includingPropertiesForKeys: nil) where file.pathExtension == "stringsdata" {
                let extracted = try JSONDecoder().decode(ExtractedFile.self, from: Data(contentsOf: file))
                usesByFile[URL(filePath: extracted.source).path] = extracted.tables.values.flatMap(\.self)
            }
        }
    }

    var all: [Use] { usesByFile.values.flatMap(\.self) }

    static func sourceFiles(in folder: String) -> [URL] {
        FileManager.default.enumerator(at: packageFolder.appending(path: folder), includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }

    private static func minimumMacOS() throws -> String {
        let manifest = try String(contentsOf: packageFolder.appending(path: "Package.swift"), encoding: .utf8)
        guard let match = manifest.firstMatch(of: /\.macOS\("([\d.]+)"\)/) else { throw ToolFailure(output: "Package.swift에서 최소 macOS를 찾지 못함") }
        return String(match.1)
    }

    // Sparkle.framework는 시험 번들 옆에 만들어짐
    private static var folderOfBuiltFrameworks: URL { Bundle(for: TestBundleMarker.self).bundleURL.deletingLastPathComponent() }

    private static func compile(_ module: String, into output: URL, modulesFolder: URL, minimumMacOS: String) throws {
        #if arch(arm64)
        let architecture = "arm64"
        #else
        let architecture = "x86_64"
        #endif
        let compiler = Process(), pipe = Pipe()
        compiler.executableURL = URL(filePath: "/usr/bin/xcrun")
        compiler.currentDirectoryURL = output
        compiler.arguments = [
            "swiftc", "-c", "-Onone", "-enable-batch-mode", "-j4", "-swift-version", "6", "-target", "\(architecture)-apple-macos\(minimumMacOS)", "-module-name", module,
            "-I", modulesFolder.path, "-F", folderOfBuiltFrameworks.path, "-emit-localized-strings", "-emit-localized-strings-path", output.path,
        ] + (module == "NonstopCore" ? ["-parse-as-library", "-emit-module", "-emit-module-path", modulesFolder.appending(path: "NonstopCore.swiftmodule").path] : [])
            + sourceFiles(in: "Sources/\(module)").map(\.path)
        compiler.standardOutput = pipe
        compiler.standardError = pipe
        try compiler.run()
        let printed = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        compiler.waitUntilExit()
        guard compiler.terminationStatus == 0 else { throw ToolFailure(output: printed) }
    }
}

private final class TestBundleMarker {}
