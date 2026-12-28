import Dispatch
import Foundation

// 경과 시간이 아니라 시각을 기준으로 하므로 자는 동안 지난 시각도 깨어난 직후 불림
@MainActor
final class WallClockTimer {
    private let onFire: () -> Void
    private var source: (any DispatchSourceTimer)?

    init(onFire: @escaping () -> Void) { self.onFire = onFire }

    func schedule(after seconds: TimeInterval?, leeway: DispatchTimeInterval) {
        source?.cancel()
        source = nil
        guard let seconds else { return }
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        timer.schedule(wallDeadline: .now() + seconds, leeway: leeway)
        timer.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.onFire() } }
        timer.activate()
        source = timer
    }
}
