#!/bin/bash
# Draws AppIcon.icns and the page's icon from icon.svg. Needs rsvg-convert (brew install librsvg).
set -euo pipefail
cd "$(dirname "$0")"
set_dir=$(mktemp -d)/AppIcon.iconset
mkdir -p "$set_dir"
for size in 16 32 128 256 512; do
	rsvg-convert -w $size -h $size icon.svg -o "$set_dir/icon_${size}x${size}.png"
	rsvg-convert -w $((size * 2)) -h $((size * 2)) icon.svg -o "$set_dir/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$set_dir" -o AppIcon.icns
rm -rf "$(dirname "$set_dir")"
mkdir -p ../docs
cp icon.svg ../docs/icon.svg
rsvg-convert -w 360 icon.svg -o ../docs/icon.png
