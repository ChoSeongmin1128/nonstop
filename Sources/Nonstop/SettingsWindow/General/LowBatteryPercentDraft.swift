import NonstopCore
import Foundation

// 슬라이더를 끄는 동안의 값은 들고만 있고, 저장할 값은 놓을 때 한 번 돌려줌
struct LowBatteryPercentDraft {
    private(set) var sliderValue: Double
    private var isDragging = false

    init(percent: Int) { sliderValue = Double(percent) }

    var percent: Int { Int(sliderValue.rounded()) }

    mutating func moveSlider(to value: Double) -> Int? {
        sliderValue = value
        return isDragging ? nil : percent
    }

    mutating func startDragging() { isDragging = true }

    mutating func finishDragging() -> Int {
        isDragging = false
        return percent
    }

    static func percent(fromTypedText text: String) -> Int? {
        let digits = text.trimmingCharacters(in: .whitespaces.union(["%"]))
        guard let percent = Int(digits), LowBatteryCutoff.allowedPercents.contains(percent) else { return nil }
        return percent
    }
}
