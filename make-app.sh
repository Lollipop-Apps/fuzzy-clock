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
BUNDLE_ID="dev.360performance.fuzzyclock"   # stabil halten: SMAppService keyt den Autostart darauf
OUT="dist/${APP}.app"
RES_BUNDLE="${APP}_${APP}.bundle"           # SwiftPM-Namen für .copy("Resources") nicht ändern
SHORT_VERSION="0.1.0"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || date +%Y%m%d%H%M)"

echo "==> swift build -c release"
xcrun swift build -c release

echo "==> Bundle bauen: $OUT"
rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp ".build/release/${APP}" "$OUT/Contents/MacOS/${APP}"
cp -R ".build/release/${RES_BUNDLE}" "$OUT/Contents/Resources/"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>de</string>
    <key>CFBundleExecutable</key><string>${APP}</string>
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
