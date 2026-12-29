import Foundation

// 심볼릭 링크(Homebrew 등)로 실행하면 Bundle.main이 앱이 아니어서 번역을 찾지 못함
func relaunchFromAppIfRunThroughSymbolicLink() {
    guard let path = Bundle.main.executablePath, (try? FileManager.default.destinationOfSymbolicLink(atPath: path)) != nil,
          let realPath = realpath(path, nil) else { return }
    defer { free(realPath) }
    execv(realPath, CommandLine.unsafeArgv)
}
