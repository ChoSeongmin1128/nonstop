#!/bin/bash
# Nonstop 배포본을 만들고 게시함. 순서와 되돌리는 법은 docs/releasing.md에 있음
set -euo pipefail
# 만드는 곳의 umask가 077이면 DMG와 cask도 만든 사람만 읽을 수 있음
umask 022
cd "$(dirname "$0")/.."

repository=ChoSeongmin1128/nonstop
github_account=ChoSeongmin1128
feed_url=https://choseongmin1128.github.io/nonstop/appcast.xml
swift_artifacts=.work/cache/swift-release/artifacts

usage() {
    cat <<'USAGE'
사용법:
  Scripts/release.sh build                     앱, DMG, 공증, appcast, cask를 .work/release/<버전>에 만듦
  Scripts/release.sh rehearse [Nonstop.app]    공증 없이 .work/release-rehearsal/<버전>에 만듦. 앱을 주면 복사해 씀
  Scripts/release.sh publish <버전>            게시할 내용과 막는 문제만 보여 줌
  Scripts/release.sh publish <버전> --confirm  GitHub 릴리스, appcast, tap 순서로 게시함
USAGE
}

fail() { echo "오류: $*" >&2; exit 1; }
step() { printf '\n== %s\n' "$*"; }
app_info() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist"; }
sha256() { shasum -a 256 "$1" | cut -d' ' -f1; }

load_release_names() {
    [ ! -f .work/release.env ] || source .work/release.env
    local name
    for name in "$@"; do [ -n "${!name:-}" ] || fail ".work/release.env에 $name 값이 없습니다. docs/releasing.md를 보십시오."; done
}

sparkle_tool() {
    local folder="${SPARKLE_TOOLS_DIR:-$swift_artifacts/sparkle/Sparkle/bin}"
    [ -x "$folder/$1" ] || fail "Sparkle 도구가 없습니다: $folder/$1"
    echo "$folder/$1"
}

notarize_and_staple() {
    local stapled="$1" submitted="$2" result
    result="$(xcrun notarytool submit "$submitted" --keychain-profile "$NOTARY_PROFILE" --wait --timeout 30m --output-format json)" || true
    if [ "$(jq -r .status <<<"$result")" != Accepted ]; then
        echo "$result" >&2
        xcrun notarytool log "$(jq -r .id <<<"$result")" --keychain-profile "$NOTARY_PROFILE" >&2 || true
        fail "공증을 받지 못했습니다: $submitted"
    fi
    xcrun stapler staple "$stapled"
}

check_app_in_dmg() {
    local dmg="$1" mount_point status=0
    mount_point="$(mktemp -d /tmp/nonstop-dmg.XXXXXX)"
    hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount_point" "$dmg"
    {
        [ "$(readlink "$mount_point/Applications")" = /Applications ] &&
            Scripts/check-release-app.sh "$mount_point/Nonstop.app"
    } || status=1
    hdiutil detach -quiet "$mount_point" || hdiutil detach -quiet -force "$mount_point"
    rmdir "$mount_point"
    [ "$status" = 0 ] || fail "DMG 안의 앱이 검사를 통과하지 못했습니다."
}

# brew style은 .work처럼 점으로 시작하는 폴더 안의 파일을 cask로 보지 않음
check_cask_style() {
    local folder status=0
    folder="$(mktemp -d /tmp/nonstop-cask.XXXXXX)"
    mkdir "$folder/Casks"
    cp "$1" "$folder/Casks/"
    brew style "$folder/Casks/nonstop.rb" || status=1
    /usr/bin/trash "$folder"
    [ "$status" = 0 ] || fail "cask가 brew style을 통과하지 못했습니다."
}

