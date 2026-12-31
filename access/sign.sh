#!/usr/bin/env bash
set -euo pipefail
umask 077
tools=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
tools=${tools%/*}
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
if [[ -n $STORE && -n $STORE_PASS ]]; then
    mode=release
    printf '%s' "$STORE" | base64 -d > "$dir/key.p12"
elif [[ -z $STORE && -z $STORE_PASS ]]; then
    mode=preview
    echo "::warning::One-time signing key. For testing only. Configure both ACCESS_KEYSTORE secrets before real use."
    export STORE_PASS=$(openssl rand -hex 32)
    keytool -genkeypair -alias access -keystore "$dir/key.p12" -storetype PKCS12 \
        -keyalg RSA -keysize 3072 -validity 30 -dname "CN=Access Preview" \
        -storepass:env STORE_PASS -keypass:env STORE_PASS >/dev/null
else
    echo '::error::Configure both signing secrets, or neither for an ephemeral preview.'
    exit 1
fi
unset STORE
mkdir signed
apk="signed/VaultAccess-$TAG-$mode.apk"
"$tools/zipalign" -c -P 16 4 input/unsigned.apk || {
    "$tools/zipalign" -f -P 16 4 input/unsigned.apk "$dir/aligned.apk"
    mv "$dir/aligned.apk" input/unsigned.apk
}
"$tools/apksigner" sign --ks "$dir/key.p12" --ks-key-alias access \
    --ks-pass env:STORE_PASS --key-pass env:STORE_PASS --v4-signing-enabled false \
    --out "$apk" input/unsigned.apk
unset STORE_PASS
"$tools/apksigner" verify --verbose --print-certs "$apk" > signed/verification.txt
"$tools/aapt" dump badging "$apk" > "$dir/info"
grep "^package: name='com.x8bit.bitwarden.access'" "$dir/info" >> signed/verification.txt
if grep -q '^application-debuggable' "$dir/info"; then exit 1; fi
printf 'mode=%s\nupstream=%s\nbase=%s\npatch=%s\ntree=%s\nworkflow=%s\nrun=%s\n' \
    "$mode" "$TAG" "$BASE" "$PATCH_SHA" "$TREE" "$GITHUB_SHA" "$GITHUB_RUN_NUMBER" >> signed/verification.txt
(cd signed && sha256sum *.apk > SHA256SUMS)
echo "mode=$mode" >> "$GITHUB_OUTPUT"
{
    echo "### Vault Access · $mode"
    if [[ $mode == preview ]]; then
        echo "Test accounts only. The temporary key cannot sign updates."
    fi
    echo '~~~'
    cat signed/verification.txt signed/SHA256SUMS
    echo '~~~'
} >> "$GITHUB_STEP_SUMMARY"
