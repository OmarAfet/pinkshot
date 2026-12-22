#!/bin/bash
# Installs Pinkshot, or updates it, and opens it. No sudo.
#   curl -fsSL https://omarafet.github.io/pinkshot/install.sh | bash
# Source: https://github.com/OmarAfet/pinkshot
set -euo pipefail

id=io.github.omarafet.pinkshot
archive=https://github.com/OmarAfet/pinkshot/releases/latest/download/Pinkshot.zip

stop() { echo "Pinkshot: $1" >&2; exit 1; }

# In a function, so that a download that stops halfway runs nothing.
main() {
	[[ "$(uname -s)" == Darwin ]] || stop "this app is for macOS only."
	local major; major=$(sw_vers -productVersion | cut -d. -f1)
	((major >= 14)) || stop "macOS 14 or later is needed."

	local folder=/Applications
	[[ -w "$folder" ]] || folder="$HOME/Applications"
	local app="$folder/Pinkshot.app"
	work=$(mktemp -d)
	trap 'rm -rf "$work"' EXIT

	echo "Downloading Pinkshot..."
	curl -fsSL "$archive" -o "$work/Pinkshot.zip" || stop "the download failed."
	ditto -x -k "$work/Pinkshot.zip" "$work"
	codesign --verify --strict "$work/Pinkshot.app" || stop "the download is damaged."

	if [[ -e "$app" ]]; then
		[[ "$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null)" == "$id" ]] ||
			stop "another app is at $app. Nothing was changed."
		pkill -x Pinkshot || true
		rm -rf "$app"
		# macOS ties the permission to the exact build. Without a reset, the switch in System
		# Settings looks on for the new build and does nothing.
		tccutil reset ScreenCapture "$id" >/dev/null 2>&1 || true
		defaults delete "$id" wasAsked >/dev/null 2>&1 || true
	fi
	mkdir -p "$folder"
	ditto "$work/Pinkshot.app" "$app"
	open "$app"

	echo "Installed: $app"
	echo "One step is left, and only you can do it: in the Pinkshot window, choose Open Settings,"
	echo "turn on Pinkshot, then choose Quit & Reopen. After that, press Shift-Command-2."
}

main