make_release() {
    local notarizes="$1" existing_app="${2:-}" parent=.work/release source_commit
    local -a sparkle_key
    if [ "$notarizes" = yes ]; then load_release_names SIGN_IDENTITY NOTARY_PROFILE SPARKLE_KEY_ACCOUNT; else parent=.work/release-rehearsal; load_release_names SIGN_IDENTITY; fi
    # 키 파일은 키체인을 쓰지 않고 연습할 때만 씀
    if [ "$notarizes" = no ] && [ -n "${SPARKLE_KEY_FILE:-}" ]; then sparkle_key=(--ed-key-file "$SPARKLE_KEY_FILE"); else load_release_names SPARKLE_KEY_ACCOUNT; sparkle_key=(--account "$SPARKLE_KEY_ACCOUNT"); fi
    # Homebrew의 Python이 바뀌면 dmgbuild가 깨지므로 공증을 기다리기 전에 실행해 봄
    dmgbuild --help >/dev/null || fail "dmgbuild를 실행할 수 없습니다. pipx install dmgbuild 또는 pipx reinstall dmgbuild를 실행하십시오."

    source_commit="$(git rev-parse HEAD)"
    [ -z "$(git status --porcelain)" ] || source_commit+=-with-uncommitted-changes
    if [ "$notarizes" = yes ] && [[ "$source_commit" == *-* ]]; then fail "커밋하지 않은 변경이 있습니다. 게시할 앱은 커밋에서 만듭니다."; fi

    step "앱"
    if [ -z "$existing_app" ]; then
        SIGN_IDENTITY="$SIGN_IDENTITY" TIMESTAMP=http://timestamp.apple.com/ts01 Scripts/build-app.sh
        existing_app=.work/build/Nonstop.app
    fi
    local version folder app dmg notes
    version="$(app_info "$existing_app" CFBundleShortVersionString)"
    notes="docs/release-notes/$version.md"
    [ -s "$notes" ] || fail "릴리스 노트가 없습니다: $notes"
    folder="$parent/$version" app="$parent/$version/Nonstop.app" dmg="$parent/$version/Nonstop-$version.dmg"
    [ ! -e "$folder" ] || /usr/bin/trash "$folder"
    mkdir -p "$folder/archives" "$folder/Casks"
    ditto "$existing_app" "$app"
    Scripts/check-release-app.sh "$app"

    if [ "$notarizes" = yes ]; then
        step "앱 공증"
        # 앱에도 붙여야 DMG에서 꺼낸 앱이 인터넷 없이 열림
        ditto -c -k --keepParent "$app" "$folder/Nonstop.zip"
        notarize_and_staple "$app" "$folder/Nonstop.zip"
        /usr/bin/trash "$folder/Nonstop.zip"
    fi

    step "DMG"
    dmgbuild -s Scripts/dmg-settings.py -D app="$app" Nonstop "$dmg"
    codesign --force --timestamp --sign "$SIGN_IDENTITY" "$dmg"
    if [ "$notarizes" = yes ]; then
        step "DMG 공증"
        notarize_and_staple "$dmg" "$dmg"
        check_gatekeeper "$app" "$dmg"
    fi
    codesign --verify --strict "$dmg"
    check_app_in_dmg "$dmg"

    step "appcast"
    # 이전 항목을 남기면 새 서명이 옛 항목에 섞일 수 있어 빈 폴더에서 이 버전 하나만 만듦
    cp "$dmg" "$folder/archives/"
    cp "$notes" "$folder/archives/Nonstop-$version.md"
    "$(sparkle_tool generate_appcast)" "${sparkle_key[@]}" --embed-release-notes --maximum-deltas 0 \
        --link "https://github.com/$repository" --download-url-prefix "https://github.com/$repository/releases/download/v$version/" \
        -o "$folder/appcast.xml" "$folder/archives"
    /usr/bin/trash "$folder/archives"
    "$(sparkle_tool sign_update)" "${sparkle_key[@]}" --verify "$folder/appcast.xml"
    swift Scripts/check-appcast.swift "$folder/appcast.xml" "$dmg" "$app/Contents/Info.plist" "https://github.com/$repository/releases/download/v$version/Nonstop-$version.dmg"

    step "cask"
    Scripts/render-cask.sh "$version" "$(sha256 "$dmg")" >"$folder/Casks/nonstop.rb"
    check_cask_style "$folder/Casks/nonstop.rb"

    echo "$source_commit" >"$folder/source-commit"
    step "완료: $folder"
    if [ "$notarizes" = yes ]; then echo "다음: Scripts/release.sh publish $version"; else echo "공증하지 않은 연습용이라 게시할 수 없습니다."; fi
}

check_gatekeeper() {
    local app="$1" dmg="$2"
    xcrun stapler validate -q "$app" && xcrun stapler validate -q "$dmg" &&
        spctl --assess --type execute "$app" && spctl --assess --type open --context context:primary-signature "$dmg"
}

