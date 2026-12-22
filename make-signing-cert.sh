#!/bin/bash
# Create a stable, self-signed code-signing identity ("GMK67 Local") in your
# login keychain, so the app's Input Monitoring / Accessibility grants persist
# across rebuilds instead of resetting every time (the ad-hoc default).
#
# This only adds a local code-signing certificate to YOUR login keychain. It
# does not change system trust settings. macOS may ask you to allow the import,
# and the first signed build may prompt "codesign wants to use a key" — choose
# Always Allow. Re-run build-app.sh afterward.
set -euo pipefail

CN="GMK67 Local"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CN"; then
    echo "Identity '$CN' already exists — nothing to do."
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/ext.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = v3
prompt = no
[dn]
CN = $CN
[v3]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF

echo "==> Generating self-signed code-signing certificate"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -config "$TMP/ext.cnf" >/dev/null 2>&1

# macOS's keychain importer can't read the modern (OpenSSL 3.x) PKCS12 MAC/cipher,
# so force the legacy SHA1/3DES algorithms it understands.
LEGACY=""
if openssl pkcs12 -help 2>&1 | grep -q -- "-legacy"; then LEGACY="-legacy"; fi
openssl pkcs12 -export $LEGACY \
    -macalg sha1 -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES \
    -out "$TMP/id.p12" -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -passout pass:gmk67

echo "==> Importing into login keychain (you may be asked to allow this)"
security import "$TMP/id.p12" -k "$KEYCHAIN" -P gmk67 -T /usr/bin/codesign

echo "==> Done. Identity '$CN' is ready."
echo "    Now run ./build-app.sh (click \"Always Allow\" if codesign prompts)."
