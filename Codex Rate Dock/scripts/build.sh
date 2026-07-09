#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Codex Rate Dock"
APP_DIR="$ROOT/build/$APP_NAME.app"
INSTALL_DIR="$HOME/Applications/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
INSTALL=0

usage() {
  cat <<EOF
Usage: $0 [--install]

Builds $APP_NAME into build/$APP_NAME.app.

Options:
  --install   Also copy the built app to ~/Applications/$APP_NAME.app
EOF
}

for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown argument: $arg" >&2; usage >&2; exit 2 ;;
  esac
done

rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"
mkdir -p "$ROOT/build/tools"

clang \
  -fobjc-arc \
  "$ROOT/Sources/CodexRateDock/RateLimitParser.m" \
  "$ROOT/Sources/CodexRateDock/AccessibilityReader.m" \
  "$ROOT/Sources/CodexRateDock/AppDelegate.m" \
  "$ROOT/Sources/CodexRateDock/main.m" \
  -o "$MACOS/CodexRateDock" \
  -framework AppKit

cp "$ROOT/Info.plist" "$CONTENTS/Info.plist"
# Leave this local helper unsigned; it does not need Accessibility approval.

clang \
  -fobjc-arc \
  "$ROOT/Sources/CodexRateDock/RateLimitParser.m" \
  "$ROOT/Tools/DumpCodexAX.m" \
  -o "$ROOT/build/tools/dump-codex-ax" \
  -framework AppKit \
  -framework ApplicationServices

if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - "$APP_DIR" >/dev/null
fi

echo "Built $APP_DIR"

if [[ "$INSTALL" -eq 1 ]]; then
  mkdir -p "$(dirname "$INSTALL_DIR")"
  rm -rf "$INSTALL_DIR"
  ditto "$APP_DIR" "$INSTALL_DIR"
  echo "Installed $INSTALL_DIR"
fi
