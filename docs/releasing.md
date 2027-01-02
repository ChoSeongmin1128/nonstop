# 릴리스

`Scripts/release.sh`가 만들기(`build`)와 게시(`publish`)를 나눠서 함. `publish`는 `--confirm`이 없으면 할 일과 막는 문제만 보여 줌.

## 처음 한 번

### 1. 도구

- Xcode 27.3, `gh`(`ChoSeongmin1128`로 로그인), Homebrew
- `pipx install dmgbuild`. Homebrew의 Python이 바뀌어 실행되지 않으면 `pipx reinstall dmgbuild`

### 2. 공증 자격

터미널에서 묻는 값을 직접 입력함. 이름은 자유롭게 정함.

```bash
xcrun notarytool store-credentials <공증 프로파일 이름>
```

### 3. Sparkle 키

이 앱만의 키를 만듦. 다른 앱의 키를 쓰지 않도록 `--account`를 꼭 붙임.

```bash
swift build -c release --scratch-path .work/cache/swift-release
.work/cache/swift-release/artifacts/sparkle/Sparkle/bin/generate_keys --account <키 계정 이름>
```

- 개인키는 로그인 키체인에 저장되고, 출력된 공개키를 `Resources/Info.plist`의 `SUPublicEDKey`에 넣음
- 공개키를 다시 볼 때는 같은 명령에 `-p`를 붙임
- 개인키는 `-x <파일>`로 내보내 비밀 보관함에 넣고 파일은 지움. 잃어버리면 설치된 앱에 서명된 업데이트를 보낼 수 없음

#### 키를 다루는 명령은 버릴 키로 먼저 확인

키를 읽거나 복사하거나 내보내는 명령과 스크립트는, 처음 쓰거나 고쳤을 때 버릴 키로 먼저 돌려 화면과 기록에 키가 나오지 않는지 봄. 실제 키는 그 뒤에 씀.

```bash
(umask 077; openssl rand -base64 32 > .work/throwaway.key)
echo test > .work/throwaway.txt
.work/cache/swift-release/artifacts/sparkle/Sparkle/bin/sign_update --ed-key-file .work/throwaway.key .work/throwaway.txt
```

- 위는 서명 명령의 예임. 확인할 명령에 `.work/throwaway.key`를 대신 넣음
- `sign_update`는 `.md`와 `.xml` 파일 안에 서명을 적어 넣으므로 저장소의 파일을 주지 않음
- 키체인에서 읽는 명령은 `generate_keys --account <버릴 계정 이름>`으로 만든 키로 봄
- 실제 키가 화면이나 기록에 한 번이라도 나왔으면 그 키는 버리고 새로 만듦

### 4. 이 맥의 이름

`.work/release.env`에 적음. 커밋되지 않음. 비밀값은 넣지 않고 키체인 항목의 이름만 적음.

```bash
SIGN_IDENTITY=<Developer ID Application 인증서의 SHA-1>
NOTARY_PROFILE=<공증 프로파일 이름>
SPARKLE_KEY_ACCOUNT=<키 계정 이름>
TAP_DIR=<homebrew-tap 저장소의 절대 경로>
```

인증서가 여럿이면 `security find-identity -v -p codesigning`에서 하나를 골라 계속 같은 것을 씀.

### 5. 저장소와 Pages

저장소를 공개로 바꾼 뒤 빈 `gh-pages` 브랜치를 올리고, GitHub 저장소의 Settings > Pages에서 `gh-pages`의 `/ (root)`를 고름.

```bash
git push origin "$(git commit-tree "$(git hash-object -w -t tree /dev/null)" -m Pages):refs/heads/gh-pages"
```

## 릴리스 순서

1. `Resources/Info.plist`의 `CFBundleShortVersionString`을 새 버전으로, `CFBundleVersion`을 이전보다 큰 정수로 바꿈. Sparkle은 `CFBundleVersion`으로 새 버전인지 판단함
2. `docs/release-notes/<버전>.md`를 씀. GitHub 릴리스와 앱의 업데이트 창에 함께 나옴
3. 시험을 돌리고 커밋해 `main`에 올림
4. 만듦. 커밋하지 않은 변경이 있으면 멈춤

   ```bash
   Scripts/release.sh build
   ```

