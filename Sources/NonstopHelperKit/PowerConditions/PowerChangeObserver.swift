import NonstopCore
import Foundation
import IOKit.ps
import IOKit.pwr_mgt
import notify
import os

@MainActor
public final class PowerChangeObserver {
    private static let logger = Logger(subsystem: NonstopBundleIdentifier.helper, category: "PowerChangeObserver")

    // IOMessage.h와 IOPM.h의 함수형 매크로는 Swift로 넘어오지 않음
    private enum PowerMessage {
        static let canSystemSleep: UInt32 = 0xe000_0270
        static let systemWillSleep: UInt32 = 0xe000_0280
        static let systemHasPoweredOn: UInt32 = 0xe000_0300
        static let lidStateChanged: UInt32 = 0xe003_4100
    }

    private let onPowerConditionChange: @MainActor () -> Void
    private let onSystemWillSleep: @MainActor () -> Void
    private let onSystemDidWake: @MainActor () -> Void
    private var systemPowerConnection = io_connect_t(IO_OBJECT_NULL)

    public init(
        onPowerConditionChange: @escaping @MainActor () -> Void,
        onSystemWillSleep: @escaping @MainActor () -> Void,
        onSystemDidWake: @escaping @MainActor () -> Void
    ) {
        self.onPowerConditionChange = onPowerConditionChange
        self.onSystemWillSleep = onSystemWillSleep
        self.onSystemDidWake = onSystemDidWake
    }

    // 도우미가 끝날 때까지 등록을 유지하므로 해제하지 않음
    public func startObserving() {
        for name in [kIOPSNotifyAnyPowerSource, String(cString: kOSThermalNotificationPressureLevelName), kNotifyClockSet] {
            observeNotification(name, onPowerConditionChange)
        }
        observeNotification(kNotifyTimeZoneChange) { [onPowerConditionChange] in
            NSTimeZone.resetSystemTimeZone()
            onPowerConditionChange()
        }
        // queue에 .main을 주면 알림을 보낸 쪽이 처리가 끝날 때까지 멈춤
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: nil) { [weak self] _ in
            Task { @MainActor in self?.onPowerConditionChange() }
        }
        observeLid()
        observeSleepAndWake()
    }

    private func observeNotification(_ name: String, _ onChange: @escaping @MainActor () -> Void) {
        var token = NOTIFY_TOKEN_INVALID
        let status = notify_register_dispatch(name, &token, .main) { _ in MainActor.assumeIsolated(onChange) }
        if status != NOTIFY_STATUS_OK { Self.logger.error("\(name) 알림을 등록하지 못함 \(status)") }
    }

    private func observeLid() {
        let port = IONotificationPortCreate(kIOMainPortDefault)
        IONotificationPortSetDispatchQueue(port, .main)
        var notifier = io_object_t(IO_OBJECT_NULL)
        let result = IOServiceAddInterestNotification(port, RootPowerDomain.matchingService(), kIOGeneralInterest, { context, _, message, _ in
            guard message == PowerMessage.lidStateChanged else { return }
            MainActor.assumeIsolated { PowerChangeObserver.observer(from: context)?.onPowerConditionChange() }
        }, Unmanaged.passUnretained(self).toOpaque(), &notifier)
        if result != kIOReturnSuccess { Self.logger.error("덮개 알림을 등록하지 못함 \(result)") }
    }

    private func observeSleepAndWake() {
        var port: IONotificationPortRef?
        var notifier = io_object_t(IO_OBJECT_NULL)
        systemPowerConnection = IORegisterForSystemPower(Unmanaged.passUnretained(self).toOpaque(), &port, { context, _, message, argument in
            let notificationID = Int(bitPattern: argument)
            MainActor.assumeIsolated { PowerChangeObserver.observer(from: context)?.receiveSystemPowerMessage(message, notificationID: notificationID) }
        }, &notifier)
        guard systemPowerConnection != IO_OBJECT_NULL, let port else { return Self.logger.error("잠자기 알림을 등록하지 못함") }
        IONotificationPortSetDispatchQueue(port, .main)
    }

    private func receiveSystemPowerMessage(_ message: UInt32, notificationID: Int) {
        switch message {
        case PowerMessage.canSystemSleep:
            IOAllowPowerChange(systemPowerConnection, notificationID)
        case PowerMessage.systemWillSleep:
            onSystemWillSleep()
            IOAllowPowerChange(systemPowerConnection, notificationID)
        case PowerMessage.systemHasPoweredOn:
            onSystemDidWake()
        default:
            break
        }
    }

    private static func observer(from context: UnsafeMutableRawPointer?) -> PowerChangeObserver? {
        context.map { Unmanaged<PowerChangeObserver>.fromOpaque($0).takeUnretainedValue() }
    }
}
