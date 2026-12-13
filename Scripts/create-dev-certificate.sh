#!/bin/bash
# Creates a self-signed code signing certificate named "Lahza Dev" in your login keychain.
#
# macOS ties the Accessibility and Screen Recording grants to the app's code signature.
# Signing every build with the same certificate keeps those grants across rebuilds.
# The certificate never leaves this Mac; delete it any time from Keychain Access.
set -euo pipefail

name="Lahza Dev"
keychain="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$name" "$keychain" >/dev/null 2>&1; then
    echo "A certificate named \"$name\" already exists."
    exit 0
fi

workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT

cat >"$workdir/certificate.conf" <<EOF
[req]
distinguished_name = subject
x509_extensions = extensions
prompt = no

[subject]
CN = $name

[extensions]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

# The system OpenSSL (LibreSSL) writes PKCS#12 files that `security import` can read.
openssl=/usr/bin/openssl
password="$(uuidgen)"

"$openssl" req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$workdir/certificate.conf" \
    -keyout "$workdir/key.pem" -out "$workdir/certificate.pem" 2>/dev/null
"$openssl" pkcs12 -export -name "$name" \
    -inkey "$workdir/key.pem" -in "$workdir/certificate.pem" \
    -out "$workdir/identity.p12" -passout "pass:$password"

security import "$workdir/identity.p12" -k "$keychain" -P "$password" -T /usr/bin/codesign >/dev/null

echo "Created \"$name\". The first build may ask to use the key: choose Always Allow."
