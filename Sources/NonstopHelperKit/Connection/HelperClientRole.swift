import NonstopCore
import XPC

public enum HelperClientRole: Sendable {
    case app, commandLineTool

    public init?(senderOf message: XPCReceivedMessage) {
        if message.senderSatisfies(.isFromSameTeam(andMatchesSigningIdentifier: NonstopBundleIdentifier.app)) {
            self = .app
        } else if message.senderSatisfies(.isFromSameTeam(andMatchesSigningIdentifier: NonstopBundleIdentifier.commandLineTool)) {
            self = .commandLineTool
        } else {
            return nil
        }
    }

    func isPermitted(to request: HelperRequest) -> Bool {
        switch (self, request) {
        case (.app, _), (.commandLineTool, .readStatus), (.commandLineTool, .command(.turnOnForAgent)), (.commandLineTool, .command(.turnOffForAgent)),
             (.commandLineTool, .command(.turnScreenOnForAgent)), (.commandLineTool, .command(.endScreenRequestOfAgent)): true
        case (.commandLineTool, _): false
        }
    }
}
