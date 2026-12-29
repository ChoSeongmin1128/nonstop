import Foundation
import NonstopCore
import os

// macOS의 로그는 몇 시간 만에 지워질 수 있어(12-29 이 맥에서 5시간), 문제를 나중에 찾을 수 있게 앱의 폴더에도 하루 한 파일로 남김.
// 창 제목, 앱과 에이전트의 이름, Wi-Fi 이름은 적지 않음
final class TroubleshootingLog: Sendable {
    enum Topic: String {
        case app = "앱", onOff = "켜짐", screen = "화면", monitor = "모니터", helper = "도우미", update = "업데이트", slowdown = "느린 앱"
    }

    static let shared = TroubleshootingLog()
    static let defaultFolder = URL.applicationSupportDirectory.appending(path: "Nonstop/Logs", directoryHint: .isDirectory)

    private struct Destination {
        var folder: URL
        var numberOfDaysToKeep: Int?
        var openFile: (name: String, handle: FileHandle)?
    }

    private static let logger = Logger(subsystem: NonstopBundleIdentifier.app, category: "TroubleshootingLog")
    private static let fileExtension = "log"

    // 시작하기 전에는 파일에 적지 않음. 시험이 사용자의 기록에 섞이지 않게 함
    private let destination = OSAllocatedUnfairLock<Destination?>(uncheckedState: nil)
    private let now: @Sendable () -> Date

    init(now: @escaping @Sendable () -> Date = { .now }) { self.now = now }

    func startWriting(to folder: URL = defaultFolder, keepingDays numberOfDaysToKeep: Int?) {
        destination.withLockUnchecked { $0 = Destination(folder: folder, numberOfDaysToKeep: numberOfDaysToKeep) }
        removeOldFiles()
    }

    func keepDays(_ numberOfDaysToKeep: Int?) {
        destination.withLockUnchecked { $0?.numberOfDaysToKeep = numberOfDaysToKeep }
        removeOldFiles()
    }

    func note(_ topic: Topic, _ text: String) {
        Self.logger.notice("\(topic.rawValue, privacy: .public) | \(text, privacy: .public)")
        let date = now()
        let isNewDay = destination.withLockUnchecked { destination in
            guard let folder = destination?.folder else { return false }
            let name = Self.dayText(of: date)
            let isNewDay = destination?.openFile?.name != name
            if isNewDay {
                let handle = Self.openFile(named: name, in: folder)
                destination?.openFile = handle.map { (name, $0) }
            }
            try? destination?.openFile?.handle.write(contentsOf: Data("\(Self.timeText(of: date)) \(topic.rawValue) | \(text)\n".utf8))
            return isNewDay
        }
        if isNewDay { removeOldFiles() }
    }

    private func removeOldFiles() {
        guard let (folder, numberOfDays) = destination.withLockUnchecked({ destination in destination.flatMap { d in d.numberOfDaysToKeep.map { (d.folder, $0) } } }) else { return }
        let oldestKeptName = Self.dayText(of: now().addingTimeInterval(-TimeInterval(numberOfDays) * 24 * 60 * 60))
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == Self.fileExtension && file.deletingPathExtension().lastPathComponent < oldestKeptName {
            try? FileManager.default.removeItem(at: file)
        }
    }

    private static func openFile(named name: String, in folder: URL) -> FileHandle? {
        let url = folder.appending(path: "\(name).\(fileExtension)")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            let descriptor = open(url.path, O_WRONLY | O_APPEND | O_CREAT | O_CLOEXEC, 0o600)
            guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            return FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        } catch {
            logger.error("기록 파일을 열지 못함: \(error.logText, privacy: .public)")
            return nil
        }
    }

    private static func dayText(of date: Date) -> String {
        let parts = parts(of: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    private static func timeText(of date: Date) -> String {
        let parts = parts(of: date)
        return String(format: "%02d:%02d:%02d.%03d", parts.hour!, parts.minute!, parts.second!, parts.nanosecond! / 1_000_000)
    }

    private static func parts(of date: Date) -> DateComponents {
        Calendar(identifier: .gregorian).dateComponents([.year, .month, .day, .hour, .minute, .second, .nanosecond], from: date)
    }
}
