import Foundation

// 느려진 프로세스는 앱이 죽어도 저절로 돌아오지 않으므로, 느리게 하기 전에 적어 두고 되돌릴 때 씀
public struct SlowedProcesses: Codable, Hashable, Sendable {
    public var beganAtMicrosecondsSince1970: Int64
    public var identities: Set<ProcessIdentity>

    public init(beganAt: Date, identities: Set<ProcessIdentity> = []) {
        beganAtMicrosecondsSince1970 = Int64(beganAt.timeIntervalSince1970 * 1_000_000)
        self.identities = identities
    }

    public func adding(_ newIdentities: Set<ProcessIdentity>) -> SlowedProcesses {
        var slowedProcesses = self
        slowedProcesses.identities.formUnion(newIdentities)
        return slowedProcesses
    }

    // 느려진 프로세스가 새로 띄운 것은 적지 않아도 느린 채로 시작함
    public func contains(_ process: RunningProcess) -> Bool {
        identities.contains(process.identity)
            || process.isSlowed && process.identity.startMicrosecondsSince1970 >= beganAtMicrosecondsSince1970 && !process.isAppExtension && !process.isPartOfMacOS
    }
}
