import CoreGraphics
import Foundation

extension DimmableMonitor {
    // 식별값은 일련번호로 만든 것이라 앞 네 글자만 적음
    var logName: String { "모니터 \(id.prefix(4))" }

    func currentLogText() async -> String {
        let brightness = await value(of: .brightness), power = await value(of: .power)
        return "\(logName) 밝기 \(brightness.logText) 전원 \(power.logText)"
    }
}

extension Int? {
    var logText: String { map(String.init) ?? "답 없음" }
}

extension ConnectedBacklights {
    func currentLogText() async -> String {
        var states: [String] = []
        for monitor in externalMonitors() { states.append(await monitor.currentLogText()) }
        return "\((states + ["화면 \(displayLogText())"]).joined(separator: ", "))"
    }
}

extension OnlineDisplays {
    static var logText: String {
        let displays = all()
        let texts = displays.map { display in
            let kind = CGDisplayIsBuiltin(display) != 0 ? "내장" : isExternal(isBuiltIn: false, vendorNumber: CGDisplayVendorNumber(display), modelNumber: CGDisplayModelNumber(display)) ? "외부" : "자리만 채우는 화면"
            let gamma = maximumGamma(of: display).map { String(format: "%.2f", $0) } ?? "모름"
            return "\(kind) \(display) 감마 \(gamma)\(CGDisplayIsAsleep(display) != 0 ? " 잠듦" : "")\(CGDisplayIsActive(display) == 0 ? " 비활성" : "")"
        }
        return "\(displays.count)개 [\(texts.joined(separator: ", "))]"
    }
}

extension BrightnessBeforeDarkening {
    var logText: String {
        let monitors = externalMonitors.sorted { $0.key < $1.key }.map { "모니터 \($0.key.prefix(4)) 밝기 \($0.value)\(wasTurnedOff($0.key) ? "(껐음)" : "")" }
        return ((builtInDisplay.map { ["내장 화면 \($0)"] } ?? []) + monitors).joined(separator: ", ")
    }
}
