import NonstopCore
import Foundation
import XPC

struct HelperClient {
    enum ConnectionError: LocalizedError {
        case helperUnavailable
        case unexpectedReply

        var errorDescription: String? {
            switch self {
            case .helperUnavailable: String(localized: "백그라운드 도우미에 연결할 수 없습니다. Nonstop을 열고 켜 보십시오.")
            case .unexpectedReply: String(localized: "도우미의 답을 읽을 수 없습니다.")
            }
        }
    }

    func status(after action: CommandLineRequest.Action) throws -> NonstopStatus {
        let request: HelperRequest = switch action {
        case .showHelp, .readStatus: .readStatus
        case .turnOn(let request): .command(.turnOnForAgent(request.withCallingProcesses(of: getpid(), in: .current())))
        case .turnOff(let agentName): .command(.turnOffForAgent(name: agentName))
        case .turnScreenOn(let request): .command(.turnScreenOnForAgent(request))
        case .endScreenRequest(let agentName): .command(.endScreenRequestOfAgent(name: agentName))
        }
        let reply: HelperReply
        do {
            let session = try XPCSession(
                machService: NonstopBundleIdentifier.helper, options: .privileged,
                requirement: .isFromSameTeam(andMatchesSigningIdentifier: NonstopBundleIdentifier.helper), cancellationHandler: nil
            )
            defer { session.cancel(reason: "finished") }
            reply = try session.sendSync(request)
        } catch {
            throw ConnectionError.helperUnavailable
        }
        switch reply {
        case .status(let status): return status
        case .failed(let failure): throw failure
        case .history: throw ConnectionError.unexpectedReply
        }
    }
}

extension AgentKeepAwakeRequest {
    func withCallingProcesses(of pid: pid_t, in processTree: ProcessTree) -> AgentKeepAwakeRequest {
        var request = self
        request.callingProcesses = processTree.ancestors(of: pid).map(\.identity)
        return request
    }
}
