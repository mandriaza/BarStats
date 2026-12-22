#!/usr/bin/env bash
# Compila o BarStats e monta build/app.noindex/BarStats.app (assinado ad-hoc).
set -euo pipefail

cd "$(dirname "$0")"

APP="build/app.noindex/BarStats.app"
BIN="$APP/Contents/MacOS/BarStats"

Tools/check-strings.py >/dev/null || { Tools/check-strings.py; exit 1; } # toda tradução presente
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

# Atalhos (App Intents): o compilador também gera os valores constantes que o processador de metadados lê.
INTENTS="$(mktemp -d)"
echo '["AppIntent","AppShortcutsProvider","AppShortcutProviding","EntityQuery","AppEntity","AppEnum","AppIntentsPackage"]' > "$INTENTS/protocols.json"

swiftc -O -num-threads "$(sysctl -n hw.ncpu)" -parse-as-library -swift-version 6 -wmo \
    -target "$(uname -m)-apple-macosx14.0" \
    -Xfrontend -const-gather-protocols-file -Xfrontend "$INTENTS/protocols.json" \
    -module-name BarStats -emit-const-values \
    -framework AppIntents -framework AppKit -framework IOKit -framework ServiceManagement -framework UserNotifications \
    -framework CoreLocation -framework CoreWLAN -framework SystemConfiguration -framework SwiftUI -framework Charts \
    Sources/*.swift \
    -o "$BIN"

mv "$BIN.swiftconstvalues" "$INTENTS/BarStats.swiftconstvalues"
ls Sources/*.swift > "$INTENTS/sources.txt"
echo "$INTENTS/BarStats.swiftconstvalues" > "$INTENTS/constvalues.txt"
: > "$INTENTS/metadata.txt"
APP_INTENTS_OUT="$INTENTS/Metadata.appintents"
xcrun appintentsmetadataprocessor --output "$INTENTS" --toolchain-dir "$(dirname "$(dirname "$(dirname "$(xcrun --find swiftc)")")")" \
    --module-name BarStats --sdk-root "$(xcrun --show-sdk-path)" --xcode-version "$(xcodebuild -version | tail -1 | awk '{print $3}')" \
    --platform-family macOS --deployment-target 14.0 --target-triple "$(uname -m)-apple-macosx14.0" \
    --source-file-list "$INTENTS/sources.txt" --swift-const-vals-list "$INTENTS/constvalues.txt" \
    --metadata-file-list "$INTENTS/metadata.txt" --quiet-warnings >/dev/null 2>"$INTENTS/err.txt" || { cat "$INTENTS/err.txt"; exit 1; }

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
cp -R "$INTENTS/Metadata.appintents" "$APP/Contents/Resources/Metadata.appintents"
rm -rf "$INTENTS"
for lproj in Resources/*.lproj; do cp -R "$lproj" "$APP/Contents/Resources/"; done

codesign --force -s - "$APP"

# A cópia em build/ não deve aparecer no Launchpad ao lado da instalada.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -u "$APP" >/dev/null 2>&1 || true

echo "OK: $APP"
