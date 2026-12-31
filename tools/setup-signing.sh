#!/usr/bin/env bash
# Run once in a trusted interactive shell, NEVER in Actions.
set -euo pipefail
set +x
umask 077
repo="rinaalice2/bitwarden-android-access"
[[ -t 0 && -z ${GITHUB_ACTIONS:-} ]] || { echo 'Interactive use only.'; exit 1; }
for tool in gh keytool base64; do command -v "$tool" >/dev/null; done
repo_id=$(gh api "repos/$repo" --jq .id)
[[ $repo_id == 1519056404 ]] || { echo 'Repository identity mismatch.'; exit 1; }
names=$(gh secret list --repo "$repo" --json name --jq '.[].name')
if grep -q '^ACCESS_KEYSTORE_' <<<"$names"; then
    echo 'Existing signing secrets found. Refusing to replace them.'
    exit 1
fi
dir="$HOME/.vault-access-signing"
file="$dir/android.p12"
if [[ -e $dir ]]; then echo "Already exists: $dir. Refusing to rotate."; exit 1; fi
read -rsp 'New keystore password (16+ characters, ASCII, save separately): ' STORE_PASS
echo
read -rsp 'Repeat password: ' again
echo
export LC_ALL=C
[[ "$STORE_PASS" == "$again" && "$STORE_PASS" =~ ^[[:graph:]]{16,}$ ]] || {
    echo 'Passwords invalid or do not match.'
    exit 1
}
unset again
mkdir -m 700 "$dir"
export STORE_PASS
trap 'unset STORE_PASS' EXIT
keytool -genkeypair -alias access -keystore "$file" -storetype PKCS12 \
    -keyalg RSA -keysize 3072 -validity 12000 -dname "CN=Vault Access" \
    -storepass:env STORE_PASS -keypass:env STORE_PASS
echo "Back up $file securely outside this computer. Do not commit it."
keytool -list -alias access -keystore "$file" -storepass:env STORE_PASS
base64 < "$file" | tr -d '\r\n' | gh secret set ACCESS_KEYSTORE_BASE64 --repo "$repo"
printf '%s' "$STORE_PASS" | gh secret set ACCESS_KEYSTORE_PASSWORD --repo "$repo"
unset STORE_PASS
gh workflow run access.yml --ref main --repo "$repo"
echo "Started build: https://github.com/$repo/actions/workflows/access.yml"
