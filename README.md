# Vault Access for Android

Bitwarden Android の公開ソースをベースにした非公式の個人用フォークです。セルフホストのログイン、同期、添付ファイルなどの API 通信と、アプリ内のアイコン取得に Cloudflare Access のサービス認証を追加します。Android の VPN 枠は使いません。

[APK のダウンロード](https://github.com/rinaalice2/bitwarden-android-access/releases) · [ビルド](https://github.com/rinaalice2/bitwarden-android-access/actions/workflows/access.yml) · [アプリの変更内容](https://github.com/rinaalice2/bitwarden-android-access/tree/access-patches) · [上流との差分](https://github.com/rinaalice2/bitwarden-android-access/compare/ea356b94ff090bde8329fd0a73589deeff7b8d0e...access-patches) · [公式リリース](https://github.com/bitwarden/android/releases)

## APK を試す

1. [Releases](https://github.com/rinaalice2/bitwarden-android-access/releases) の **Assets** から `VaultAccess-…apk` をダウンロードします。検証用の一時署名は **Pre-release** と表示されます。
2. 同じリリースの `SHA256SUMS` と `verification.txt` にハッシュ、署名証明書の指紋、ソースの識別子を記録しています。手動でビルドする場合は Actions の **Access Android** → **Run workflow** で `main` を選びます。
3. アプリ名は **Vault Access**、パッケージ名は `com.x8bit.bitwarden.access` です。公式版とは別にインストールできます。F-Droid 向けのリリース構成を使うため Firebase のプッシュ通知はありません。必要な時に手動で同期してください。

**preview は検証用です。** 毎回別の鍵を使い、ジョブ終了時に破棄します。上書き更新できないためテスト用アカウントで試してください。初回の実運用前に以下の固定署名を設定してください。アプリ削除時には端末内のデータも消えます。

## 固定署名を一度だけ設定する

新しい専用鍵を作る場合は、JDK 21 と GitHub CLI がある信頼できる端末で、このフォークの `main` をチェックアウトします。リポジトリの Actions シークレットを管理できるアカウントで GitHub CLI にログインし、[スクリプト](tools/setup-signing.sh) を確認してから実行します。

```bash
bash tools/setup-signing.sh
```

パスワードは他のサービスと共用せず、パスワード管理アプリのマスターパスワードとも別にしてください。鍵は `~/.vault-access-signing/android.p12` に作成されます。鍵とパスワードは別々に安全な場所にバックアップしてください。スクリプトは既存の鍵やシークレットがあると停止し、新規登録が完了するとビルドを開始します。

すでに専用鍵がある場合は [Actions secrets](https://github.com/rinaalice2/bitwarden-android-access/settings/secrets/actions) に以下を登録し、手動実行してください。GitHub 上での自動更新に個人用アクセストークンは不要です。

| シークレット | 内容 |
| --- | --- |
| `ACCESS_KEYSTORE_BASE64` | エイリアスが `access` の PKCS#12 ファイルを Base64 化した値 |
| `ACCESS_KEYSTORE_PASSWORD` | ストアと秘密鍵に共通のパスワード |

片方だけ設定されていると署名は失敗します。固定署名の初回は preview をアンインストールしてから導入します。以後は同じ鍵を維持し、新しい実行番号の APK を使用してください。公開フォークの書き込み権限を信頼できる人だけに制限してください。

## サーバーと Android の設定

1. Vaultwarden 専用のホスト名を用意します。Cloudflare Access のアプリをホスト名全体に設定し、[端末別の Service Token](https://developers.cloudflare.com/cloudflare-one/access-controls/service-credentials/service-tokens/) を許可する **Service Auth** ポリシーを作ります。管理ページは外部から到達させず、API を Access の対象外にしないでください。
2. その後に Cloudflare Tunnel でホスト名を接続します。自宅側でポートを転送する必要はありません。外部には Cloudflare の入口があり、HTTPS は Cloudflare で終端されます。認証情報なしのリクエストが Vaultwarden に到達しないことを確認してください。
3. Vault Access のログイン画面でセルフホストを選び、サーバー URL に `https://vault.example.org` のように入力します。パス、クエリ、ユーザー情報は指定できません。ポートを明示できます。
4. **Cloudflare Access / HTTPヘッダー** に `CF-Access-Client-Id` と `CF-Access-Client-Secret` を両方入力し、上部の保存を押します。その他のリバースプロキシ用に追加の `X-` ヘッダーを1組設定できます。通常は空欄で構いません。値には空白を含まない印字可能な ASCII 文字を使います。
5. テスト用の保管庫でログイン、項目の追加、別端末との同期を確認してください。サービス認証とは別に Vaultwarden のログインと二段階認証も必要に応じて設定します。

### 秘密情報の取り扱い

- サービストークンは端末で入力します。GitHub、ソース、APK やログには入れません。既存の Android Keystore 対応ストレージで暗号化し、HTTPS のホストとポート単位で保存します。同一サーバーの全アカウントで共有し、ログアウト後も保持します。
- 保存済みの場合、全欄を空にして保存すると設定を維持します。変更時は全項目を再入力してください。削除は該当 URL で削除ボタンを選び、上部の保存を押します。端末を紛失した場合は Cloudflare でも失効させてください。
- ホスト名の部分一致やサブドメインを許可しません。ヘッダーは送信直前に付け、リダイレクト先で再判定します。別のアプリ、外部ブラウザ、ブラウザ拡張、WebView の認証フローには適用されません。オフライン編集を追加する変更も含みません。

## 自動リベースの仕組み

- `main` には[ワークフロー](.github/workflows/access.yml)と管理スクリプトがあります。アプリの変更は `access-patches` に置きます。変更を足す場合は基点 `v2026.12.0-bwpm` からの直線的な履歴を保ってください。
- 毎日 10:23（日本時間）に GitHub Actions が公式の直近100件のリリースを検索し、下書き・プレリリース・Authenticator を除外した `v年.月.修正版-bwpm` の最高バージョンを選びます。GitHub の混雑で開始が遅れる場合があります。
- [prepare.sh](access/prepare.sh) が一時作業ツリーで `git rebase --onto` を実行します。競合時は上書きせずに失敗し、ファイル名をログに残します。パッチを修正後、手動で再実行してください。
- テスト・ビルド、署名・検証、ソース記録・リリース公開は別ランナーで実行します。ビルドには署名鍵や書き込み権限を渡しません。署名ジョブでは上流の Gradle を実行しません。生成したブランチでは上流のワークフローを取り除きます。
- 成功したソースは `access-builds/公式タグ/パッチID-管理ブランチID` に保存します。ビルド時の版名はタグから、versionCode は実行番号から注入します。署名済み APK と検証用ファイルを GitHub Releases に公開し、同じ組み合わせが公開済みなら定期実行時にスキップします。手動実行なら同じ版でも再ビルドできます。APK は Actions の成果物にも60日間保存し、自動インストールは行いません。
- GitHub が長期間活動のない公開リポジトリの定期実行を停止した場合、Actions で再度有効化してください。
- リベースの単体確認は `bash access/test-rebase.sh` でローカルの一時 Git リポジトリのみを使って実行できます。

[Bitwarden Android](https://github.com/bitwarden/android) をベースにした非公式ビルドです。[GPLv3](LICENSE.txt) と上流の著作権表示が適用されます。

---

# Bitwarden Android

## Contents

- [Compatibility](#compatibility)
- [Setup](#setup)
- [Dependencies](#dependencies)
- [Documentation](#documentation)

## Compatibility

- **Minimum SDK**: 29 (Android 10)
- **Target SDK**: 37 (Android 17)
- **Device Types Supported**: Phone and Tablet
- **Orientations Supported**: Portrait and Landscape

## Setup

1. Clone the repository:

    ```sh
    $ git clone https://github.com/bitwarden/android
    ```

2. Create a `user.properties` file in the root directory of the project and add the following properties:

    - `gitHubToken`: A "classic" Github Personal Access Token (PAT) with the `read:packages` scope (ex: `gitHubToken=gph_xx...xx`). These can be generated by going to the [Github tokens page](https://github.com/settings/tokens). See [the Github Packages user documentation concerning authentication](https://docs.github.com/en/packages/working-with-a-github-packages-registry/working-with-the-gradle-registry#authenticating-to-github-packages) for more details.
    - `localSdk`: A boolean value to determine if the SDK should be loaded from the local maven artifactory (ex: `localSdk=true`). This is particularly useful when developing new SDK capabilities. Review [Linking SDK to clients](https://contributing.bitwarden.com/getting-started/sdk/#linking-the-sdk-to-clients) for more details.

3. Setup the code style formatter:

    All code must follow the guidelines described in the [Code Style Guidelines document](docs/STYLE_AND_BEST_PRACTICES.md). To aid in adhering to these rules, all contributors should apply `docs/bitwarden-style.xml` as their code style scheme. In IntelliJ / Android Studio:

    - Navigate to `Preferences > Editor > Code Style`.
    - Hit the `Manage` button next to `Scheme`.
    - Select `Import`.
    - Find the `bitwarden-style.xml` file in the project's `docs/` directory.
    - Import "from" `BitwardenStyle` "to" `BitwardenStyle`.
    - Hit `Apply` and `OK` to save the changes and exit Preferences.

    Note that in some cases you may need to restart Android Studio for the changes to take effect.

    All code should be formatted before submitting a pull request. This can be done manually but it can also be helpful to create a macro with a custom keyboard binding to auto-format when saving. In Android Studio on OS X:

    - Select `Edit > Macros > Start Macro Recording`
    - Select `Code > Optimize Imports`
    - Select `Code > Reformat Code`
    - Select `File > Save All`
    - Select `Edit > Macros > Stop Macro Recording`

    This can then be mapped to a set of keys by navigating to `Android Studio > Preferences` and editing the macro under `Keymap` (ex : shift + command + s).

    Please avoid mixing formatting and logical changes in the same commit/PR. When possible, fix any large formatting issues in a separate PR before opening one to make logical changes to the same code. This helps others focus on the meaningful code changes when reviewing the code.

4. Setup JDK `Version` `21`:

    - Navigate to `Preferences > Build, Execution, Deployment > Build Tools > Gradle`.
    - Hit the selected Gradle JDK next to `Gradle JDK:`.
    - Select a `21.x` version or hit `Download JDK...` if not present.
    - Select `Version` `21`.
    - Select your preferred `Vendor`.
    - Hit `Download`.
    - Hit `Apply`.

5. Setup `detekt` pre-commit hook (optional):

Run the following script from the root of the repository to install the hook. This will overwrite any existing pre-commit hook if present.

```shell
echo "Writing detekt pre-commit hook..."
cat << 'EOL' > .git/hooks/pre-commit
#!/usr/bin/env bash

echo "Running detekt check..."
OUTPUT="/tmp/detekt-$(date +%s)"
./gradlew -Pprecommit=true detekt > $OUTPUT
EXIT_CODE=$?
if [ $EXIT_CODE -ne 0 ]; then
  cat $OUTPUT
  rm $OUTPUT
  echo "***********************************************"
  echo "                 detekt failed                 "
  echo " Please fix the above issues before committing "
  echo "***********************************************"
  exit $EXIT_CODE
fi
rm $OUTPUT
EOL
echo "detekt pre-commit hook written to .git/hooks/pre-commit"
echo "Making the hook executable"
chmod +x .git/hooks/pre-commit

echo "detekt pre-commit hook installed successfully to .git/hooks/pre-commit"
```

## Dependencies

### Application Dependencies

The following is a list of all third-party dependencies included as part of the application beyond the standard Android SDK.

- **AndroidX Activity**
    - https://developer.android.com/jetpack/androidx/releases/activity
    - Purpose: Allows access composable APIs built on top of Activity.
    - License: Apache 2.0

- **AndroidX Appcompat**
    - https://developer.android.com/jetpack/androidx/releases/appcompat
    - Purpose: Allows access to new APIs on older API versions.
    - License: Apache 2.0

- **AndroidX Autofill**
    - https://developer.android.com/jetpack/androidx/releases/autofill
    - Purpose: Allows access to tools for building inline autofill UI.
    - License: Apache 2.0

- **AndroidX Biometrics**
    - https://developer.android.com/jetpack/androidx/releases/biometric
    - Purpose: Authenticate with biometrics or device credentials.
    - License: Apache 2.0

- **AndroidX Browser**
    - https://developer.android.com/jetpack/androidx/releases/browser
    - Purpose: Displays webpages with the user's default browser.
    - License: Apache 2.0

- **AndroidX Camera**
    - https://developer.android.com/jetpack/androidx/releases/camera
    - Purpose: Display and capture images for barcode scanning.
    - License: Apache 2.0

- **AndroidX Compose**
    - https://developer.android.com/jetpack/androidx/releases/compose
    - Purpose: A Kotlin-based declarative UI framework.
    - License: Apache 2.0

- **AndroidX Core**
    - https://developer.android.com/jetpack/androidx/releases/core
    - Purpose: Backwards compatible platform features and APIs.
    - License: Apache 2.0

- **AndroidX Credentials**
    - https://developer.android.com/jetpack/androidx/releases/credentials
    - Purpose: Unified access to user's credentials.
    - License: Apache 2.0

- **AndroidX Lifecycle**
    - https://developer.android.com/jetpack/androidx/releases/lifecycle
    - Purpose: Lifecycle aware components and tooling.
    - License: Apache 2.0

- **AndroidX Navigation**
    - https://developer.android.com/jetpack/androidx/releases/navigation
    - Purpose: Provides a consistent API for navigating between Android components.
    - License: Apache 2.0

- **AndroidX Room3**
    - https://developer.android.com/jetpack/androidx/releases/room3
    - Purpose: A convenient SQLite-based persistence layer for Android.
    - License: Apache 2.0

- **AndroidX Security**
    - https://developer.android.com/jetpack/androidx/releases/security
    - Purpose: Safely manage keys and encrypt files and sharedpreferences.
    - License: Apache 2.0

- **AndroidX WorkManager**
    - https://developer.android.com/jetpack/androidx/releases/work
    - Purpose: The WorkManager is used to schedule deferrable, asynchronous tasks that must be run reliably.
    - License: Apache 2.0

- **Coil**
    - https://github.com/coil-kt/coil
    - Purpose: Image loading and caching.
    - License: Apache 2.0

- **Dagger Hilt**
    - https://github.com/google/dagger
    - Purpose: Dependency injection framework.
    - License: Apache 2.0

- **kotlinx.collections.immutable**
    - https://github.com/Kotlin/kotlinx.collections.immutable
    - Purpose: Immutable collection interfaces and implementation prototypes for Kotlin.
    - License: Apache 2.0

- **kotlinx.coroutines**
    - https://github.com/Kotlin/kotlinx.coroutines
    - Purpose: Kotlin coroutines library for asynchronous and reactive code.
    - License: Apache 2.0

- **kotlinx.serialization**
    - https://github.com/Kotlin/kotlinx.serialization/
    - Purpose: JSON serialization library for Kotlin.
    - License: Apache 2.0

- **OkHttp 3**
    - https://github.com/square/okhttp
    - Purpose: An HTTP client used by the library to intercept and log traffic.
    - License: Apache 2.0

- **Retrofit 2**
    - https://github.com/square/retrofit
    - Purpose: A networking layer interface.
    - License: Apache 2.0

- **Timber**
    - https://github.com/JakeWharton/timber
    - Purpose: Extensible logging library for Android.
    - License: Apache 2.0

- **ZXing**
    - https://github.com/zxing/zxing
    - Purpose: Barcode scanning and generation.
    - License: Apache 2.0

The following is an additional list of third-party dependencies that are only included in the non-F-Droid build variants of the application.

- **Firebase Cloud Messaging**
    - https://github.com/firebase/firebase-android-sdk
    - Purpose: Allows for push notification support.
    - License: Apache 2.0

- **Firebase Crashlytics**
    - https://github.com/firebase/firebase-android-sdk
    - Purpose: SDK for crash and non-fatal error reporting.
    - License: Apache 2.0

- **Google Play Reviews**
    - https://developer.android.com/reference/com/google/android/play/core/release-notes
    - Purpose: On standard builds provide an interface to add a review for the password manager application in Google Play.
    - License: Apache 2.0

### Development Environment Dependencies

The following is a list of additional third-party dependencies used as part of the local development environment. This includes test-related artifacts as well as tools related to code quality and linting. These are not present in the final packaged application.

- **detekt**
    - https://github.com/detekt/detekt
    - Purpose: A static code analysis tool for the Kotlin programming language.
    - License: Apache 2.0

- **JUnit 5**
    - https://github.com/junit-team/junit5
    - Purpose: Unit Testing framework for testing application code.
    - License: Eclipse Public License 2.0

- **MockK**
    - https://github.com/mockk/mockk
    - Purpose: Kotlin-friendly mocking library.
    - License: Apache 2.0

- **Robolectric**
    - https://github.com/robolectric/robolectric
    - Purpose: A unit testing framework for code directly depending on the Android framework.
    - License: MIT

- **Turbine**
    - https://github.com/cashapp/turbine
    - Purpose: A small testing library for kotlinx.coroutine's Flow.
    - License: Apache 2.0

### CI/CD Dependencies

The following is a list of additional third-party dependencies used as part of the CI/CD workflows. These are not present in the final packaged application.

- **Fastlane**
    - https://fastlane.tools/
    - Purpose: Automates building, signing, and distributing applications.
    - License: MIT

- **Kover**
    - https://github.com/Kotlin/kotlinx-kover
    - Purpose: Kotlin code coverage toolset.
    - License: Apache 2.0

## Documentation

Architecture, code style, and troubleshooting guides live in the [`docs/`](docs/README.md) folder.
