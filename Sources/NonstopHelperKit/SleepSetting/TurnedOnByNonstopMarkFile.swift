import Foundation

public struct TurnedOnByNonstopMarkFile: Sendable {
    private let url: URL

    public init(url: URL) { self.url = url }

    var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    func create() throws {
        let folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Self.writeToDisk(path: url.path, flags: O_WRONLY | O_CREAT)
        try Self.writeToDisk(path: folder.path, flags: O_RDONLY)
    }

    func remove() throws { try FileManager.default.removeItem(at: url) }

    // 켠 직후 전원이 끊겨도 표시가 남도록 디스크 캐시까지 비움
    private static func writeToDisk(path: String, flags: Int32) throws {
        let descriptor = open(path, flags, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        guard fcntl(descriptor, F_FULLFSYNC) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}
