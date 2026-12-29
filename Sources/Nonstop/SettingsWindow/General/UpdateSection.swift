import NonstopCore
import SwiftUI

struct UpdateSection: View {
    private static let releasesURL = URL(string: "https://github.com/ChoSeongmin1128/nonstop/releases")!

    @Bindable var appUpdate: AppUpdate
    let canInstall: Bool
    let currentVersion: String

    var body: some View {
        if let checkForUpdates = appUpdate.checkForUpdates {
            Section("업데이트") {
                SettingSwitch(title: String(localized: "자동으로 업데이트 확인"), isOn: $appUpdate.checksAutomatically)
                LabeledContent {
                    HStack {
                        Link("변경 사항", destination: Self.releasesURL).foregroundStyle(Color.accentGreen)
                        if let version = appUpdate.versionReadyToInstall {
                            Button("\(version) 업데이트", action: appUpdate.startInstalling).disabled(!canInstall)
                        } else {
                            Button("지금 확인", action: checkForUpdates).disabled(isBusy)
                        }
                    }
                } label: {
                    SettingLabel(title: String(localized: "버전 \(currentVersion)"), caption: progressText)
                }
            }
        }
    }

    private var isBusy: Bool {
        switch appUpdate.progress {
        case .checking, .downloading, .installing: true
        case .notStarted, .upToDate, .readyToInstall, .failed: false
        }
    }

    private var progressText: String? {
        switch appUpdate.progress {
        case .notStarted, .readyToInstall: nil
        case .checking: String(localized: "확인 중…")
        case .upToDate: String(localized: "최신 버전입니다.")
        case .downloading(let version): String(localized: "\(version) 다운로드 중…")
        case .installing: String(localized: "설치 중…")
        case .failed(let message): message
        }
    }
}
