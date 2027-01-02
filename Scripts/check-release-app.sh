#!/bin/bash
# 배포할 Nonstop.app의 서명, 식별자, 업데이트 설정을 검사함. 앱을 바꾸지 않음
set -euo pipefail
app="${1:?사용법: Scripts/check-release-app.sh <Nonstop.app>}"
contents="$app/Contents"
team=5YG4V2PLZV
problems=()

expect() { [ "$2" = "$3" ] || problems+=("$1: '$3'(필요한 값 '$2')"); }
app_info() { /usr/libexec/PlistBuddy -c "Print :$1" "$contents/Info.plist" 2>/dev/null || true; }
signature_value() { sed -n "s/^$1=//p" <<<"$signature"; }

expect "번들 식별자" com.seongmin.Nonstop "$(app_info CFBundleIdentifier)"
expect "최소 macOS" 26.0 "$(app_info LSMinimumSystemVersion)"
expect "SUFeedURL" https://choseongmin1128.github.io/nonstop/appcast.xml "$(app_info SUFeedURL)"
expect "SUPublicEDKey 바이트 수" 32 "$(app_info SUPublicEDKey | base64 -d 2>/dev/null | wc -c | tr -d ' ')"
expect "SUVerifyUpdateBeforeExtraction" true "$(app_info SUVerifyUpdateBeforeExtraction)"
expect "SURequireSignedFeed" true "$(app_info SURequireSignedFeed)"
[[ "$(app_info CFBundleShortVersionString)" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || problems+=("버전이 숫자 세 자리가 아님")
[[ "$(app_info CFBundleVersion)" =~ ^[1-9][0-9]*$ ]] || problems+=("CFBundleVersion이 양의 정수가 아님")
[ -f "$contents/Library/LaunchDaemons/com.seongmin.Nonstop.Helper.plist" ] || problems+=("도우미 launchd plist 없음")
[ -d "$contents/Frameworks/Sparkle.framework" ] || problems+=("Sparkle.framework 없음")
otool -l "$contents/MacOS/Nonstop" | grep -q 'path @\(loader\|executable\)_path/../Frameworks ' || problems+=("Nonstop의 rpath에 ../Frameworks 없음")

# 앱, 도우미, 명령어는 서로의 팀과 식별자를 확인하므로 하나라도 다르면 연결되지 않음
for program_and_identifier in Nonstop:com.seongmin.Nonstop NonstopHelper:com.seongmin.Nonstop.Helper nonstopctl:com.seongmin.Nonstop.CLI; do
    signature="$(codesign -dvv "$contents/MacOS/${program_and_identifier%%:*}" 2>&1 || true)"
    expect "${program_and_identifier%%:*} 서명 식별자" "${program_and_identifier#*:}" "$(signature_value Identifier)"
done

while IFS= read -r -d '' file; do
    [[ "$(file --brief "$file")" == *Mach-O* ]] || continue
    name="${file#"$contents"/}"
    signature="$(codesign -dvv "$file" 2>&1 || true)"
    expect "$name 서명 팀" "$team" "$(signature_value TeamIdentifier)"
    grep -q '^CodeDirectory .*flags=.*runtime' <<<"$signature" || problems+=("$name: hardened runtime 없음")
    [ -n "$(signature_value Timestamp)" ] || problems+=("$name: 서명에 Apple 시각 없음")
    ! codesign -d --entitlements - --xml "$file" 2>/dev/null | grep -q get-task-allow || problems+=("$name: 디버그 권한(get-task-allow) 있음")
done < <(find "$contents" -type f -print0)

files_others_cannot_open="$(find "$app" ! -type l \( ! -perm -a+r -o -perm -u+x ! -perm -a+x \))"
[ -z "$files_others_cannot_open" ] || problems+=("다른 계정이 열 수 없는 파일: $files_others_cannot_open")
codesign --verify --deep --strict "$app" 2>/dev/null || problems+=("codesign 검증 실패")
files_with_home_path="$(LC_ALL=C grep -rlaF "$HOME/" "$contents" || true)"
[ -z "$files_with_home_path" ] || problems+=("만든 사람의 홈 폴더 경로가 들어 있음: $files_with_home_path")

if [ "${#problems[@]}" -gt 0 ]; then
    echo "앱 검사 실패: $app" >&2
    printf -- '- %s\n' "${problems[@]}" >&2
    exit 1
fi
echo "앱 검사 통과: Nonstop $(app_info CFBundleShortVersionString)($(app_info CFBundleVersion))"
