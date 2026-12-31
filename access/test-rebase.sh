#!/usr/bin/env bash
# Run the release-selection and publishing path against local Git repositories only.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export HOME=$temp GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
unset GH_TOKEN GITHUB_TOKEN
cd "$temp"
export GITHUB_REPOSITORY=fixture/fork GITHUB_EVENT_NAME=schedule
export GITHUB_SHA=1111111111111111111111111111111111111111
export GITHUB_STEP_SUMMARY=$temp/summary GITHUB_OUTPUT=$temp/output
git config --global user.email test@example.org
git config --global user.name fixture
git config --global url."file://$temp/repos/".insteadOf https://github.com/
git config --global uploadpack.allowFilter true
git config --global uploadpack.allowAnySHA1InWant true
git init -q -b main upstream
cd upstream
mkdir -p .github/workflows
echo inherited > .github/workflows/deploy.yml
echo baseline > file
git add . && git commit -qm base && git tag v2026.12.0-bwpm
anchor=$(git rev-parse HEAD)
git switch -qc access-patches
echo downstream > file
git commit -qam feature
git clone -q --bare . ../repos/fixture/fork.git
git switch -q main
echo v2 > new
git add new && git commit -qm v2 && git tag v2027.1.0-bwpm
git clone -q --bare . ../repos/bitwarden/android.git
cd ..
sed -e "s/^ANCHOR=.*/ANCHOR=$anchor/" "$here/prepare.sh" > check
cat > gh <<'FAKE'
#!/usr/bin/env bash
set -eu
if [[ $1 == release && $2 == create ]]; then
  [[ $3 == access-2027.1.0-3.1-preview && $* == *"--prerelease --latest=false"* ]]
  [[ $* == *"--target $SOURCE_SHA"* ]]
  [[ $* == *"VaultAccess-$TAG-preview.apk verification.txt SHA256SUMS"* ]]
  jq -n --rawfile notes ../notes.md '[{draft:false,body:$notes,assets:[{name:"test.apk",state:"uploaded",size:4}]}]' > "$HOME/releases"
elif [[ $1 == api && $2 == repos/fixture/fork/* ]]; then
  if [[ -s "$HOME/releases" ]]; then cat "$HOME/releases"; else echo '[]'; fi
elif [[ $1 == api ]]; then
  printf '[{"tag_name":"v2030.1.0-bwa","prerelease":false,"draft":false},{"tag_name":"v2027.3.0-bwpm","prerelease":true,"draft":false},{"tag_name":"v2027.2.0-bwpm","prerelease":false,"draft":true},{"tag_name":"%s","prerelease":false,"draft":false},{"tag_name":"v2026.12.0-bwpm","prerelease":false,"draft":false}]' "$fixture"
else
  [[ $1 == auth && $2 == setup-git ]]
fi
FAKE
chmod +x gh
export PATH="$temp:$PATH" fixture=v2027.1.0-bwpm
mkdir first publish skipped conflict
(cd first && bash ../check)
grep -qx "tag=$fixture" output
test "$(cat first/source/file)" = downstream
test "$(cat first/source/new)" = v2
test ! -e first/source/.github/workflows/deploy.yml
git -C first/source merge-base --is-ancestor "$fixture" HEAD
export TAG=$fixture BASE=$(sed -n 's/^base=//p' output)
export PATCH_SHA=$(sed -n 's/^patch=//p' output) TREE=$(sed -n 's/^tree=//p' output)
(cd publish && bash ../check record)
export SOURCE_SHA=$(sed -n 's/^source=//p' output)
export GITHUB_RUN_NUMBER=3 GITHUB_RUN_ID=100 GITHUB_RUN_ATTEMPT=1 MODE=preview
test "$(git -C repos/fixture/fork.git rev-parse "$SOURCE_SHA^{tree}")" = "$TREE"
mkdir retry signed
(cd retry && bash ../check)
test -s retry/source/new
apk="VaultAccess-$TAG-preview.apk"
echo test > "signed/$apk"
(cd signed && sha256sum "$apk" > SHA256SUMS)
printf 'mode=%s\nupstream=%s\npatch=%s\ntree=%s\nworkflow=%s\nrun=%s\n' \
    "$MODE" "$TAG" "$PATCH_SHA" "$TREE" "$GITHUB_SHA" "$GITHUB_RUN_NUMBER" > signed/verification.txt
if TREE=bad bash "$here/release.sh"; then exit 1; fi
bash "$here/release.sh"
(cd skipped && bash ../check)
grep -q 'Already built' summary
test ! -d skipped/source
git -C upstream switch -q main
echo conflicting > upstream/file
git -C upstream commit -qam conflict
export fixture=v2027.2.1-bwpm
git -C upstream tag "$fixture"
git -C upstream push -q ../repos/bitwarden/android.git "refs/tags/$fixture"
if (cd conflict && bash ../check) > conflict.log 2>&1; then exit 1; fi
grep -q 'Conflict on' conflict.log
test "$(git -C repos/fixture/fork.git rev-parse access-patches)" = "$PATCH_SHA"
echo 'PASS: release filtering, rebase, workflow isolation, verified release, retry, skip and conflict safety.'
