import NonstopCore

@MainActor
protocol ProcessControl {
    var processes: [RunningProcess] { get }
    // 돌려주는 값은 바꿨는지임
    func setSlowed(_ isSlowed: Bool, for process: ProcessIdentity) -> Bool
}
