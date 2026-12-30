<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner-dark.png">
    <img src="docs/images/banner-light.png" alt="Nonstop. Close the lid. Keep working." width="100%">
  </picture>
</p>

<p align="center">덮개를 닫아도 맥이 잠들지 않게 하는 메뉴 막대 앱입니다.</p>

<p align="center">
  <a href="https://github.com/ChoSeongmin1128/nonstop/releases/latest"><img src="https://img.shields.io/github/v/release/ChoSeongmin1128/nonstop?label=release&color=3f7f63" alt="최신 버전"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-4b5563" alt="macOS 26 이상">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-4b5563" alt="GPL-3.0 라이선스"></a>
</p>

<p align="center"><a href="README.md">English</a> | 한국어</p>

## 설치

macOS 26 이상이 필요합니다.

```bash
brew install --cask choseongmin1128/tap/nonstop
```

[릴리스](https://github.com/ChoSeongmin1128/nonstop/releases/latest)에서 DMG를 받아 Nonstop을 응용 프로그램 폴더로 옮겨도 됩니다. 옮긴 뒤 Nonstop을 열면 독이 아니라 메뉴 막대에 나타납니다.

처음 켤 때 시스템 설정이 열리면 [백그라운드 활동을 허용](#권한)해 주세요.

## 기능

- 외부 모니터가 없어도, 배터리로 쓰는 중에도 덮개를 닫은 맥을 깨어 있게 합니다.
- 2시간 뒤나 정한 시각에 꺼지게 하거나, 직접 끌 때까지 켜 둘 수 있습니다.
- 입력이 없으면 맥을 잠그지 않고 화면만 어둡게 합니다. 화면을 계속 켜 둘 수도 있습니다.
- 전원 어댑터를 연결하거나 지정한 Wi-Fi에 연결되면 저절로 켜집니다.
- 배터리가 부족하면 꺼집니다. 기준은 20%이고 바꿀 수 있습니다. 모니터 없이 덮은 채 macOS가 과열로 성능을 제한할 때도 꺼지고, 식으면 다시 켜집니다.
- 전원 어댑터와 모니터 없이 덮은 동안 앱을 느리게 해 배터리를 아낄 수 있습니다. 느리게 하지 않을 앱은 직접 고릅니다.
- 스크립트와 AI 에이전트가 `nonstopctl`로 맥을 켜 둘 수 있습니다.
- 한국어, 영어, 일본어, 중국어 간체를 지원합니다.

전원 어댑터를 연결할 때 켜지는 기능은 처음부터 켜져 있으며, 설정에서 끌 수 있습니다.

## 명령어

에이전트는 자기 이름과 끝나는 시간을 함께 알립니다. 자기가 켠 것만 끌 수 있고, 배터리와 과열 제한은 바꿀 수 없습니다.

```bash
nonstopctl on --agent my-agent --for 2h --note "테스트 실행"
nonstopctl on --agent my-agent --until 22:30
nonstopctl status --json
nonstopctl off --agent my-agent
```

`status`는 배터리를 아끼려고 앱을 느리게 하는 중인지도 알려 줍니다(JSON의 `isSavingBattery`). 에이전트는 이 값을 보고 무거운 빌드를 미룰 수 있습니다. `nonstopctl on`을 실행한 앱은 켜 둔 동안 느려지지 않습니다.

어두워진 화면을 사람이 볼 수 있게 켤 때는 이렇게 합니다.

```bash
nonstopctl screen on --agent my-agent --for 10m
nonstopctl screen off --agent my-agent
```

이름은 세션마다 다르게 정하고, Nonstop을 열어 둔 상태에서 사용하세요. Homebrew로 설치하면 `nonstopctl`을 바로 쓸 수 있습니다. DMG로 설치했다면 `/Applications/Nonstop.app/Contents/MacOS/nonstopctl`을 실행하세요.

## 권한

| 권한 | 필요한 때 | 까닭 |
|---|---|---|
| 백그라운드 앱 활동 | 처음 한 번, 관리자 승인 | 시스템의 잠자기 설정을 바꾸는 도우미를 실행합니다 |
| 위치 | Wi-Fi 조건을 쓸 때만 | 이 권한이 없으면 macOS가 Wi-Fi 이름을 알려 주지 않습니다 |

손쉬운 사용, 화면 기록, 전체 디스크 접근 권한은 요청하지 않습니다.

## 동작 방식

Nonstop이 켜져 있는 동안 root로 실행되는 작은 도우미가 `pmset disablesleep`을 1로 바꿉니다. 모니터 없이 덮개를 닫아도 맥이 깨어 있게 하는 설정입니다. Nonstop을 끄거나 종료하면 0으로 되돌리고, 앱이 비정상 종료되어도 되돌립니다. 다른 프로그램이 먼저 켜 둔 설정은 건드리지 않습니다.

배터리를 아낄 때는 다른 앱의 우선순위를 macOS가 백그라운드 작업에 쓰는 수준으로 낮춥니다(`taskpolicy -b`와 같음). 덮개가 닫혀 있고 전원 어댑터와 모니터가 없는 동안에만 낮추고, 하나라도 바뀌면 바로 되돌립니다. Nonstop이 비정상 종료되면 도우미가 되돌립니다. 이 기능은 처음에 꺼져 있습니다. macOS가 스스로 하는 일과 T3 Code, 많이 쓰는 원격 접속과 VPN 앱은 느리게 하지 않으며, 앱은 설정에서 바꿀 수 있습니다.

잠자기 설정은 `pmset -g`의 `SleepDisabled` 값으로 직접 확인할 수 있습니다.

## 알려진 한계

- 덮은 채 깨어 있는 맥은 따뜻해지고 배터리를 씁니다. 켜 둔 채 가방에 오래 넣어 두지 마세요.
- macOS 26에서는 덮은 채 켜 두기, 배터리 제한, 외부 모니터를 아직 확인하지 못했습니다.
- 외부 모니터 없이 덮어 두는 것은 전원 어댑터를 연결한 채 8시간, 배터리로 약 40분 동안 시험했습니다.
- 화면을 어둡게 하는 기능은 외부 모니터에서 시험했고, 내장 화면에서는 아직 확인하지 못했습니다. DDC/CI를 지원하지 않는 모니터는 화면만 검어지고 백라이트 밝기는 그대로입니다.
- 깨우기 예약 기능이 있지만, 잠든 맥이 실제로 깨어나는지는 아직 확인하지 못했습니다.
- 앱을 느리게 해서 배터리를 얼마나 아끼는지는 아직 재지 못했습니다.
- 핫 코너처럼 직접 건 잠금은 막지 못합니다.
- 화면이 어두워진 뒤에 시작된 영상은 화면을 다시 켜지 못합니다. 마우스를 움직이거나 키를 누르세요.

## 지우기

먼저 Nonstop을 끄고 종료하세요.

```bash
brew uninstall --cask nonstop          # 설정과 기록은 남김
brew uninstall --zap --cask nonstop    # 설정과 기록도 지움
```

DMG로 설치했다면 응용 프로그램 폴더의 Nonstop을 휴지통으로 옮기세요. 설정과 기록까지 지우려면 `~/Library/Application Support/Nonstop`과 `/Library/Application Support/Nonstop`을 삭제하세요.

지운 뒤에도 맥이 잠들지 않으면 `pmset -g | grep SleepDisabled`를 실행해 보세요. 값이 1이고 이 설정을 쓰는 다른 앱이 없다면 `sudo pmset -a disablesleep 0`으로 되돌릴 수 있습니다.

## 소스에서 만들기

Xcode 27.3과 Developer ID Application 인증서가 필요합니다. 앱과 도우미는 같은 팀이 서명한 코드하고만 통신하므로, 서명하지 않은 앱으로는 맥을 켜 둘 수 없습니다.

```bash
swift test
Scripts/build-app.sh    # .work/build/Nonstop.app이 만들어짐
```

번역과 풀 리퀘스트는 [CONTRIBUTING.md](CONTRIBUTING.md)(영어)를 참고하세요.

## 라이선스

[GPL-3.0](LICENSE)입니다. 업데이트에는 별도 라이선스를 따르는 [Sparkle](https://sparkle-project.org)을 사용합니다.
