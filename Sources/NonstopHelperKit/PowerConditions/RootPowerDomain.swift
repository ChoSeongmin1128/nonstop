import IOKit

enum RootPowerDomain {
    static func boolProperty(_ name: String) -> Bool? {
        let service = matchingService()
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, name as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool
    }

    static func matchingService() -> io_service_t {
        IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    }
}
