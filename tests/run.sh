#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun swiftc -swift-version 5 -module-cache-path "$work/cache" \
  host/TabletMode.swift host/DesktopAccess.swift tests/DeskAndLock.swift -o "$work/desk-and-lock"
"$work/desk-and-lock" "$work/headers.bin"
sdk="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
compiler="${KOTLIN_HOME:?Set KOTLIN_HOME as described in docs/BUILD.md}/bin/kotlinc"
"$compiler" android/src/{Media,SessionHeader}.kt tests/SessionHeaderTest.kt \
  -classpath "$sdk/platforms/android-35/android.jar" -include-runtime -d "$work/test.jar"
"${JAVA_HOME:?Set JAVA_HOME to a JDK 17 installation}/bin/java" -jar "$work/test.jar" "$work/headers.bin"
