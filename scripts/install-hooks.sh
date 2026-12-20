#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit scripts/*.sh
echo "Hooks installed (core.hooksPath=.githooks)."
