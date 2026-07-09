#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TEST_BIN="$ROOT/build/parser-tests"
mkdir -p "$ROOT/build"

clang \
  -fobjc-arc \
  "$ROOT/Sources/CodexRateDock/RateLimitParser.m" \
  "$ROOT/Tests/ParserTests.m" \
  -o "$TEST_BIN"

"$TEST_BIN"
