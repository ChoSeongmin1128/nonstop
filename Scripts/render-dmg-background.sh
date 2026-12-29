#!/bin/bash
# Resources/DiskImage/background.svg로 DMG 배경 그림을 다시 만듦. dmgbuild가 background@2x.png를 함께 넣음
set -euo pipefail
cd "$(dirname "$0")/../Resources/DiskImage"

chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
profile="$(mktemp -d /tmp/nonstop-dmg-background.XXXXXX)"
trap '/usr/bin/trash "$profile"' EXIT
render() { "$chrome" --headless=new --user-data-dir="$profile" --no-first-run --hide-scrollbars --force-device-scale-factor="$1" --window-size=640,400 --screenshot="$PWD/$2" "file://$PWD/background.svg" 2>/dev/null; }
render 1 background.png
render 2 background@2x.png
