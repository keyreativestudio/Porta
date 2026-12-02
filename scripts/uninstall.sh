#!/bin/bash
set -euo pipefail
label=com.keyreative.porta.host
domain="gui/$(id -u)"
config="$HOME/Library/Application Support/Porta/pairing.plist"
if launchctl print "$domain/$label" >/dev/null 2>&1; then launchctl bootout "$domain/$label"; fi
if defaults read "$label" tabletMode >/dev/null 2>&1; then defaults delete "$label" tabletMode; fi
rm -f "$HOME/Library/LaunchAgents/$label.plist"
app="$HOME/Applications/Porta Host.app"
if [[ -d "$app" && "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" == "$label" ]]; then rm -rf "$app"; fi
if [[ -f "$config" ]]; then
  serial=$(plutil -extract serial raw "$config")
  adb=$(plutil -extract adb raw "$config")
  if [[ -x "$adb" && "$("$adb" -s "$serial" get-state 2>/dev/null)" == device ]]; then
    if "$adb" -s "$serial" reverse --list | awk '$2=="tcp:43872" && $3=="tcp:43872"{found=1} END {exit !found}'; then
      "$adb" -s "$serial" reverse --remove tcp:43872
    fi
    if "$adb" -s "$serial" shell pm path com.keyreative.porta.display | grep -q '^package:'; then
      "$adb" -s "$serial" uninstall com.keyreative.porta.display
    fi
    rm -f "$config"
  else
    echo "Mac host removed. Reconnect the paired tablet and rerun this script for Android cleanup."
    exit 0
  fi
fi
echo "Porta removed. Diagnostic logs are in ~/Library/Logs/Porta."
