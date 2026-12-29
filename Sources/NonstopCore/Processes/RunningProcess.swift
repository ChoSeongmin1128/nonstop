import Foundation

public struct RunningProcess: Hashable, Sendable {
    public var node: ProcessTree.Node
    public var executablePath: String
    // macOS가 띄운 XPC 서비스처럼 부모가 launchd여도 어느 앱의 일인지 알려 줌. 자기 자신일 수 있음
    public var responsiblePID: pid_t?
    public var isSlowed: Bool
    // 끝난 하위 프로세스가 쓴 것까지 더함. 빌드처럼 짧게 끝나는 프로세스는 따로 재기 전에 사라짐
    public var cpuSeconds: TimeInterval

    public init(node: ProcessTree.Node, executablePath: String, responsiblePID: pid_t? = nil, isSlowed: Bool = false, cpuSeconds: TimeInterval = 0) {
        self.node = node
        self.executablePath = executablePath
        self.responsiblePID = responsiblePID
        self.isSlowed = isSlowed
        self.cpuSeconds = cpuSeconds
    }

    public var identity: ProcessIdentity { node.identity }

    // 앱 안에 든 앱(Chrome Helper 등)은 바깥 앱으로 봄
    public var pathOfOutermostApp: String? {
        let components = executablePath.split(separator: "/", omittingEmptySubsequences: false)
        return components.firstIndex { $0.hasSuffix(".app") }.map { components[...$0].joined(separator: "/") }
    }

    public var isPartOfMacOS: Bool {
        executablePath.hasPrefix("/System/") && !executablePath.contains("/Applications/") || ["/usr/libexec/", "/usr/sbin/", "/Library/Apple/"].contains { executablePath.hasPrefix($0) }
    }

    // macOS가 필요할 때마다 스스로 느리게 하고 되돌리므로 건드리지 않음
    public var isAppExtension: Bool { executablePath.contains(".appex/") }
}
