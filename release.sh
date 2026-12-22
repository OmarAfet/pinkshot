#!/bin/bash
# ./release.sh image   make build/Pinkshot.dmg only
# ./release.sh         make it, have Apple notarize it, and publish it as a GitHub release
#
# Publishing needs, once:
#   - a "Developer ID Application" certificate (Xcode > Settings > Accounts > Manage Certificates)
#   - xcrun notarytool store-credentials pinkshot
set -euo pipefail
cd "$(dirname "$0")"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
image=build/Pinkshot.dmg

if [[ "${1:-}" != image ]]; then
	security find-identity -v -p codesigning | grep -q "Developer ID Application" ||
		{ echo "No Developer ID Application certificate in the keychain." >&2; exit 1; }
	[[ -z "$(git status --porcelain)" ]] || { echo "Commit your changes first." >&2; exit 1; }
fi

./build.sh bundle
folder=$(mktemp -d)
ditto build/Pinkshot.app "$folder/Pinkshot.app"
rm -rf build/Pinkshot.app "$image"
hdiutil create -quiet -volname Pinkshot -srcfolder "$folder" -format UDZO "$image"
rm -rf "$folder"
echo "Made $image"
[[ "${1:-}" == image ]] && exit 0

codesign --sign "Developer ID Application" --timestamp "$image"
xcrun notarytool submit "$image" --keychain-profile pinkshot --wait
xcrun stapler staple "$image"
spctl --assess --type open --context context:primary-signature --verbose "$image"
git push
gh release create "v$version" "$image" --title "Pinkshot $version" --generate-notes
