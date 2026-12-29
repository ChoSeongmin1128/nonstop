#!/bin/bash
# docs/images/banner.html과 panel-light.png, panel-dark.png로 README 배너를 다시 만듦
set -euo pipefail
cd "$(dirname "$0")/../docs/images"

chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
profile="$(mktemp -d /tmp/nonstop-banner.XXXXXX)"
trap '/usr/bin/trash "$profile"' EXIT
for theme in light dark; do
    "$chrome" --headless=new --user-data-dir="$profile" --no-first-run --allow-file-access-from-files --hide-scrollbars \
        --default-background-color=00000000 --force-device-scale-factor=2 --window-size=1280,520 \
        --screenshot="$PWD/banner-$theme.png" "file://$PWD/banner.html?theme=$theme" 2>/dev/null
done
