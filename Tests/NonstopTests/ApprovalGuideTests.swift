import AppKit
import SwiftUI
import Testing
@testable import Nonstop

@MainActor
struct ApprovalGuideTests {
    private let cardSize = CGSize(width: 408, height: 48)
    private let visibleScreenFrame = CGRect(x: 0, y: 60, width: 1920, height: 1109)

    private func placement(besideWindow windowFrame: CGRect) -> ApprovalGuidePlacement {
        ApprovalGuidePlacement(cardSize: cardSize, windowFrame: windowFrame, visibleScreenFrame: visibleScreenFrame)
    }

    @Test func cardGoesBelowSystemSettingsAlignedToItsSwitches() {
        let placement = placement(besideWindow: CGRect(x: 600, y: 300, width: 720, height: 700))
        #expect(placement.cardFrame == CGRect(x: 1320 - 408, y: 300 - 12 - 48, width: 408, height: 48))
    }

    @Test func cardMovesToTheSideWhenThereIsNoRoomBelow() {
        let onTheRight = placement(besideWindow: CGRect(x: 600, y: 80, width: 720, height: 1000))
        #expect(onTheRight.cardFrame.minX == 1332)
        let onTheLeft = placement(besideWindow: CGRect(x: 1100, y: 80, width: 720, height: 1000))
        #expect(onTheLeft.cardFrame.maxX == 1088)
    }

    @Test func cardOverlapsTheWindowWhenThereIsNoRoomAtAll() {
        let placement = placement(besideWindow: visibleScreenFrame)
        #expect(visibleScreenFrame.contains(placement.cardFrame))
    }

    @Test func windowFrameIsConvertedToAppKitCoordinates() {
        let frame = SystemSettingsWindowLocator.flippedToBottomLeftOrigin(CGRect(x: 100, y: 50, width: 700, height: 600), primaryScreenHeight: 1200)
        #expect(frame == CGRect(x: 100, y: 550, width: 700, height: 600))
    }

    @Test func largestSystemSettingsWindowIsFollowed() {
        func window(_ number: Int, process: pid_t, layer: Int = 0, width: CGFloat) -> [String: Any] {
            [kCGWindowNumber as String: number, kCGWindowOwnerPID as String: process, kCGWindowLayer as String: layer,
             kCGWindowBounds as String: CGRect(x: 100, y: 50, width: width, height: 600).dictionaryRepresentation]
        }
        let windows = [window(1, process: 7, width: 2000), window(2, process: 9, width: 300), window(3, process: 9, width: 740), window(4, process: 9, layer: 25, width: 3000)]
        let found = SystemSettingsWindowLocator.largestWindow(ofProcess: 9, in: windows, primaryScreenHeight: 1200)
        #expect(found == SystemSettingsWindow(number: 3, frame: CGRect(x: 100, y: 550, width: 740, height: 600)))
        #expect(SystemSettingsWindowLocator.largestWindow(ofProcess: 8, in: windows, primaryScreenHeight: 1200) == nil)
    }

