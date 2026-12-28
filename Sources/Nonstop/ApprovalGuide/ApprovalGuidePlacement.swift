import CoreGraphics

struct ApprovalGuidePlacement: Equatable {
    static let gapFromWindow: CGFloat = 12

    let cardFrame: CGRect

    // 아래에 자리가 없으면 오른쪽, 왼쪽 순서로 옮기고, 모두 없으면 창 아래쪽에 겹침
    init(cardSize: CGSize, windowFrame: CGRect, visibleScreenFrame: CGRect) {
        let belowY = windowFrame.minY - Self.gapFromWindow - cardSize.height
        let rightX = windowFrame.maxX + Self.gapFromWindow
        let leftX = windowFrame.minX - Self.gapFromWindow - cardSize.width
        let centeredY = min(max(windowFrame.midY - cardSize.height / 2, visibleScreenFrame.minY), visibleScreenFrame.maxY - cardSize.height)
        if belowY < visibleScreenFrame.minY, rightX + cardSize.width <= visibleScreenFrame.maxX {
            cardFrame = CGRect(origin: CGPoint(x: rightX, y: centeredY), size: cardSize)
        } else if belowY < visibleScreenFrame.minY, leftX >= visibleScreenFrame.minX {
            cardFrame = CGRect(origin: CGPoint(x: leftX, y: centeredY), size: cardSize)
        } else {
            let x = min(max(windowFrame.maxX - cardSize.width, visibleScreenFrame.minX), visibleScreenFrame.maxX - cardSize.width)
            cardFrame = CGRect(origin: CGPoint(x: x, y: max(belowY, visibleScreenFrame.minY)), size: cardSize)
        }
    }
}
