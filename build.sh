#!/bin/bash
# ./build.sh          build, install in /Applications and start
# ./build.sh test     run the tests (a window shows for a moment)
# ./build.sh bundle   build and sign build/Pinkshot.app only
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
flags=(-O -swift-version 6 -warnings-as-errors)

if [[ "${1:-}" == test ]]; then
	swiftc "${flags[@]}" src/{Look,Shortcut,Editor}.swift test/main.swift -o build/test
	exec build/test
fi

app=build/Pinkshot.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp art/AppIcon.icns "$app/Contents/Resources/"
jobs=()
for arch in arm64 x86_64; do
	swiftc "${flags[@]}" -target "$arch-apple-macos14.0" src/*.swift -o "build/Pinkshot-$arch" &
	jobs+=($!)
done
for job in "${jobs[@]}"; do wait "$job"; done
lipo -create build/Pinkshot-arm64 build/Pinkshot-x86_64 -output "$app/Contents/MacOS/Pinkshot"
rm build/Pinkshot-arm64 build/Pinkshot-x86_64

# macOS ties the Screen Recording permission to the signature. With a certificate the permission
# stays after a rebuild. With "-" (no certificate) you allow the app again after each rebuild.
identities=$(security find-identity -v -p codesigning)
if [[ "$identities" == *"Developer ID Application"* ]]; then
	sign=("Developer ID Application" --timestamp)
elif [[ "$identities" == *"Apple Development"* ]]; then
	sign=("Apple Development")
else
	sign=(-)
fi
codesign --force --options runtime --sign "${sign[@]}" "$app"
echo "Built $app, signed with: ${sign[0]}"
[[ "${1:-}" == bundle ]] && exit 0

pkill -x Pinkshot || true
rm -rf /Applications/Pinkshot.app
ditto "$app" /Applications/Pinkshot.app
rm -rf "$app"
open /Applications/Pinkshot.app
echo "Installed and started: /Applications/Pinkshot.app"
