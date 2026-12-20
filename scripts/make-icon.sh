#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
swift scripts/make-icon.swift "$ICONSET_DIR"
mkdir -p Resources
iconutil -c icns "$ICONSET_DIR" -o Resources/AppIcon.icns
rm -rf "$(dirname "$ICONSET_DIR")"
echo "Wrote Resources/AppIcon.icns"
