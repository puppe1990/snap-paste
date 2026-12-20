#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

scripts/build-app.sh "${1:-release}"

DEST_DIR="/Applications"
if [[ ! -w "$DEST_DIR" ]]; then
  DEST_DIR="$HOME/Applications"
  mkdir -p "$DEST_DIR"
fi

DEST_APP="$DEST_DIR/SnapPaste.app"
rm -rf "$DEST_APP"
/usr/bin/ditto ".dist/SnapPaste.app" "$DEST_APP"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -f "$DEST_APP"
/usr/bin/mdimport "$DEST_APP" >/dev/null 2>&1 || true

echo "Installed $DEST_APP"
