import NonstopCore
import Foundation

struct CommandLineRequest: Equatable {
    enum Action: Equatable {
        case showHelp
        case readStatus
        case turnOn(AgentKeepAwakeRequest)
        case turnOff(agentName: String)
        case turnScreenOn(AgentScreenRequest)
        case endScreenRequest(agentName: String)
    }

    var action: Action
    var printsJSON = false

    init(action: Action, printsJSON: Bool = false) {
        self.action = action
        self.printsJSON = printsJSON
    }

    init(arguments: [String], now: Date, calendar: Calendar = .current) throws(CommandLineUsageError) {
        self.init(action: .showHelp)
        guard var actionName = arguments.first, !arguments.contains("--help"), !arguments.contains("-h"), actionName != "help" else { return }
        var remainingArguments = arguments.dropFirst()
        if actionName == "screen", let screenAction = remainingArguments.popFirst() { actionName += " \(screenAction)" }
        var options = try CommandLineOptions(remainingArguments)
        printsJSON = options.takeFlag("--json")
        switch actionName {
        case "status":
            action = .readStatus
        case "on":
            action = .turnOn(AgentKeepAwakeRequest(
                agentName: try options.takeRequiredValue("--agent"),
                note: options.takeValue("--note"),
                endsAt: try options.takeEndDate(now: now, calendar: calendar)
            ))
        case "off":
            action = .turnOff(agentName: try options.takeRequiredValue("--agent"))
        case "screen on":
            action = .turnScreenOn(AgentScreenRequest(
                agentName: try options.takeRequiredValue("--agent"),
                note: options.takeValue("--note"),
                endsAt: try options.takeEndDate(now: now, calendar: calendar)
            ))
        case "screen off":
            action = .endScreenRequest(agentName: try options.takeRequiredValue("--agent"))
        default:
            throw .unknownAction(actionName)
        }
        try options.rejectRemaining()
    }
}
