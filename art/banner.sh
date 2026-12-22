#!/bin/bash
# Draws docs/banner.png (Arabic) and docs/en/banner.png (English) from banner.html. Needs Chrome.
set -euo pipefail
cd "$(dirname "$0")"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
draw() {
	"$chrome" --headless=new --user-data-dir="$profile/$3" --hide-scrollbars --window-size=1600,900 \
		--virtual-time-budget=3000 --screenshot="$2" "file://$PWD/banner.html$1" 2>/dev/null
}
draw "" "$PWD/../docs/banner.png" ar &
draw "#en" "$PWD/../docs/en/banner.png" en &
wait
