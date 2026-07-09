#!/bin/zsh
set -euo pipefail

PLIST="$HOME/Library/LaunchAgents/io.github.danrom85.codex-rate-dock.plist"

launchctl unload "$PLIST" 2>/dev/null || true
rm -f "$PLIST"

echo "Removed login item: $PLIST"
