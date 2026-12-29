import NonstopCore

// 도우미는 root이므로 느리게 하는 길을 두지 않고 되돌리기만 함
@MainActor
public protocol SlowedProcessControl {
    var processes: [RunningProcess] { get }
    // 돌려주는 값은 되돌렸는지임
    func restore(_ process: ProcessIdentity) -> Bool
}
