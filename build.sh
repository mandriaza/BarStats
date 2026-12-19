#!/usr/bin/env bash
# Compila o BarStats e monta build/app.noindex/BarStats.app (assinado ad-hoc).
set -euo pipefail

cd "$(dirname "$0")"

APP="build/app.noindex/BarStats.app"
BIN="$APP/Contents/MacOS/BarStats"

Tools/check-strings.py >/dev/null || { Tools/check-strings.py; exit 1; } # toda tradução presente
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

swiftc -O -parse-as-library -swift-version 6 \
    -target "$(uname -m)-apple-macosx14.0" \
    -framework AppKit -framework IOKit -framework ServiceManagement -framework UserNotifications \
    -framework SystemConfiguration -framework SwiftUI -framework Charts \
    Sources/*.swift \
    -o "$BIN"

cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
for lproj in Resources/*.lproj; do cp -R "$lproj" "$APP/Contents/Resources/"; done

codesign --force -s - "$APP"

# A cópia em build/ não deve aparecer no Launchpad ao lado da instalada.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" >/dev/null 2>&1 || true

echo "OK: $APP"
