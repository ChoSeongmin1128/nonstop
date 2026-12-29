import NonstopCore
import Foundation
import IOKit.pwr_mgt
import os

public struct PmsetSleepControl: SystemSleepControl {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "PmsetSleepControl")
    static let pmsetURL = URL(filePath: "/usr/bin/pmset")
    private static let longestWaitForNewValue: TimeInterval = 3
    private static let valueCheckInterval: TimeInterval = 0.05

    public init() {}

    public var isSleepDisabled: Bool? { RootPowerDomain.boolProperty("SleepDisabled") }

    public func setSleepDisabled(_ isDisabled: Bool) -> Bool {
        let deadline = DispatchTime.now() + Self.longestWaitForNewValue
        let pmset = Process()
        pmset.executableURL = Self.pmsetURL
        pmset.arguments = ["-a", "disablesleep", isDisabled ? "1" : "0"]
        // waitUntilExit은 기다리는 동안 메인 큐의 다른 일을 실행해 판단이 겹칠 수 있음
        let pmsetExit = DispatchSemaphore(value: 0)
        pmset.terminationHandler = { _ in pmsetExit.signal() }
        do {
            try pmset.run()
        } catch {
            Self.logger.error("pmset을 실행하지 못함: \(error.logText, privacy: .public)")
            return false
        }
        guard pmsetExit.wait(timeout: deadline) == .success else {
            pmset.terminate()
            Self.logger.error("pmset이 끝나지 않음")
            return false
        }
        guard pmset.terminationStatus == 0 else {
            Self.logger.error("pmset 종료 코드 \(pmset.terminationStatus)")
            return false
        }
        waitUntilSleepDisabled(is: isDisabled, deadline: deadline)
        return isSleepDisabled == isDisabled
    }

    public func requestSleep() {
        let connection = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
        defer { IOServiceClose(connection) }
        let result = IOPMSleepSystem(connection)
        if result != kIOReturnSuccess { Self.logger.error("잠자기 요청 실패 \(result)") }
    }

    // pmset은 설정 파일만 쓰고 끝나며, 커널 값은 powerd가 그 뒤에 바꿈
    private func waitUntilSleepDisabled(is expectedValue: Bool, deadline: DispatchTime) {
        while isSleepDisabled != expectedValue, DispatchTime.now() < deadline { Thread.sleep(forTimeInterval: Self.valueCheckInterval) }
    }
}
