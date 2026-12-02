#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
iconset="$work/Porta.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
  sips -s format png -z "$size" "$size" artwork/mac-app-icon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -s format png -z "$double" "$double" artwork/mac-app-icon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$work/Porta.icns"
cp "$work/Porta.icns" artwork/Porta.icns
for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  density=${pair%:*}
  size=${pair#*:}
  mkdir -p "android/res/mipmap-$density"
  sips -s format png -z "$size" "$size" artwork/android-apk-icon.png --out "android/res/mipmap-$density/porta.png" >/dev/null
done
