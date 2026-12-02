#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
bundle="$build/Porta Host.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" dist
cp artwork/Porta.icns LICENSE "$bundle/Contents/Resources/"
cp host/Info.plist "$bundle/Contents/"
cp licenses/UseThatScreen-MIT.txt "$bundle/Contents/Resources/"
xcrun swiftc -O -swift-version 5 -target arm64-apple-macos14.0 -module-cache-path "$build/cache" \
  -import-objc-header host/upstream/CVirtualDisplay.h host/upstream/*.swift host/*.swift \
  -o "$bundle/Contents/MacOS/PortaHost"
codesign --force --sign "${PORTA_SIGN_IDENTITY:--}" --identifier com.keyreative.porta.host "$bundle"
codesign --verify --strict "$bundle"
# Zip on APFS. Transporting .app directly on exFAT can add AppleDouble signature debris.
ditto -c -k --norsrc --keepParent "$bundle" "$build/Porta-Host-macOS.zip"
cp "$build/Porta-Host-macOS.zip" dist/
