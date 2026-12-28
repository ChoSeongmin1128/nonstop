public enum NonstopCommand: Codable, Hashable, Sendable {
    case turnOn(KeepAwakeDuration)
    case turnOff
    case keepOnDespiteLowBattery
    case changeSettings(NonstopSettings)
    case turnOnForAgent(AgentKeepAwakeRequest)
    case turnOffForAgent(name: String)
    case turnScreenOnForAgent(AgentScreenRequest)
    case endScreenRequestOfAgent(name: String)
}