    private let measuredVersion = OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 1)
    private let settingsWindow = SystemSettingsWindow(number: 5, frame: CGRect(x: 100, y: 80, width: 740, height: 837))

    @Test func rowIsPointedAtOnlyOnVersionsWhereItsPositionWasMeasured() {
        #expect(ApprovalGuideRowPointing(timeToReachRow: .zero, version: measuredVersion).canPointAtRow)
        for (major, minor) in [(27, 0), (27, 2), (27, 4), (28, 0)] {
            #expect(!ApprovalGuideRowPointing(timeToReachRow: .zero, version: OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)).canPointAtRow)
        }
    }

    @Test func settingsAddressNamesTheNonstopRow() {
        #expect(BackgroundActivitySettingsRow.url.absoluteString == "x-apple.systempreferences:com.apple.LoginItems-Settings.extension?BackgroundItems?identifier=2.com.seongmin.Nonstop")
    }

    @Test func highlightSurroundsTheRowAndItsSignPointsAtTheSwitch() {
        let rowFrame = BackgroundActivitySettingsRow.frame(inWindow: settingsWindow.frame)
        let measuredSwitchFrame = CGRect(x: 100 + 674, y: 80 + 837 - 78, width: 36, height: 16)
        #expect(rowFrame.contains(measuredSwitchFrame))
        #expect(ApprovalGuideRowHighlightView.frame(inWindow: settingsWindow.frame).contains(rowFrame))
        #expect(BackgroundActivitySettingsRow.switchOffsetFromTopRight == CGSize(width: rowFrame.maxX - measuredSwitchFrame.minX, height: rowFrame.maxY - measuredSwitchFrame.midY))
    }

    @Test func rowIsNotPointedAtOnceTheListMayHaveMoved() {
        func pointingAfterMouseUse(isScroll: Bool, x: CGFloat, distanceFromTop: CGFloat, inWindow windowNumber: Int = 5) -> Bool {
            let rowPointing = ApprovalGuideRowPointing(timeToReachRow: .zero, version: measuredVersion)
            rowPointing.settingsWindow = settingsWindow
            rowPointing.mouseWasUsed(isScroll: isScroll, at: CGPoint(x: settingsWindow.frame.minX + x, y: settingsWindow.frame.maxY - distanceFromTop), inWindow: windowNumber)
            return rowPointing.canPointAtRow
        }
        #expect(!pointingAfterMouseUse(isScroll: true, x: 500, distanceFromTop: 400))
        #expect(!pointingAfterMouseUse(isScroll: false, x: 100, distanceFromTop: 300))
        #expect(!pointingAfterMouseUse(isScroll: false, x: 260, distanceFromTop: 26))
        #expect(!pointingAfterMouseUse(isScroll: false, x: 732, distanceFromTop: 400))
        #expect(pointingAfterMouseUse(isScroll: false, x: 692, distanceFromTop: 70))
        #expect(pointingAfterMouseUse(isScroll: false, x: 500, distanceFromTop: 26))
        #expect(pointingAfterMouseUse(isScroll: true, x: 500, distanceFromTop: 400, inWindow: 6))
    }

    @Test func rowIsNotPointedAtUntilSystemSettingsReachesTheRow() {
        #expect(!ApprovalGuideRowPointing(timeToReachRow: .seconds(60), version: measuredVersion).canPointAtRow)
    }

    // NONSTOP_SETTINGS_PICTURE에 시스템 설정 창 그림을 주면 그 위에 안내를 겹쳐 그림
    @Test(.savesPicturesOnly) func guideSnapshots() throws {
        let windowFrame = CGRect(x: 20, y: 80, width: 740, height: 837)
        let settingsPicture = ProcessInfo.processInfo.environment["NONSTOP_SETTINGS_PICTURE"].flatMap(NSImage.init(contentsOfFile:))
        for (name, canPointAtRow) in [("pointing", true), ("after-scrolling", false)] {
            let cardFrame = ApprovalGuidePlacement(cardSize: cardSize, windowFrame: windowFrame, visibleScreenFrame: CGRect(x: 0, y: 0, width: 780, height: 937)).cardFrame
            let highlightFrame = ApprovalGuideRowHighlightView.frame(inWindow: windowFrame)
            try saveSnapshot("approval-guide-\(name)", ZStack(alignment: .bottomLeading) {
                Group {
                    if let settingsPicture { Image(nsImage: settingsPicture).resizable() } else { RoundedRectangle(cornerRadius: 16).fill(.quaternary) }
                }
                .frame(width: windowFrame.width, height: windowFrame.height).offset(x: windowFrame.minX, y: -windowFrame.minY)
                ApprovalGuideCardView(canPointAtRow: canPointAtRow, goBack: {}, showRow: {})
                    .background(.background.secondary, in: .rect(cornerRadius: 16))
                    .offset(x: cardFrame.minX, y: -cardFrame.minY)
                if canPointAtRow { ApprovalGuideRowHighlightView(isMoving: false).frame(width: highlightFrame.width, height: highlightFrame.height).offset(x: highlightFrame.minX, y: -highlightFrame.minY) }
            }
            .frame(width: 780, height: 937, alignment: .bottomLeading))
        }
    }
}
