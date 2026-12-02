#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
adb=$(command -v adb || true)
if [[ "$adb" != /* || ! -x "$adb" ]]; then
  echo "Install Android SDK Platform-Tools and put adb on PATH before running setup." >&2
  exit 1
fi
wireless=false
if [[ "${1:-}" == --wifi ]]; then
  shift
  wireless=true
  [[ "${1:-}" == adb-*._adb-tls-connect._tcp ]] || {
    echo "Pass the paired Wireless debugging service ID from adb devices -l." >&2; exit 1;
  }
fi
serial="${1:-}"
if [[ -z "$serial" ]]; then
  if ! serial=$("$adb" -d get-serialno) || [[ -z "$serial" || "$serial" == unknown ]]; then
    echo "Unlock and authorize one USB tablet, or pass its serial to scripts/install.sh." >&2
    "$adb" devices -l >&2
    exit 1
  fi
fi
if [[ "$wireless" == true ]]; then
  [[ "$("$adb" -s "$serial" get-state)" == device ]] || exit 1
else
  path=$("$adb" -s "$serial" get-devpath)
  if [[ -z "$path" || "$path" == unknown || ( "$path" == *:* && "$path" != usb:* ) ]]; then
    echo "The selected device must use a USB data cable." >&2
    exit 1
  fi
fi
api=$("$adb" -s "$serial" shell getprop ro.build.version.sdk | tr -d '\r')
[[ "$api" =~ ^[0-9]+$ && "$api" -ge 30 ]] || { echo "Android 11 or later is required." >&2; exit 1; }
"$adb" -s "$serial" install -r dist/Porta-Display.apk
dir="$HOME/Library/Application Support/Porta"
mkdir -p "$dir"
tmp=$(mktemp -d "$dir/.enroll.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
"$adb" -s "$serial" shell content query --uri content://com.keyreative.porta.display.enrollment/key |
    sed -n 's/^Row: 0 publicKey=//p' | tr -d '\r\n' > "$tmp/key.b64"
base64 -D -i "$tmp/key.b64" -o "$tmp/key.der"
openssl ec -pubin -inform DER -in "$tmp/key.der" -noout >/dev/null
plutil -create xml1 "$tmp/pairing.plist"
plutil -insert wireless -bool "$wireless" "$tmp/pairing.plist"
plutil -insert serial -string "$serial" "$tmp/pairing.plist"
plutil -insert adb -string "$adb" "$tmp/pairing.plist"
plutil -insert publicKey -string "$(cat "$tmp/key.b64")" "$tmp/pairing.plist"
mv "$tmp/pairing.plist" "$dir/pairing.plist"
"$adb" -s "$serial" shell am start -n com.keyreative.porta.display/.Receiver
