#!/usr/bin/env bash
# Baut aus dem SwiftPM-Package ein echtes, signiertes FuzzyClock.app
# (LSUIElement-Menüleiste, SMAppService-Autostart-fähig).
#
# Usage:  ./make-app.sh [--run]
#
# Signier-Identität wird automatisch gewählt: Developer ID Application
# (Distribution, hardened runtime + timestamp) > Apple Development > ad-hoc.
# Ohne Developer-Zertifikat im Keychain hilft:
#   Xcode → Settings → Accounts → Apple ID → Manage Certificates → "+"
set -euo pipefail

# CLI-Default zeigt auf die CommandLineTools (ohne SwiftUIMacros-Plugins).
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

cd "$(dirname "$0")"
APP="FuzzyClock"
BUNDLE_ID="de.lollipop-apps.fuzzyclock"   # Domain lollipop-apps.de am 30.11. bei INWX registriert; stabil halten: SMAppService keyt den Autostart darauf
OUT="dist/${APP}.app"
RES_BUNDLE="${APP}_${APP}.bundle"           # SwiftPM-Namen für .copy("Resources") nicht ändern
SHORT_VERSION="0.4.3"   # Release-Historie: 0.2.0 war ein manuelles Vorab-Release (28.11.); 0.3.2 = Ost als Standard, West-Slot-10-Fix; 0.4.0 = Settings-Sidebar-Redesign + Popup-Sofortzeit (PR #22); 0.4.1 = Support-Fuss aus dem Kalender-Popup entfernt (PR #30); 0.4.2 = adaptive Kontrast-Pille mit Wallpaper-Erkennung (PR #32); 0.4.3 = Toggle 'Automatische Anpassung an Hintergrundfarbe' (PR #33) + ConfigStore-Haertung NSLog bei Decode-Fehler (PR #34/#35)
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || date +%Y%m%d%H%M)"

echo "==> swift build -c release"
xcrun swift build -c release

echo "==> Bundle bauen: $OUT"
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp ".build/release/${APP}" "$OUT/Contents/MacOS/${APP}"
cp -R ".build/release/${RES_BUNDLE}" "$OUT/Contents/Resources/"

# ---- Icon: AppIcon.icon (Icon-Composer-Doku, hell+dark) + .icns-Fallback ----
# macOS 26+ waehlt die Appearance-Variante aus Assets.car; aeeltere Systeme
# nutzen das klassische Squircle-.icns. Quellen: Icon/ (Layer-Generator:
# Icon/make_icon_layers.swift, Face-PNGs + icon.json: Icon/AppIcon.icon).
# actool loest relative Pfade gegen ein altes Arbeitsverzeichnis — alles absolut.
echo "==> Icon: actool AppIcon.icon -> Assets.car"
PARTIAL_PLIST="$(mktemp)"
xcrun actool "$PWD/Icon/AppIcon.icon" \
    --compile "$PWD/$OUT/Contents/Resources" \
    --platform macosx --minimum-deployment-target 26.0 \
    --app-icon AppIcon \
    --output-format human-readable-text \
    --output-partial-info-plist "$PARTIAL_PLIST" >/dev/null
rm -f "$PARTIAL_PLIST"
# Belegpflicht: die Dark-Variante muss wirklich im car stecken.
# Erst puffern, dann matchen — grep -q + pipefail = SIGPIPE-Falle.
ICON_INFO="$(xcrun assetutil --info "$PWD/$OUT/Contents/Resources/Assets.car")"
case "$ICON_INFO" in
    *[Dd]ark*) ;;
    *) echo "!! Assets.car enthaelt keine Dark-Rendition" >&2; exit 1 ;;
esac
echo "==> Icon: iconutil -> AppIcon.icns (Fallback fuer Systeme < 26)"
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
A="$PWD/Icon/icns"
cp "$A/icon_16x16.png"       "$ICONSET/icon_16x16.png"
cp "$A/icon_32x32.png"       "$ICONSET/icon_16x16@2x.png"
cp "$A/icon_32x32.png"       "$ICONSET/icon_32x32.png"
cp "$A/icon_32x32@2x.png"    "$ICONSET/icon_32x32@2x.png"
cp "$A/icon_128x128.png"     "$ICONSET/icon_128x128.png"
cp "$A/icon_256x256.png"     "$ICONSET/icon_128x128@2x.png"
cp "$A/icon_256x256.png"     "$ICONSET/icon_256x256.png"
cp "$A/icon_512x512.png"     "$ICONSET/icon_256x256@2x.png"
cp "$A/icon_512x512.png"     "$ICONSET/icon_512x512.png"
cp "$A/icon_512x512@2x.png"  "$ICONSET/icon_512x512@2x.png"
xcrun iconutil -c icns "$ICONSET" -o "$PWD/$OUT/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>de</string>
    <key>CFBundleExecutable</key><string>${APP}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIconName</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>${APP}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${SHORT_VERSION}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHumanReadableCopyright</key><string>MIT-Lizenz — siehe LICENSE</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

# ---- Signier-Identität wählen -------------------------------------------
find_id() { security find-identity -v -p codesigning | awk -F'"' -v pat="$1" '$0 ~ pat {print $2; exit}'; }
IDENTITY="$(find_id 'Developer ID Application')"
SIGN_FLAGS=()
if [ -n "$IDENTITY" ]; then
    SIGN_FLAGS=(--options runtime --timestamp)   # Distribution-Pfad: notarization-ready
else
    IDENTITY="$(find_id 'Apple Development')"
fi
if [ -n "$IDENTITY" ]; then
    echo "==> Signiere mit: $IDENTITY"
else
    echo "!! Keine Developer-Identität im Keychain — ad-hoc signiert (-)." >&2
    echo "!! Autostart funktioniert lokal; für Distribution/Notarization erst" >&2
    echo "!! Zertifikat in Xcode anlegen (siehe Kommentar oben)." >&2
    IDENTITY="-"
fi

# inside-out: erst den Ressourcen-Bundle, dann die App selbst
# bash 3.2 (macOS) behandelt leere Arrays unter set -u als unbound — daher guarded.
codesign --force ${SIGN_FLAGS[@]+"${SIGN_FLAGS[@]}"} --sign "$IDENTITY" "$OUT/Contents/Resources/${RES_BUNDLE}"
codesign --force ${SIGN_FLAGS[@]+"${SIGN_FLAGS[@]}"} --sign "$IDENTITY" "$OUT"
codesign --verify --strict --verbose=2 "$OUT"

echo "==> selftest aus dem Bundle"
"$OUT/Contents/MacOS/${APP}" --selftest

echo "==> Fertig: $(pwd)/$OUT"
if [ "${1:-}" = "--run" ]; then open "$OUT"; fi
