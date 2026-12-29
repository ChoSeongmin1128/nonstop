import CryptoKit
import Foundation
import IOKit

// DDC/CI로 외부 모니터의 밝기와 전원을 읽고 바꿈. 이 명령을 받지 않는 모니터는 읽기가 nil임
struct ExternalMonitor: DimmableMonitor {
    enum Feature: UInt8 {
        case brightness = 0x10
        case power = 0xD6
    }

    enum PowerValue {
        static let on = 1
        static let off = 4
    }

    private static let monitorAddress: UInt32 = 0x37
    private static let hostAddress: UInt32 = 0x51
    private static let numberOfReadAttempts = 5
    private static let numberOfWriteAttempts = 12
    // 모니터가 다음 명령을 받을 수 있기까지 규격이 요구하는 시간(50밀리초)보다 길게 둠
    private static let pauseBetweenMessages: Duration = .milliseconds(60)
    private static let numberOfSendsPerMessage = 2
    private static let microsecondsBetweenSends: useconds_t = 10_000

    let id: String
    private let connection: CFTypeRef

    static func connectedMonitors() -> [ExternalMonitor] {
        var iterator = io_iterator_t()
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var monitors: [ExternalMonitor] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            if let monitor = ExternalMonitor(service: service) { monitors.append(monitor) }
        }
        return monitors
    }

    private init?(service: io_service_t) {
        let location = IORegistryEntrySearchCFProperty(service, kIOServicePlane, "Location" as CFString, kCFAllocatorDefault, IOOptionBits(kIORegistryIterateRecursively)) as? String
        guard location == "External", let connection = PrivateFrameworkFunction.makeMonitorConnection?(kCFAllocatorDefault, service)?.takeRetainedValue() else { return nil }
        var identification: Unmanaged<CFData>?
        guard PrivateFrameworkFunction.copyMonitorIdentification?(connection, &identification) == kIOReturnSuccess, let data = identification?.takeRetainedValue() as Data? else { return nil }
        self.connection = connection
        id = SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    func value(of feature: Feature) async -> Int? {
        for _ in 0..<Self.numberOfReadAttempts {
            if send(DDCMessage.read(feature.rawValue)) {
                try? await Task.sleep(for: Self.pauseBetweenMessages)
                var reply = [UInt8](repeating: 0, count: DDCMessage.replyLength)
                let result = PrivateFrameworkFunction.readFromMonitor?(connection, Self.monitorAddress, Self.hostAddress, &reply, UInt32(reply.count))
                if result == kIOReturnSuccess, let value = DDCMessage.value(of: feature.rawValue, inReply: reply) { return value }
            }
            try? await Task.sleep(for: Self.pauseBetweenMessages)
        }
        return nil
    }

    // 바뀐 것을 다시 읽어 확인할 때까지 되풀이함
    @discardableResult
    func setValue(_ value: Int, of feature: Feature) async -> Bool {
        for _ in 0..<Self.numberOfWriteAttempts {
            _ = send(DDCMessage.write(value, to: feature.rawValue))
            try? await Task.sleep(for: Self.pauseBetweenMessages * 2)
            if await self.value(of: feature) == value { return true }
        }
        return false
    }

    // 꺼진 모니터는 읽기에 답하지 않을 수 있어 확인하지 않음
    func turnOff() { _ = send(DDCMessage.write(PowerValue.off, to: Feature.power.rawValue)) }

    // DELL U2723QE처럼 같은 명령을 연달아 두 번 받아야 답하는 모니터가 있음. 한 번만 보내면 빈 답이 옴
    private func send(_ message: [UInt8]) -> Bool {
        var message = message
        var wasSent = false
        for _ in 0..<Self.numberOfSendsPerMessage {
            wasSent = PrivateFrameworkFunction.writeToMonitor?(connection, Self.monitorAddress, Self.hostAddress, &message, UInt32(message.count)) == kIOReturnSuccess || wasSent
            usleep(Self.microsecondsBetweenSends)
        }
        return wasSent
    }
}
