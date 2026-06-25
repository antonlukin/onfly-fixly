#!/usr/bin/env bash
# Build, Developer-ID-sign, notarize, and staple a distributable onfly-fixly.app,
# then produce a versioned .zip ready to attach to a GitHub Release.
#
# Prerequisites (one-time, require a paid Apple Developer Program membership):
#   1. A "Developer ID Application" certificate in your keychain.
#      Check with:  security find-identity -v -p codesigning | grep "Developer ID"
#   2. A stored notarytool credential profile:
#        xcrun notarytool store-credentials onfly-fixly \
#          --apple-id "you@example.com" --team-id "TEAMID" \
#          --password "app-specific-password"
#
# Usage:
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
#   NOTARY_PROFILE="onfly-fixly" \
#   ./scripts/release.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="onfly-fixly"
APP="$ROOT/dist/$APP_NAME.app"
cd "$ROOT"

: "${SIGN_IDENTITY:?Set SIGN_IDENTITY to your 'Developer ID Application: …' identity}"
: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your stored notarytool credential profile}"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT/Resources/Info.plist")"
ZIP="$ROOT/dist/${APP_NAME}-${VERSION}.zip"

echo "==> Building + signing with Developer ID (Hardened Runtime)"
SIGN_IDENTITY="$SIGN_IDENTITY" HARDENED_RUNTIME=1 "$ROOT/scripts/build_app.sh" release

echo "==> Verifying signature"
codesign --verify --strict --verbose=2 "$APP"

echo "==> Zipping for notarization"
rm -f "$ZIP"
/usr/bin/ditto -c -k --keepParent "$APP" "$ZIP"

echo "==> Submitting to Apple notary service (this can take a few minutes)"
xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait

echo "==> Stapling the ticket to the app"
xcrun stapler staple "$APP"

echo "==> Re-zipping the stapled app for distribution"
rm -f "$ZIP"
/usr/bin/ditto -c -k --keepParent "$APP" "$ZIP"

echo "==> Gatekeeper assessment"
spctl --assess --type execute --verbose=2 "$APP" || true

echo "==> Done: $ZIP"
echo "    Attach this .zip to a GitHub Release (e.g. tag v$VERSION)."
