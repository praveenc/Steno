#!/usr/bin/env bash
#
# Create the self-signed code-signing identity Scripts/bundle.sh signs with,
# once per Mac, so Accessibility and Screen Recording grants survive rebuilds.
#
# Usage:
#   Scripts/make-signing-identity.sh
#
# It makes a 10-year RSA key and certificate (CN "Steno Local Signing",
# extended key usage Code Signing), imports them into the login keychain with
# the private key usable by /usr/bin/codesign only, and deletes the key file.
# Nothing is written to the repository. It does nothing when the identity
# already exists. To remove it: Keychain Access > login > My Certificates.
#
# The certificate is not trusted by the system, and need not be: codesign signs
# with any identity, and macOS privacy grants match the signature's designated
# requirement, not a trust chain. Gatekeeper rejects the app, which does not
# matter for a locally built bundle.

set -euo pipefail

NAME="${STENO_SIGNING_IDENTITY:-Steno Local Signing}"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
# The system LibreSSL, whose PKCS#12 output the keychain imports; Homebrew's
# OpenSSL 3 writes a format `security import` rejects without -legacy.
OPENSSL=/usr/bin/openssl

if security find-identity -p codesigning "$KEYCHAIN" | grep -qF "\"$NAME\""; then
    echo "\"$NAME\" already exists in the login keychain; nothing to do."
    exit 0
fi

work="$(mktemp -d)"
chmod 700 "$work"
trap 'rm -rf "$work"' EXIT

cat > "$work/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
subjectKeyIdentifier = hash
CNF

"$OPENSSL" req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$work/cert.cnf" \
    -keyout "$work/key.pem" -out "$work/cert.pem" 2>/dev/null
pass="$("$OPENSSL" rand -hex 16)"
"$OPENSSL" pkcs12 -export -in "$work/cert.pem" -inkey "$work/key.pem" -name "$NAME" \
    -out "$work/id.p12" -passout "pass:$pass"
security import "$work/id.p12" -k "$KEYCHAIN" -P "$pass" -T /usr/bin/codesign >/dev/null
rm -P "$work/key.pem"

security find-identity -p codesigning "$KEYCHAIN" | grep -F "\"$NAME\""
echo "Created \"$NAME\". Run Scripts/bundle.sh, install, and grant Accessibility and"
echo "Screen Recording once; later rebuilds keep the grants."
