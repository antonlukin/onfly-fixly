#!/usr/bin/env bash
# Builds onfly-fixly and assembles a runnable .app bundle (Developer ID / local).
# Usage: scripts/build_app.sh [debug|release]   (default: release)
set -euo pipefail

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="onfly-fixly"
APP="$ROOT/dist/$APP_NAME.app"

# Map lowercase config to xcodebuild's capitalized names.
case "$CONFIG" in
    release|Release) XC_CONFIG="Release" ;;
    debug|Debug)     XC_CONFIG="Debug" ;;
    *) echo "Unknown config '$CONFIG' (use debug|release)"; exit 1 ;;
esac
DERIVED="$ROOT/.xcbuild"
PRODUCTS="$DERIVED/Build/Products/$XC_CONFIG"

cd "$ROOT"

# IMPORTANT: build with xcodebuild, NOT `swift build`. The two toolchains emit
# different SwiftPM resource-bundle accessors. `swift build` hard-codes an
# absolute .build path + the .app root (neither portable nor sign-safe), which
# makes KeyboardShortcuts crash on other machines when it loads `Bundle.module`.
# xcodebuild's accessor checks `Bundle.main.resourceURL` (Contents/Resources),
# which is exactly where we place the bundle below.
echo "==> xcodebuild ($XC_CONFIG)"
xcodebuild -scheme "$APP_NAME" -configuration "$XC_CONFIG" \
    -derivedDataPath "$DERIVED" -destination 'platform=macOS' \
    build >/dev/null

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$PRODUCTS/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# App icon (referenced by CFBundleIconFile in Info.plist).
[ -f "$ROOT/Resources/AppIcon.icns" ] && cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# Bundle the KeyboardShortcuts resource bundle (found via Bundle.main.resourceURL).
for b in "$PRODUCTS"/*.bundle; do
    [ -e "$b" ] && cp -R "$b" "$APP/Contents/Resources/"
done

# Signing strategy:
#  - If SIGN_IDENTITY is set (e.g. a "Developer ID Application: …" cert), sign
#    with it. Set HARDENED_RUNTIME=1 to add --options runtime (required to
#    notarize). This is what scripts/release.sh uses.
#  - Else, use the stable self-signed dev identity from setup_signing.sh so the
#    Accessibility (TCC) grant survives rebuilds.
#  - Else, fall back to ad-hoc.
DEV_IDENTITY="onfly-translate-dev"
DEV_KEYCHAIN="onfly-codesign.keychain"
RUNTIME_FLAG=()
[ "${HARDENED_RUNTIME:-0}" = "1" ] && RUNTIME_FLAG=(--options runtime --timestamp)

if [ -n "${SIGN_IDENTITY:-}" ]; then
    echo "==> codesign with release identity '$SIGN_IDENTITY'"
    codesign --force --deep ${RUNTIME_FLAG[@]+"${RUNTIME_FLAG[@]}"} --sign "$SIGN_IDENTITY" "$APP"
elif security find-identity -p codesigning 2>/dev/null | grep -q "\"$DEV_IDENTITY\""; then
    echo "==> codesign with stable dev identity '$DEV_IDENTITY'"
    security unlock-keychain -p "onfly-local" "$DEV_KEYCHAIN" 2>/dev/null || true
    codesign --force --deep --sign "$DEV_IDENTITY" --keychain "$DEV_KEYCHAIN" "$APP"
else
    echo "==> Ad-hoc codesign (run scripts/setup_signing.sh for a stable identity)"
    codesign --force --deep --sign - "$APP"
fi

echo "==> Done: $APP"
echo "    Run with: open \"$APP\"   (or)   \"$APP/Contents/MacOS/$APP_NAME\""
