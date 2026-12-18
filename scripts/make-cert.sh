#!/bin/zsh
set -euo pipefail

NAME="MySTT Dev"
KEYCHAIN=$HOME/Library/Keychains/login.keychain-db

if security find-certificate -c "$NAME" $KEYCHAIN >/dev/null 2>&1; then
  echo "Certificate '$NAME' already exists"
  exit 0
fi

WORK=$(mktemp -d)
trap 'rm -rf $WORK' EXIT

cat > $WORK/cert.conf <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
EOF

/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config $WORK/cert.conf -keyout $WORK/key.pem -out $WORK/cert.pem
/usr/bin/openssl pkcs12 -export -inkey $WORK/key.pem -in $WORK/cert.pem -name "$NAME" -passout pass:mystt -out $WORK/cert.p12
security import $WORK/cert.p12 -k $KEYCHAIN -P mystt -T /usr/bin/codesign
echo "Certificate '$NAME' imported"