github() { GH_TOKEN="$github_token" gh "$@"; }
remote_commit() { git ls-remote "$1" "$2" | head -1 | cut -f1; }
# 릴리스가 없으면 gh가 오류 내용을 표준 출력에 쓰므로 성공했을 때만 넘김
published_dmg_digest() {
    local digest
    digest="$(github api "repos/$repository/releases/tags/v$1" --jq ".assets[] | select(.name == \"Nonstop-$1.dmg\") | .digest" 2>/dev/null)" || return 0
    echo "$digest"
}
published_tag_commit() { remote_commit origin "refs/tags/v$1^{}"; }

print_publish_problems() {
    local version="$1" folder="$2" dmg="$3" commit head
    commit="$(cat "$folder/source-commit")" head="$(git rev-parse HEAD)"
    [ "$commit" = "$head" ] || echo "배포본을 만든 커밋($commit)이 지금 커밋($head)과 다름"
    [ "$(remote_commit origin refs/heads/main)" = "$head" ] || echo "지금 커밋이 origin/main과 다름"
    check_gatekeeper "$folder/Nonstop.app" "$dmg" >/dev/null 2>&1 || echo "공증이나 Gatekeeper 검사를 통과하지 못함"
    grep -qF "sha256 \"$(sha256 "$dmg")\"" "$folder/Casks/nonstop.rb" || echo "cask의 SHA-256이 DMG와 다름"

    local login repository_state
    login="$(github api user --jq .login)" || true
    [ "$login" = "$github_account" ] || echo "GitHub 계정이 $github_account 아님: ${login:-확인 못 함}"
    repository_state="$(github api "repos/$repository" --jq '"\(.visibility) \(.has_pages)"')" || true
    [ "$repository_state" = "public true" ] || echo "저장소가 공개가 아니거나 Pages가 꺼져 있음(공개 여부, Pages: $repository_state)"

    local tag_commit digest published_build build
    tag_commit="$(published_tag_commit "$version")"
    [ -z "$(git tag --list "v$version")" ] || [ "$(git rev-parse "v$version^{commit}")" = "$head" ] || echo "이 맥의 v$version 태그가 다른 커밋에 있음"
    [ -z "$tag_commit" ] || [ "$tag_commit" = "$head" ] || echo "v$version 태그가 이미 다른 커밋에 있음"
    digest="$(published_dmg_digest "$version")"
    [ -z "$digest" ] || [ "$digest" = "sha256:$(sha256 "$dmg")" ] || echo "v$version 릴리스에 이미 다른 DMG가 있음"
    build="$(app_info "$folder/Nonstop.app" CFBundleVersion)"
    if curl -fsSL "$feed_url" -o "$folder/published-appcast.xml" 2>/dev/null && ! cmp -s "$folder/published-appcast.xml" "$folder/appcast.xml"; then
        published_build="$(grep -o '<sparkle:version>[0-9]*' "$folder/published-appcast.xml" | grep -o '[0-9]*$' | sort -n | tail -1)"
        [ "$build" -gt "${published_build:-0}" ] || echo "CFBundleVersion($build)이 게시된 빌드($published_build)보다 크지 않음"
    fi

    [ "$(git -C "$TAP_DIR" branch --show-current)" = main ] || echo "tap이 main 브랜치가 아님"
    [ -z "$(git -C "$TAP_DIR" status --porcelain)" ] || echo "tap에 커밋하지 않은 변경이 있음"
    [ "$(remote_commit "$(git -C "$TAP_DIR" remote get-url origin)" refs/heads/main)" = "$(git -C "$TAP_DIR" rev-parse HEAD)" ] || echo "tap이 원격과 다름"
}

publish_github_release() {
    local version="$1" folder="$2" dmg="$3"
    if [ -z "$(published_tag_commit "$version")" ]; then
        [ -n "$(git tag --list "v$version")" ] || git tag -a "v$version" -m "Nonstop $version"
        git push origin "refs/tags/v$version"
    fi
    [ -n "$(published_dmg_digest "$version")" ] ||
        github release create "v$version" "$dmg" "$folder/appcast.xml" -R "$repository" --verify-tag --title "Nonstop $version" --notes-file "docs/release-notes/$version.md"
    # 앱이 받을 파일을 로그인 없이 받아 본 뒤에만 업데이트를 알림
    curl -fsSL --retry 5 --retry-all-errors "https://github.com/$repository/releases/download/v$version/Nonstop-$version.dmg" -o "$folder/downloaded.dmg"
    cmp "$folder/downloaded.dmg" "$dmg" || fail "내려받은 DMG가 만든 DMG와 다릅니다. appcast와 tap은 바꾸지 않았습니다."
}

