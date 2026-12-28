import NonstopCore

extension KeepAwakeReason.Trigger {
    var agentName: String? {
        if case .requestedByAgent(let name, _) = self { name } else { nil }
    }
}
