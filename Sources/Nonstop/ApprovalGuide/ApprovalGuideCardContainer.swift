import SwiftUI

struct ApprovalGuideCardContainer: View {
    let rowPointing: ApprovalGuideRowPointing
    let goBack: () -> Void
    let showRow: () -> Void

    var body: some View { ApprovalGuideCardView(canPointAtRow: !rowPointing.isRowMoved, goBack: goBack, showRow: showRow) }
}