# 작업 폴더와 브랜치를 바꾸지 않고 gh-pages에 커밋 하나를 더함
publish_appcast() {
    local version="$1" folder="$2" parent appcast_blob empty_blob tree commit
    if ! curl -fsSL "$feed_url" 2>/dev/null | cmp -s - "$folder/appcast.xml"; then
        git fetch --quiet origin gh-pages
        parent="$(git rev-parse FETCH_HEAD)"
        appcast_blob="$(git hash-object -w "$folder/appcast.xml")" empty_blob="$(git hash-object -w /dev/null)"
        tree="$(printf '100644 blob %s\t.nojekyll\n100644 blob %s\tappcast.xml\n' "$empty_blob" "$appcast_blob" | git mktree)"
        if [ "$tree" != "$(git rev-parse "$parent^{tree}")" ]; then
            commit="$(git commit-tree "$tree" -p "$parent" -m "appcast $version")"
            git push origin "$commit:refs/heads/gh-pages"
        fi
    fi
    local deadline=$((SECONDS + 600))
    until curl -fsSL "$feed_url" 2>/dev/null | cmp -s - "$folder/appcast.xml"; do
        [ "$SECONDS" -lt "$deadline" ] || fail "10분 안에 $feed_url 이 바뀌지 않았습니다. Pages 상태를 본 뒤 같은 명령을 다시 실행하십시오."
        sleep 10
    done
}

publish_cask() {
    local version="$1" folder="$2" change=update
    [ -f "$TAP_DIR/Casks/nonstop.rb" ] || change=add
    cp "$folder/Casks/nonstop.rb" "$TAP_DIR/Casks/nonstop.rb"
    git -C "$TAP_DIR" add Casks/nonstop.rb
    git -C "$TAP_DIR" diff --cached --quiet || git -C "$TAP_DIR" commit -m "chore: $change nonstop $version"
    git -C "$TAP_DIR" push origin main
}

publish_release() {
    local version="$1" confirmed="$2" folder dmg problems
    folder=".work/release/$version" dmg=".work/release/$version/Nonstop-$version.dmg"
    [ -f "$folder/source-commit" ] || fail "$folder 에 끝까지 만든 배포본이 없습니다. 먼저 Scripts/release.sh build를 실행하십시오."
    load_release_names TAP_DIR
    github_token="$(gh auth token --user "$github_account")"

    step "게시할 내용"
    cat <<PLAN
1. 태그 v$version 을 origin에 올리고 $repository 에 릴리스를 만듦(Nonstop-$version.dmg, appcast.xml)
2. 릴리스의 DMG를 다시 받아 같은 파일인지 확인함
3. gh-pages 브랜치에 appcast.xml을 올림. 이때부터 설치된 앱에 업데이트가 보임($feed_url)
4. $TAP_DIR 에 Casks/nonstop.rb를 커밋하고 올림
이미 끝난 단계는 건너뜀
PLAN
    problems="$(print_publish_problems "$version" "$folder" "$dmg")"
    if [ -n "$problems" ]; then printf '\n게시를 막는 문제:\n%s\n' "$problems"; else printf '\n게시를 막는 문제 없음\n'; fi
    if [ "$confirmed" != yes ]; then printf '\n아무것도 게시하지 않았습니다. 게시하려면 --confirm을 붙이십시오.\n'; return; fi
    [ -z "$problems" ] || fail "문제를 해결한 뒤 다시 실행하십시오."

    step "GitHub 릴리스"; publish_github_release "$version" "$folder" "$dmg"
    step "appcast"; publish_appcast "$version" "$folder"
    step "Homebrew tap"; publish_cask "$version" "$folder"
    step "완료: Nonstop $version"
}

case "${1:-}:$#" in
    build:1) make_release yes ;;
    rehearse:1 | rehearse:2) make_release no "${2:-}" ;;
    publish:2) publish_release "$2" no ;;
    publish:3) [ "$3" = --confirm ] || { usage >&2; exit 64; }; publish_release "$2" yes ;;
    -h:1 | --help:1) usage ;;
    *) usage >&2; exit 64 ;;
esac
