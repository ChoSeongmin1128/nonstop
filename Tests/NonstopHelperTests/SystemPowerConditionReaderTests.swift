import Foundation
import Testing
@testable import NonstopHelperKit

@MainActor
struct SystemPowerConditionReaderTests {
    @Test(.enabled(if: RootPowerDomain.boolProperty("AppleClamshellState") != nil, "덮개가 있는 Mac에서만 확인함"))
    func everyConditionIsReadableOnALaptop() {
        let conditions = SystemPowerConditionReader().readPowerConditions()
        #expect(conditions.batteryPercent.map { (0...100).contains($0) } == true)
        #expect(conditions.closedLidCausesSleep != nil)
        #expect(conditions.thermalPressureLevel != nil)
        #expect(PmsetSleepControl().isSleepDisabled != nil)
    }

    @Test func pmsetExistsAtThePathInUse() {
        #expect(FileManager.default.isExecutableFile(atPath: PmsetSleepControl.pmsetURL.path))
    }
}
