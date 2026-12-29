import Foundation

// 메뉴 막대 앱은 열어도 창이 없어 열린 줄 모를 수 있으므로, 처음 열 때를 알아내 패널을 보여 줌
struct FirstOpening {
    // DMG 안의 앱이 설치된 앱을 대신 열 때 붙임. 처음이 아니어도 패널을 보여 줌
    static let showsPanelArgument = "--show-panel"
    private static let hasBeenOpenedKey = "hasBeenOpened"
    // 0.1.0은 위의 값을 적지 않았음. Sparkle이 처음 시작할 때 적는 값으로 이미 쓰던 사람을 알아봄
    private static let hasStartedSparkleKey = "SUHasLaunchedBefore"

    let defaults: UserDefaults

    func takeIsFirst() -> Bool {
        let isFirst = !defaults.bool(forKey: Self.hasBeenOpenedKey) && !defaults.bool(forKey: Self.hasStartedSparkleKey)
        defaults.set(true, forKey: Self.hasBeenOpenedKey)
        return isFirst
    }
}
