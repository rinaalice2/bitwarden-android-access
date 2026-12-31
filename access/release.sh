#!/usr/bin/env bash
# Runs on the clean publishing runner. Only signed, allowlisted files may leave it.
set -euo pipefail
[[ $TAG =~ ^v[0-9]{4}\.[0-9]{1,2}\.[0-9]+-bwpm$ && $SOURCE_SHA =~ ^[a-f0-9]{40}$ ]]
[[ $MODE == preview || $MODE == release ]]
[[ $GITHUB_RUN_NUMBER =~ ^[0-9]+$ && $GITHUB_RUN_ATTEMPT =~ ^[0-9]+$ ]]
branch="access-builds/$TAG/${PATCH_SHA:0:12}-${GITHUB_SHA:0:12}"
version=${TAG#v}
version=${version%-bwpm}
release="access-$version-$GITHUB_RUN_NUMBER.$GITHUB_RUN_ATTEMPT-$MODE"
repo="https://github.com/$GITHUB_REPOSITORY"
cd signed
apk="VaultAccess-$TAG-$MODE.apk"
for asset in "$apk" verification.txt SHA256SUMS; do
    [[ -s $asset && -f $asset && ! -L $asset ]]
done
sha256sum "$apk" | cmp - SHA256SUMS
for expected in "mode=$MODE" "upstream=$TAG" "patch=$PATCH_SHA" "tree=$TREE" \
    "workflow=$GITHUB_SHA" "run=$GITHUB_RUN_NUMBER"; do
    grep -Fxq "$expected" verification.txt
done
flags=()
if [[ $MODE == preview ]]; then
    flags+=(--prerelease --latest=false)
    notice='**動作確認用の一時署名です。** 次回の APK で上書き更新できません。テスト用アカウントでお試しください。'
else
    notice='固定鍵で署名した APK です。更新前に署名証明書の指紋を確認してください。'
fi
{
    echo "$notice"
    echo
    echo "Cloudflare Access 対応の非公式 Android 版です。F-Droid 向けの構成でビルドしています。"
    echo
    echo "- [導入手順]($repo/blob/$GITHUB_SHA/README.md) · [公式版 $TAG](https://github.com/bitwarden/android/releases/tag/$TAG)"
    echo "- [ソース]($repo/tree/$SOURCE_SHA) · [ビルド記録]($repo/actions/runs/$GITHUB_RUN_ID)"
    echo "- SHA-256  $(cut -d ' ' -f1 SHA256SUMS)"
    echo
    echo "<!-- built $branch -->"
} > ../notes.md
gh release create "$release" --repo "$GITHUB_REPOSITORY" --target "$SOURCE_SHA" \
    --title "Vault Access $version · $MODE #$GITHUB_RUN_NUMBER" --notes-file ../notes.md \
    "${flags[@]}" "$apk" verification.txt SHA256SUMS
echo "[GitHub Release]($repo/releases/tag/$release)" >> "$GITHUB_STEP_SUMMARY"
