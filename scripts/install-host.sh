#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
app="$HOME/Applications/Porta Host.app"
label=com.keyreative.porta.host
plist="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
logdir="$HOME/Library/Logs/Porta"
[[ -f "$HOME/Library/Application Support/Porta/pairing.plist" ]] || { echo "Run scripts/install.sh to pair a tablet first." >&2; exit 1; }
mkdir -p "$HOME/Applications" "$(dirname "$plist")" "$logdir"
stage=$(mktemp -d "$HOME/Applications/.porta.XXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto -x -k dist/Porta-Host-macOS.zip "$stage"
codesign --verify --strict "$stage/Porta Host.app"
if [[ -e "$app" && "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" != "$label" ]]; then
  echo "Another application occupies $app" >&2; exit 1
fi
cp host/agent.plist "$stage/agent.plist"
plutil -replace ProgramArguments.0 -string "$app/Contents/MacOS/PortaHost" "$stage/agent.plist"
plutil -replace StandardErrorPath -string "$logdir/host.log" "$stage/agent.plist"
if [[ -f "$plist" ]]; then cp "$plist" "$stage/previous.plist"; fi
if launchctl print "$domain/$label" >/dev/null 2>&1; then launchctl bootout "$domain/$label"; fi
[[ ! -e "$app" ]] || mv "$app" "$stage/previous.app"
mv "$stage/Porta Host.app" "$app"
install -m 600 "$stage/agent.plist" "$plist"
launchctl enable "$domain/$label"
if ! launchctl bootstrap "$domain" "$plist"; then
  mv "$app" "$stage/failed.app"
  [[ ! -d "$stage/previous.app" ]] || mv "$stage/previous.app" "$app"
  if [[ -f "$stage/previous.plist" ]]; then
    install -m 600 "$stage/previous.plist" "$plist"
    launchctl bootstrap "$domain" "$plist" || true
  else
    rm -f "$plist"
  fi
  echo "Could not register the login agent. See System Settings > General > Login Items." >&2
  exit 1
fi
echo "Installed $app and registered its Aqua login agent."
