import Foundation
import Testing
@testable import NonstopCore

struct NonstopStatusTests {
    private func summaryText(_ change: (inout NonstopStatus) -> Void) -> String {
        var status = NonstopStatus()
        change(&status)
        return status.summaryText(lowBatteryCutoff: LowBatteryCutoff(), now: december2026(28, 18, 0), calendar: seoul, locale: koreanLocale)
    }

    @Test func summaries() {
        #expect(summaryText { _ in } == "꺼짐")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)] } == "켜짐, 무기한")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.powerAdapterConnected)] } == "켜짐, 전원 어댑터 연결됨")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser, endsAt: december2026(28, 20, 0))] } == "켜짐, 오늘 오후 8:00까지")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]; $0.automaticOffReason = .lowBattery } == "꺼짐, 배터리 부족")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser)]; $0.isKeptOnDespiteLowBattery = true } == "켜짐, 배터리 10%까지")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.turnedOnByUser, endsAt: december2026(28, 20, 0))]; $0.isKeptOnDespiteLowBattery = true } == "켜짐, 오늘 오후 8:00 또는 배터리 10%까지")
        #expect(summaryText { $0.keepAwakeReasons = [KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드"), endsAt: december2026(28, 20, 0))] } == "켜짐, 오늘 오후 8:00까지, Claude")
    }

    @Test func theLatestEndLeads() {
        var status = NonstopStatus()
        status.keepAwakeReasons = [KeepAwakeReason(.requestedByAgent(name: "Claude", note: "야간 빌드"), endsAt: december2026(28, 20, 0)), KeepAwakeReason(.powerAdapterConnected)]
        #expect(status.lastEndingReason?.trigger == .powerAdapterConnected)
        status.keepAwakeReasons[1] = KeepAwakeReason(.turnedOnByUser, endsAt: december2026(28, 19, 0))
        #expect(status.lastEndingReason?.title == "Claude, 야간 빌드")
    }

    @Test func turnedOnByUserLeadsWhenSeveralReasonsAreIndefinite() {
        let turnedOnByUser = KeepAwakeReason(.turnedOnByUser), powerAdapter = KeepAwakeReason(.powerAdapterConnected)
        for reasons in [[turnedOnByUser, powerAdapter], [powerAdapter, turnedOnByUser]] {
            var status = NonstopStatus()
            status.keepAwakeReasons = reasons
            #expect(status.lastEndingReason == turnedOnByUser)
        }
    }
}
