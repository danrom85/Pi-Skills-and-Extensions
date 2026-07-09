#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Codex Rate Dock"
APP_DIR="$ROOT/build/$APP_NAME.app"
ZIP_PATH="$ROOT/build/$APP_NAME.zip"

if [[ ! -d "$APP_DIR" ]]; then
  "$ROOT/scripts/build.sh"
fi

rm -f "$ZIP_PATH"
(cd "$ROOT/build" && ditto -c -k --keepParent "$APP_NAME.app" "$ZIP_PATH")

echo "Packaged $ZIP_PATH"
