#!/bin/bash
# ./release.sh zip   make build/Pinkshot.zip only
# ./release.sh       make it and publish it as the GitHub release of the version in Info.plist
set -euo pipefail
cd "$(dirname "$0")"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
if [[ "${1:-}" != zip && -n "$(git status --porcelain)" ]]; then
	echo "Commit your changes first." >&2
	exit 1
fi

# "-" signs without a certificate, so no person's name is in the public app.
PINKSHOT_SIGN=- ./build.sh bundle
rm -f build/Pinkshot.zip
ditto -c -k --keepParent build/Pinkshot.app build/Pinkshot.zip
rm -rf build/Pinkshot.app
echo "Made build/Pinkshot.zip"
[[ "${1:-}" == zip ]] && exit 0

git push
gh release create "v$version" build/Pinkshot.zip --title "Pinkshot $version" --notes \
	"Install or update: \`curl -fsSL https://omarafet.github.io/pinkshot/install.sh | bash\`"
