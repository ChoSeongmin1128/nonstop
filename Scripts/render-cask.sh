#!/bin/bash
# Homebrew cask를 표준 출력으로 냄
set -euo pipefail
version="${1:?사용법: Scripts/render-cask.sh <버전> <DMG의 SHA-256>}"
sha256="${2:?사용법: Scripts/render-cask.sh <버전> <DMG의 SHA-256>}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$sha256" =~ ^[0-9a-f]{64}$ ]] || { echo "버전이나 SHA-256의 형식이 다릅니다." >&2; exit 64; }

# uninstall은 업그레이드 때도 실행됨. 여기서 도우미를 launchctl로 지우면 새 앱이 도우미에 연결하지 못하므로 zap에만 둠
cat <<CASK
cask "nonstop" do
  version "$version"
  sha256 "$sha256"

  url "https://github.com/ChoSeongmin1128/nonstop/releases/download/v#{version}/Nonstop-#{version}.dmg"
  name "Nonstop"
  desc "Menu bar app that keeps the system awake, even with the lid closed"
  homepage "https://github.com/ChoSeongmin1128/nonstop"

  livecheck do
    url "https://choseongmin1128.github.io/nonstop/appcast.xml"
    strategy :sparkle, &:short_version
  end

  auto_updates true
  depends_on macos: :tahoe

  app "Nonstop.app"
  binary "#{appdir}/Nonstop.app/Contents/MacOS/nonstopctl"

  uninstall quit: "com.seongmin.Nonstop"

  zap launchctl: "com.seongmin.Nonstop.Helper",
      delete:    "/Library/Application Support/Nonstop",
      trash:     [
        "~/Library/Application Support/Nonstop",
        "~/Library/Caches/com.seongmin.Nonstop",
        "~/Library/HTTPStorages/com.seongmin.Nonstop",
        "~/Library/Preferences/com.seongmin.Nonstop.plist",
      ]
end
CASK
