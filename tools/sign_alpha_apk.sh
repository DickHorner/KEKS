#!/usr/bin/env bash
# Re-sign an optimized, debug-signed APK with the pinned alpha certificate.
set -euo pipefail

input=$1
output=$2
version=$3
code=$4

: "${KEKS_ALPHA_KEYSTORE_BASE64:?Missing alpha keystore secret}"
: "${KEKS_ALPHA_KEYSTORE_PASSWORD:?Missing alpha keystore password}"
: "${KEKS_ALPHA_CERT_SHA256:?Missing pinned alpha certificate fingerprint}"

expected="${KEKS_ALPHA_CERT_SHA256,,}"
expected="${expected//:/}"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]]

build_tools=$(find "${ANDROID_HOME:?}/build-tools" -mindepth 1 -maxdepth 1 -type d |
  grep -E '/[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
test -x "$build_tools/apksigner"
test -x "$build_tools/aapt"

umask 077
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '%s' "$KEKS_ALPHA_KEYSTORE_BASE64" | base64 --decode > "$work/alpha.p12"
fingerprint=$(keytool -exportcert -storetype PKCS12 -keystore "$work/alpha.p12" \
  -alias keks -storepass:env KEKS_ALPHA_KEYSTORE_PASSWORD | sha256sum | cut -d ' ' -f 1)
if [[ "$fingerprint" != "$expected" ]]; then
  echo "Alpha signing certificate does not match the pinned fingerprint." >&2
  exit 1
fi

"$build_tools/apksigner" sign --ks "$work/alpha.p12" --ks-type PKCS12 \
  --ks-key-alias keks --ks-pass env:KEKS_ALPHA_KEYSTORE_PASSWORD \
  --key-pass env:KEKS_ALPHA_KEYSTORE_PASSWORD --v4-signing-enabled false \
  --out "$output" "$input"

# Hash the actual DER certificate, not apksigner's human-readable signer label.
verification=$("$build_tools/apksigner" verify --verbose --print-certs-pem "$output")
printf '%s\n' "$verification"
if [[ $(grep -Fxc -- '-----BEGIN CERTIFICATE-----' <<< "$verification") != 1 ||
      $(grep -Fxc -- '-----END CERTIFICATE-----' <<< "$verification") != 1 ]]; then
  echo "Expected exactly one APK signing certificate." >&2
  exit 1
fi
signed_fingerprint=$(sed -n '/^-----BEGIN CERTIFICATE-----$/,/^-----END CERTIFICATE-----$/p' <<< "$verification" |
  sed '1d;$d' | base64 --decode | sha256sum | cut -d ' ' -f 1)
if [[ "$signed_fingerprint" != "$expected" ]]; then
  echo "APK signing certificate does not match the pinned fingerprint." >&2
  exit 1
fi

badging=$("$build_tools/aapt" dump badging "$output")
grep -Fq "package: name='com.github.dickhorner.keks' versionCode='$code' versionName='$version'" <<< "$badging"
grep -Eq "^native-code: 'arm64-v8a'[[:space:]]*$" <<< "$badging"
echo "Verified KEKS $version (versionCode $code), ARM64 and pinned signature."
