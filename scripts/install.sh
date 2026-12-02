#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(uname -m) != arm64 || $(sw_vers -productVersion | cut -d. -f1) -lt 14 ]]; then
  echo "This host build requires an Apple silicon Mac with macOS 14 or later." >&2; exit 1
fi
[[ -r ../dist/Porta-Display.apk && -r ../dist/Porta-Host-macOS.zip ]] || { echo "Use the setup ZIP or build both apps into dist first." >&2; exit 1; }
bash install-receiver.sh "$@"
bash install-host.sh
open -n "$HOME/Applications/Porta Host.app" --args --authorize
