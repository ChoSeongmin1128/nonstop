import NonstopCore
import Foundation
import XPC

struct HelperClientSession: XPCPeerHandler {
    let id = UUID()
    let session: XPCSession
    let controller: KeepAwakeController
    let roleOfSender: @Sendable (XPCReceivedMessage) -> HelperClientRole?

    func handleIncomingRequest(_ message: XPCReceivedMessage) -> (any Encodable)? {
        guard let role = roleOfSender(message) else { return HelperReply.failed(.requestNotPermitted) }
        guard let request = try? message.decode(as: HelperRequest.self) else { return HelperReply.failed(.unreadableRequest) }
        guard role.isPermitted(to: request) else { return HelperReply.failed(.requestNotPermitted) }
        return MainActor.assumeIsolated { reply(to: request) }
    }

    func handleCancellation(error: XPCRichError) {
        MainActor.assumeIsolated { controller.clientDidDisconnect(sessionID: id) }
    }

    @MainActor
    private func reply(to request: HelperRequest) -> HelperReply {
        do throws(HelperFailure) {
            switch request {
            case .attachApp(let settings):
                controller.attachApp(sessionID: id, settings: settings) { status in try? session.send(status) }
            case .command(let command):
                try controller.carryOut(command)
            case .reportConnectedWiFi(let networkName):
                try controller.reportConnectedWiFi(networkName: networkName)
            case .readHistory:
                return .history(controller.history)
            case .clearHistory:
                controller.clearHistory()
                return .history([])
            case .readStatus:
                break
            }
            return .status(controller.status)
        } catch {
            return .failed(error)
        }
    }
}
