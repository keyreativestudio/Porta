#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
setup="$work/Porta-Setup"
mkdir -p "$setup"/{dist,scripts,host,docs,artwork,licenses}
install -m 755 Install.command Uninstall.command "$setup/"
install -m 755 scripts/{install,install-host,install-receiver,uninstall}.sh "$setup/scripts/"
install -m 644 host/agent.plist "$setup/host/"
install -m 644 dist/{Porta-Host-macOS.zip,Porta-Display.apk} "$setup/dist/"
install -m 644 README.md CHANGELOG.md LICENSE "$setup/"
install -m 644 docs/{BUILD,RECOVERY,SOURCE-REVIEW,TESTING}.md "$setup/docs/"
install -m 644 artwork/mac-app-icon.png "$setup/artwork/"
install -m 644 licenses/UseThatScreen-MIT.txt "$setup/licenses/"
(cd "$work" && zip -q -X -r Porta-Setup.zip Porta-Setup)
cp "$work/Porta-Setup.zip" dist/
(cd dist && shasum -a 256 Porta-Setup.zip Porta-Host-macOS.zip Porta-Display.apk) > "$work/SHA256SUMS"
cp "$work/SHA256SUMS" dist/
