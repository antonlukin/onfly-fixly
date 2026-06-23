#!/usr/bin/env bash
# Builds onfly-fixly and assembles a runnable .app bundle (Developer ID / local).
# Usage: scripts/build_app.sh [debug|release]   (default: release)
set -euo pipefail

CONFIG="${1:-release}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="onfly-fixly"
BUILD_DIR="$ROOT/.build/$CONFIG"
APP="$ROOT/dist/$APP_NAME.app"

cd "$ROOT"

echo "==> swift build ($CONFIG)"
swift build -c "$CONFIG"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp "$BUILD_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"

# Bundle the KeyboardShortcuts resource bundle if SwiftPM produced one.
for b in "$BUILD_DIR"/*.bundle; do
    [ -e "$b" ] && cp -R "$b" "$APP/Contents/Resources/"
done

# Sign with the stable self-signed dev identity if present (run
# scripts/setup_signing.sh once to create it). This keeps a constant code
# identity across rebuilds so the Accessibility (TCC) grant is NOT reset every
# time. Falls back to ad-hoc if the identity is missing.
DEV_IDENTITY="onfly-translate-dev"
DEV_KEYCHAIN="onfly-codesign.keychain"
if security find-identity -p codesigning 2>/dev/null | grep -q "\"$DEV_IDENTITY\""; then
    echo "==> codesign with stable identity '$DEV_IDENTITY'"
    security unlock-keychain -p "onfly-local" "$DEV_KEYCHAIN" 2>/dev/null || true
    codesign --force --deep --sign "$DEV_IDENTITY" --keychain "$DEV_KEYCHAIN" "$APP"
else
    echo "==> Ad-hoc codesign (run scripts/setup_signing.sh for a stable identity)"
    codesign --force --deep --sign - "$APP"
fi

echo "==> Done: $APP"
echo "    Run with: open \"$APP\"   (or)   \"$APP/Contents/MacOS/$APP_NAME\""
