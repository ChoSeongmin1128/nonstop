import Darwin

// 번호는 프로세스가 끝나면 다른 프로세스에 다시 쓰이므로 시작 시각과 함께 봄
public struct ProcessIdentity: Codable, Hashable, Sendable {
    public var pid: pid_t
    public var startMicrosecondsSince1970: Int64

    public init(pid: pid_t, startMicrosecondsSince1970: Int64) {
        self.pid = pid
        self.startMicrosecondsSince1970 = startMicrosecondsSince1970
    }
}