5. [게시 전 확인](#게시-전-확인)을 모두 마침. 하나라도 하지 않았거나 틀렸으면 게시하지 않음
6. 게시할 내용을 보고, 막는 문제가 없으면 게시함

   ```bash
   Scripts/release.sh publish <버전>
   Scripts/release.sh publish <버전> --confirm
   ```

7. 게시된 cask를 검사함

   ```bash
   brew update
   brew audit --cask --strict --online choseongmin1128/tap/nonstop
   brew livecheck --cask choseongmin1128/tap/nonstop
   ```

8. 이전 버전이 설치된 맥에서 앱 안 업데이트와 `brew upgrade`를 확인함(첫 버전은 해당 없음)

공증과 게시 없이 과정만 볼 때는 `Scripts/release.sh rehearse`를 씀. 결과는 `.work/release-rehearsal`에 따로 두며 게시할 수 없음.

## 게시 전 확인

지원하는 macOS마다(26과 최신) 가상 머신에서 `.work/release/<버전>`의 DMG로 봄. 확인한 것마다 macOS 버전과 결과를 적고, 고쳐서 다시 만들었으면 바뀐 DMG로 처음부터 다시 봄.

| 순서 | 할 일 | 맞는 결과 |
|---|---|---|
| 받기 | 브라우저로 받아 엶. 게시 전이라 가상 머신 안의 로컬 주소에서 받음 | Gatekeeper가 막지 않고, DMG 창에서 옮기는 방법이 보임 |
| 설치 | 응용 프로그램 폴더로 옮김. DMG 안에서 바로 열어 옮기기도 함 | 하나만 설치되고, 옮긴 앱이 열림 |
| 첫 실행 | 도우미를 허용함 | 패널이 저절로 보이고, 허용하면 켜짐 |
| 여닫기 | 메뉴 막대 아이콘을 두 번 누름 | 패널이 열리고 닫힘 |
| 지우고 다시 설치 | 앱을 휴지통에 넣고 같은 DMG로 다시 설치함. 도우미 허용은 그대로 둠 | 다시 허용하지 않아도 켜짐 |
| 업데이트 | 이전 버전에서 앱 안 업데이트로 올림. 게시 전에는 버릴 키와 로컬 appcast로 만든 시험본을 씀 | 새 버전으로 다시 열리고, 켜진 상태와 끝 시각이 이어짐 |

이어서 평소에 쓰는 조합을 설치한 앱의 패널에서 직접 눌러 봄. 끝 시각은 기다려서 실제로 꺼지는지 봄.

| 조합 | 맞는 결과 |
|---|---|
| 어댑터 연결, 무기한 | 끌 때까지 켜져 있음 |
| 어댑터 연결, 시간 지정 | 그 시각에 꺼지고, 어댑터가 연결돼 있어도 다시 켜지지 않음 |
| 어댑터 연결, 끄고 다시 켜기 | 바로 꺼지고 바로 켜짐 |
| 켜 둔 채 시간 바꾸기 | 새 시각이 보이고 그 시각에 꺼짐 |
| 켜 둔 채 앱을 종료하고 다시 열기 | 종료하면 잠자기 설정이 돌아오고, 다시 열면 설정대로 됨 |
| 입력 없이 두기 | 정한 시간 뒤 어두워지고, 입력하면 밝기와 색이 돌아옴 |
| 에이전트가 `nonstopctl`로 켜고 끄기 | 자기가 켠 것만 꺼짐 |

가상 머신에는 덮개, 배터리, 외부 모니터가 없음. 이번 버전에서 이 셋에 관한 코드를 바꿨으면 실제 맥에서 확인하고, 하지 못했으면 게시를 정하기 전에 무엇을 확인하지 못했는지 밝힘.

## build가 하는 일

| 순서 | 하는 일 | 막는 문제 |
|---|---|---|
| 앱 | `Scripts/build-app.sh`에 Apple 시각을 주어 만들고 서명, 식별자, 파일 권한, 업데이트 설정을 검사함 | 도우미나 Sparkle의 서명이 달라 켜지지 않는 앱, 다른 계정에서 열리지 않는 앱 |
| 앱 공증 | 앱을 공증하고 결과를 붙임 | 인터넷 없이 처음 열 때 막히는 앱 |
| DMG | DMG를 만들고 서명, 공증한 뒤 마운트해 안의 앱을 다시 검사함 | Gatekeeper가 막는 DMG |
| appcast | 이 버전 하나만 든 `appcast.xml`을 만들고 서명함. 앱에 든 공개키로 DMG 서명을 확인함 | 설치된 앱이 거부하는 업데이트, 옛 항목에 섞인 새 서명 |
| cask | DMG의 SHA-256을 넣은 cask를 만들고 `brew style`로 검사함 | 값이 틀린 cask |

서명한 `appcast.xml`은 한 글자라도 고치면 서명이 깨짐. 고칠 것이 있으면 `build`부터 다시 함.

## 게시가 중간에 멈췄을 때

같은 `publish <버전> --confirm`을 다시 실행함. 끝난 단계는 건너뜀. 이때 `build`는 다시 하지 않음. 다시 만들면 DMG가 달라져 이미 올린 릴리스와 맞지 않음.

| 멈춘 곳 | 상태 |
|---|---|
| GitHub 릴리스 | 설치된 앱과 Homebrew에는 아직 보이지 않음 |
| appcast | DMG는 받을 수 있고 업데이트는 아직 보이지 않거나 퍼지는 중임. Pages 배포 상태를 봄 |
| Homebrew tap | 앱 안 업데이트는 나갔고 Homebrew만 이전 버전임 |

## 되돌리기

이미 업데이트한 앱은 낮은 버전으로 되돌아가지 않음. 문제가 있으면 새 업데이트를 막은 뒤 더 높은 버전으로 고쳐서 냄.

1. 업데이트를 멈춤: `gh-pages`의 마지막 커밋을 되돌림. 이전 `appcast.xml`은 서명까지 그대로 돌아옴. 첫 버전이면 `appcast.xml`이 없어져 앱의 업데이트 확인이 실패함

   ```bash
   git fetch origin gh-pages
   git push origin "$(git commit-tree "FETCH_HEAD~1^{tree}" -p FETCH_HEAD -m "이전 appcast로 되돌림"):refs/heads/gh-pages"
   ```

2. Homebrew를 되돌림: tap에서 `Casks/nonstop.rb`를 바꾼 커밋을 `git revert`하고 올림. 새로 설치하는 사람은 이전 버전을 받음
3. GitHub 릴리스를 Pre-release로 바꿔 최신 버전에서 내림. 태그와 DMG는 지우거나 바꾸지 않음. cask의 SHA-256과 appcast 서명이 그 파일을 가리킴
4. 고친 뒤 버전과 `CFBundleVersion`을 올려 다시 릴리스함

## Homebrew cask에서 정한 것

- `depends_on macos:`는 큰 버전만 받음([Cask Cookbook](https://docs.brew.sh/Cask-Cookbook#depends_on-macos)). 앱의 최소 버전이 26.0이라 `:tahoe`(26)와 맞음
- `uninstall`에는 `quit`만 둠. 앱이 끝날 때 도우미가 잠자기 설정을 되돌리고 스스로 끝남
- `uninstall`은 `brew upgrade` 때도 실행됨. 여기서 `launchctl`로 도우미를 지우면 macOS는 허용된 상태로 보는데 도우미는 없어 새 앱이 연결하지 못할 수 있으므로 `zap`에만 둠
- `/Library/Application Support/Nonstop`은 root 소유라 `zap`에서 `delete`로 지움. 관리자 암호를 물음

## 배너

`docs/images/panel-light.png`와 `panel-dark.png`를 바꾸고 `Scripts/render-banner.sh`를 실행하면 `banner-light.png`와 `banner-dark.png`가 다시 만들어짐. 패널 그림은 모서리 밖이 투명한 PNG이고 너비 856픽셀 이상이면 됨.

## DMG 배경

`Resources/DiskImage/background.svg`를 고치고 `Scripts/render-dmg-background.sh`를 실행하면 `background.png`와 `background@2x.png`가 다시 만들어짐. 아이콘 자리는 `Scripts/dmg-settings.py`에 있고 배경의 두 고리에 맞춰 둠. Finder는 배경이 어두워도 아이콘 이름을 검게 쓰므로 밝은 배경만 씀.
