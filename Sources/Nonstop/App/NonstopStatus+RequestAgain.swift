import NonstopCore

extension NonstopStatus {
    // 덮개와 전원은 도우미가 없어도 그대로임
    var whileHelperIsAway: NonstopStatus {
        var status = NonstopStatus()
        status.isLidClosed = isLidClosed
        status.isPowerAdapterConnected = isPowerAdapterConnected
        status.batteryPercent = batteryPercent
        return status
    }

    var commandsToRequestAgain: [NonstopCommand] {
        let isOnByCondition = keepAwakeReasons.contains { reason in
            switch reason.trigger {
            case .powerAdapterConnected, .wifiConnected: true
            case .turnedOnByUser, .requestedByAgent, .scheduledWake: false
            }
        }
        // 새 도우미는 연결된 어댑터와 Wi-Fi를 보고 켜므로, 그 전에 사용자가 끈 것이면 먼저 끔
        return (isOnByCondition ? [] : [.turnOff]) + keepAwakeReasons.compactMap { reason -> NonstopCommand? in
            switch (reason.trigger, reason.endsAt) {
            case (.turnedOnByUser, let endsAt?): .turnOn(.untilDate(endsAt))
            case (.turnedOnByUser, nil): .turnOn(.indefinite)
            case (.requestedByAgent(let name, let note), let endsAt?): .turnOnForAgent(AgentKeepAwakeRequest(agentName: name, note: note, endsAt: endsAt, callingProcesses: callingProcessesOfAgents[name] ?? []))
            case (.requestedByAgent, nil), (.powerAdapterConnected, _), (.wifiConnected, _), (.scheduledWake, _): nil
            }
        } + screenRequests.map(NonstopCommand.turnScreenOnForAgent)
    }
}
