#!/usr/bin/env bash
set -euo pipefail

TASK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TASK_APP="$TASK_ROOT/dist/Native IME Indicator.app"
TASK_BINARY="$TASK_APP/Contents/MacOS/NativeIMEIndicator"

if [[ "$(lipo -archs "$TASK_BINARY")" != arm64 ]]; then
  echo 'Release must be an arm64 build.' >&2
  exit 1
fi

codesign --verify --deep --strict "$TASK_APP"
cd "$TASK_ROOT/dist"
ditto -c -k --sequesterRsrc --keepParent \
  'Native IME Indicator.app' NativeIMEIndicator-arm64.zip
shasum -a 256 NativeIMEIndicator-arm64.zip > SHA256SUMS.txt
unzip -tq NativeIMEIndicator-arm64.zip
cat SHA256SUMS.txt
