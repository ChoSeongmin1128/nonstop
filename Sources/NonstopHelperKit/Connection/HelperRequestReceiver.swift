import NonstopCore
import Foundation
import XPC

public struct HelperRequestReceiver: Sendable {
    private let controller: KeepAwakeController
    private let roleOfSender: @Sendable (XPCReceivedMessage) -> HelperClientRole?

    public init(controller: KeepAwakeController, roleOfSender: @escaping @Sendable (XPCReceivedMessage) -> HelperClientRole? = HelperClientRole.init(senderOf:)) {
        self.controller = controller
        self.roleOfSender = roleOfSender
    }

    public func accept(_ incomingSession: XPCListener.IncomingSessionRequest) -> XPCListener.IncomingSessionRequest.Decision {
        incomingSession.accept { session in
            session.setTargetQueue(.main)
            return HelperClientSession(session: session, controller: controller, roleOfSender: roleOfSender)
        }
    }
}
