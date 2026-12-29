import CoreFoundation
import CoreGraphics
import Darwin
import IOKit

// 화면 밝기, 외부 모니터 명령, 즉시 잠금, 프로세스를 맡은 앱, 임시 자리에서 실행된 앱의 원래 자리는 공개 API가 없음. 함수가 없어지면 nil이 되어 그 동작만 하지 않음
enum PrivateFrameworkFunction {
    static let canChangeBrightness: (@convention(c) (CGDirectDisplayID) -> Bool)? = function("DisplayServicesCanChangeBrightness", in: displayServices)
    static let getBrightness: (@convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32)? = function("DisplayServicesGetBrightness", in: displayServices)
    static let setBrightness: (@convention(c) (CGDirectDisplayID, Float) -> Int32)? = function("DisplayServicesSetBrightness", in: displayServices)
    static let lockScreenImmediately: (@convention(c) () -> Int32)? = function("SACLockScreenImmediate", in: login)

    static let makeMonitorConnection: (@convention(c) (CFAllocator?, io_service_t) -> Unmanaged<CFTypeRef>?)? = function("IOAVServiceCreateWithService", in: ioKit)
    static let copyMonitorIdentification: (@convention(c) (CFTypeRef, UnsafeMutablePointer<Unmanaged<CFData>?>) -> IOReturn)? = function("IOAVServiceCopyEDID", in: ioKit)
    static let readFromMonitor: (@convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn)? = function("IOAVServiceReadI2C", in: ioKit)
    static let writeToMonitor: (@convention(c) (CFTypeRef, UInt32, UInt32, UnsafeMutableRawPointer, UInt32) -> IOReturn)? = function("IOAVServiceWriteI2C", in: ioKit)

    static let responsibleProcess: (@convention(c) (pid_t) -> pid_t)? = function("responsibility_get_pid_responsible_for_pid", in: quarantine)

    static let originalLocationOfTemporaryCopy: (@convention(c) (CFURL, UnsafeMutablePointer<Unmanaged<CFError>?>?) -> Unmanaged<CFURL>?)? = function("SecTranslocateCreateOriginalPathForURL", in: security)

    private static let ioKit = "/System/Library/Frameworks/IOKit.framework/IOKit"
    private static let displayServices = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
    private static let quarantine = "/usr/lib/system/libquarantine.dylib"
    private static let security = "/System/Library/Frameworks/Security.framework/Security"
    private static let login = "/System/Library/PrivateFrameworks/login.framework/login"

    private static func function<Function>(_ name: String, in frameworkPath: String) -> Function? {
        guard let framework = dlopen(frameworkPath, RTLD_LAZY), let symbol = dlsym(framework, name) else { return nil }
        return unsafeBitCast(symbol, to: Function.self)
    }
}
