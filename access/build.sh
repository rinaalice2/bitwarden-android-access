#!/usr/bin/env bash
set -euo pipefail
cd source
version=${TAG#v}
version=${version%-bwpm}
catalog=gradle/libs.versions.toml
# Upstream CI injects version metadata; the source tag can still contain placeholders.
sed -i -E "s/^appVersionName = .*/appVersionName = \"$version-access\"/; s/^appVersionCode = .*/appVersionCode = \"$GITHUB_RUN_NUMBER\"/" "$catalog"
grep -Fqx "appVersionCode = \"$GITHUB_RUN_NUMBER\"" "$catalog"
grep -Fqx "appVersionName = \"$version-access\"" "$catalog"
# Let AGP provision its exact platform (including minor API revisions) and build tools.
plugin=io/gitlab/arturbosch/detekt/io.gitlab.arturbosch.detekt.gradle.plugin
for registry in https://plugins.gradle.org/m2 https://repo.maven.apache.org/maven2; do
    curl -sSL --max-time 30 -o /dev/null -w "$registry detekt metadata HTTP %{http_code}\n" \
        "$registry/$plugin/1.23.8/io.gitlab.arturbosch.detekt.gradle.plugin-1.23.8.pom" || true
done
# Use only the job's read-only packages token, never the signing credentials.
./gradlew --info --no-daemon --max-workers=2 --console=plain \
    :network:testDebugUnitTest --tests 'com.bitwarden.network.interceptor.AccessInterceptorTest' \
    :app:assembleFdroidRelease
apks=(app/build/outputs/apk/fdroid/release/*.apk)
[[ ${#apks[@]} == 1 && -s ${apks[0]} ]]
mkdir -p ../out
cp "${apks[0]}" ../out/unsigned.apk
