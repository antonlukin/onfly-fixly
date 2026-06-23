#!/usr/bin/env bash
# Creates a stable, self-signed code-signing identity in a dedicated keychain so
# that rebuilds keep the SAME code identity. This stops macOS from resetting the
# Accessibility (TCC) grant on every rebuild.
#
# Idempotent: safe to run repeatedly. Does NOT need your login keychain password
# (it uses its own keychain with a known password).
set -euo pipefail

IDENTITY="onfly-translate-dev"
KC_NAME="onfly-codesign"
KC_FILE="$HOME/Library/Keychains/${KC_NAME}.keychain-db"
KC_PASS="onfly-local"

if security find-identity -v -p codesigning 2>/dev/null | grep -q "$IDENTITY"; then
    echo "==> Identity '$IDENTITY' already present — nothing to do."
    exit 0
fi

echo "==> Creating keychain $KC_FILE"
security create-keychain -p "$KC_PASS" "$KC_NAME.keychain" 2>/dev/null || true
security set-keychain-settings "$KC_NAME.keychain"            # no auto-lock timeout
security unlock-keychain -p "$KC_PASS" "$KC_NAME.keychain"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/openssl.cnf" <<'EOF'
[req]
distinguished_name = dn
x509_extensions = v3
prompt = no
[dn]
CN = onfly-translate-dev
[v3]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

echo "==> Generating self-signed code-signing certificate"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" \
    -config "$TMP/openssl.cnf"

# -legacy: OpenSSL 3.x defaults to a PKCS12 MAC that Apple's `security` cannot
# verify; the legacy algorithms import cleanly.
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" \
    -out "$TMP/id.p12" -passout pass:"$KC_PASS" -name "$IDENTITY"

echo "==> Importing identity into keychain"
security import "$TMP/id.p12" -k "$KC_FILE" -P "$KC_PASS" \
    -T /usr/bin/codesign -A

# Allow codesign to use the private key without an interactive prompt.
security set-key-partition-list -S apple-tool:,apple:,codesign: \
    -s -k "$KC_PASS" "$KC_FILE" >/dev/null

# Make the keychain visible to the default search list so codesign finds it.
EXISTING="$(security list-keychains -d user | sed -e 's/\"//g' -e 's/^[[:space:]]*//')"
security list-keychains -d user -s $EXISTING "$KC_FILE"

echo "==> Done. Available code-signing identities:"
security find-identity -v -p codesigning | grep "$IDENTITY" || true
