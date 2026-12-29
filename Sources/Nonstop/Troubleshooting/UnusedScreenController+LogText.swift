extension UnusedScreenController.Use {
    var logText: String {
        switch self {
        case .openingApp: "앱을 엶"
        case .mouse: "마우스"
        case .key: "키 입력"
        case .inputWhileLockedOrOff: "잠기거나 꺼진 동안의 입력"
        case .turningOnOrOff: "켜거나 끔"
        case .lid: "덮개"
        case .displaysWaking: "화면이 깨어남"
        case .videoOrMeeting: "영상이나 회의"
        }
    }
}
