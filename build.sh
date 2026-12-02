#!/usr/bin/env bash
# Compila o BarStats e monta build/BarStats.app (assinado ad-hoc).
set -euo pipefail

cd "$(dirname "$0")"

APP="build/BarStats.app"
BIN="$APP/Contents/MacOS/BarStats"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -parse-as-library -swift-version 6 \
    -target "$(uname -m)-apple-macosx14.0" \
    -framework AppKit -framework IOKit -framework ServiceManagement -framework UserNotifications \
    Sources/*.swift \
    -o "$BIN"

cp Resources/Info.plist "$APP/Contents/Info.plist"

codesign --force -s - "$APP"

echo "OK: $APP"
