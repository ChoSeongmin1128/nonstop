import Foundation

extension String {
    // 일본어와 중국어 입력기는 숫자와 쌍점을 전각으로 넣기도 함
    var normalizedTypedText: String {
        (applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? self).lowercased().trimmingCharacters(in: .whitespaces)
    }
}
