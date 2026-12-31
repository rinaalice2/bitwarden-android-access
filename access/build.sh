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
sdk=$(awk -F'"' '/^compileSdk = /{print $2}' "$catalog")
[[ $sdk =~ ^[0-9]+$ ]]
if [[ ! -f "$ANDROID_HOME/platforms/android-$sdk/android.jar" ]]; then
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platforms;android-$sdk"
fi
# Use only the job's read-only packages token, never the signing credentials.
./gradlew --no-daemon --max-workers=2 --console=plain \
    :network:testDebugUnitTest --tests 'com.bitwarden.network.interceptor.AccessInterceptorTest' \
    :app:assembleFdroidRelease
apks=(app/build/outputs/apk/fdroid/release/*.apk)
[[ ${#apks[@]} == 1 && -s ${apks[0]} ]]
mkdir -p ../out
cp "${apks[0]}" ../out/unsigned.apk
