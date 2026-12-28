#!/bin/bash
# Nonstop.app을 만들고 서명함. 설치하거나 실행하지 않음
set -euo pipefail
cd "$(dirname "$0")/.."

scratch=.work/cache/swift-release
app="$PWD/.work/build/Nonstop.app"
swift build -c release --scratch-path "$scratch"
bin="$(swift build -c release --scratch-path "$scratch" --show-bin-path)"

mkdir -p "$app/Contents/"{MacOS,Resources,Library/LaunchDaemons}
cp Resources/Info.plist "$app/Contents/"
cp Resources/com.seongmin.Nonstop.Helper.plist "$app/Contents/Library/LaunchDaemons/"
cp "$bin/"{Nonstop,NonstopHelper,nonstopctl} "$app/Contents/MacOS/"
strip -x "$app/Contents/MacOS/"{Nonstop,NonstopHelper,nonstopctl}
# actool은 데몬이 실행해 상대 경로의 기준이 다를 수 있음
xcrun actool "$PWD/Resources/AppIcon.icon" "$PWD/Resources/Assets.xcassets" --compile "$app/Contents/Resources" --app-icon AppIcon --accent-color AccentColor --platform macosx \
    --minimum-deployment-target 27.3 --output-partial-info-plist "$PWD/.work/build/icon.plist" --errors --warnings >/dev/null

identity="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2; exit}')}"
[ -n "$identity" ] || { echo "Developer ID Application 인증서가 없습니다." >&2; exit 1; }
# 앱, 도우미, 명령어는 서로의 팀과 식별자를 확인하므로 식별자를 직접 지정함
sign() { codesign --force --options runtime --timestamp="${TIMESTAMP:-none}" --sign "$identity" "$@"; }
sign --identifier com.seongmin.Nonstop.Helper "$app/Contents/MacOS/NonstopHelper"
sign --identifier com.seongmin.Nonstop.CLI "$app/Contents/MacOS/nonstopctl"
sign --entitlements Resources/Nonstop.entitlements "$app"
codesign --verify --deep --strict "$app"
echo "$app"
