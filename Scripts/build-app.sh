#!/bin/bash
# Nonstop.app을 만들고 서명함. 설치하거나 실행하지 않음
set -euo pipefail
cd "$(dirname "$0")/.."

scratch=.work/cache/swift-release
app="$PWD/.work/build/Nonstop.app"
swift build -c release --scratch-path "$scratch"
bin="$(swift build -c release --scratch-path "$scratch" --show-bin-path)"

# 지난번에 만든 파일이 남아 함께 서명되지 않게 비움
rm -rf "$app"
mkdir -p "$app/Contents/"{MacOS,Resources,Frameworks,Library/LaunchDaemons}
cp Resources/Info.plist "$app/Contents/"
cp Resources/com.seongmin.Nonstop.Helper.plist "$app/Contents/Library/LaunchDaemons/"
cp "$bin/"{Nonstop,NonstopHelper,nonstopctl} "$app/Contents/MacOS/"
strip -x "$app/Contents/MacOS/"{Nonstop,NonstopHelper,nonstopctl}
sparkle="$(find "$scratch/artifacts" -path '*macos-arm64*' -name Sparkle.framework | head -1)"
ditto "$sparkle" "$app/Contents/Frameworks/Sparkle.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/Nonstop"
cp LICENSE "$app/Contents/Resources/"
cp "$scratch/artifacts/sparkle/Sparkle/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE"
# actool은 데몬이 실행해 상대 경로의 기준이 다를 수 있음
xcrun actool "$PWD/Resources/AppIcon.icon" "$PWD/Resources/Assets.xcassets" --compile "$app/Contents/Resources" --app-icon AppIcon --accent-color AccentColor --platform macosx \
    --minimum-deployment-target 26.0 --output-partial-info-plist "$PWD/.work/build/icon.plist" --errors --warnings >/dev/null
for catalog in Localizable InfoPlist; do
    xcrun xcstringstool compile "Resources/$catalog.xcstrings" --output-directory "$app/Contents/Resources"
done

# 만드는 곳의 umask가 077이었으면 캐시에서 복사한 파일을 설치한 사람의 다른 계정이 읽지 못함
chmod -R a+rX "$app"

identity="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Developer ID Application/ {print $2; exit}')}"
[ -n "$identity" ] || { echo "Developer ID Application 인증서가 없습니다." >&2; exit 1; }
# 앱, 도우미, 명령어는 서로의 팀과 식별자를 확인하므로 식별자를 직접 지정함
sign() { codesign --force --options runtime --timestamp="${TIMESTAMP:-none}" --sign "$identity" "$@"; }
# 안쪽부터 서명해야 바깥 서명이 맞음
framework="$app/Contents/Frameworks/Sparkle.framework"
sign "$framework/Versions/B/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$framework/Versions/B/XPCServices/Downloader.xpc"
sign "$framework/Versions/B/Autoupdate"
sign "$framework/Versions/B/Updater.app"
sign "$framework"
sign --identifier com.seongmin.Nonstop.Helper "$app/Contents/MacOS/NonstopHelper"
sign --identifier com.seongmin.Nonstop.CLI "$app/Contents/MacOS/nonstopctl"
sign --entitlements Resources/Nonstop.entitlements "$app"
codesign --verify --deep --strict "$app"
echo "$app"
