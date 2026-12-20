#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

echo "==> Format check"
swift format lint --strict --recursive Sources Tests scripts/make-icon.swift Package.swift

echo "==> Tests"
swift test

echo "==> Build app bundle"
scripts/build-app.sh release

echo "Verify passed."
