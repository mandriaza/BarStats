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
    -framework CoreLocation -framework CoreWLAN -framework SystemConfiguration -framework SwiftUI -framework Charts \
    Sources/*.swift \
    -o "$BIN"

cp Resources/Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Ícone em camadas (macOS 26: claro, escuro e tingido) -> Assets.car; o .icns acima serve ao macOS antigo.
ICTMP="$(mktemp -d)"
xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$ICTMP" --output-format human-readable-text \
  --output-partial-info-plist "$ICTMP/p.plist" --app-icon AppIcon --include-all-app-icons \
  --development-region en --target-device mac --minimum-deployment-target 14.0 --platform macosx >/dev/null
cp "$ICTMP/Assets.car" "$APP/Contents/Resources/Assets.car"
rm -rf "$ICTMP"
for lproj in Resources/*.lproj; do cp -R "$lproj" "$APP/Contents/Resources/"; done

codesign --force -s - "$APP"

# A cópia em build/ não deve aparecer no Launchpad ao lado da instalada.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" >/dev/null 2>&1 || true

echo "OK: $APP"
