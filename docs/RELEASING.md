# Releasing Gameloss

Releases are driven by git tags. Pushing a tag `vX.Y.Z` runs
[`release.yml`](../.github/workflows/release.yml), which builds every
platform and publishes a GitHub release.

## Version numbers

`pubspec.yaml` holds both numbers: `version: 1.4.2+9`.

- **`1.4.2`** is the version name, following
  [Semantic Versioning](https://semver.org): *major* for changes that break
  stored data or claim packets, *minor* for new features or new states,
  *patch* for fixes and rule-pack corrections.
- **`9`** is the build number. It goes up by exactly one with every release
  and never goes down, because Android (`versionCode`) and iOS
  (`CFBundleVersion`) reject updates with a lower number. Per-CPU Android
  APKs add 1000 × the ABI number on top automatically.

CI builds of ordinary commits use the workflow run number as their build
number, so test builds are never confused with releases.

## Steps

1. Make sure `main` is green in CI.
2. Add your changes under `## [Unreleased]` in [CHANGELOG.md](../CHANGELOG.md).
3. Bump, commit and tag:

   ```bash
   tool/bump_version.sh minor
   ```

   This sets `version: X.Y.Z+N` with N one higher, moves the Unreleased
   notes under `## [X.Y.Z] - today`, updates the compare links, commits
   "Release X.Y.Z" and creates the annotated tag `vX.Y.Z`.
4. Push the commit and the tag:

   ```bash
   git push --follow-tags
   ```

5. Watch the **Release** workflow. It refuses to run if the tag does not
   match `pubspec.yaml`, runs the tests, builds Android (universal and
   per-CPU APKs plus an App Bundle), Windows, macOS, Linux and an unsigned
   iOS archive, and publishes the release with `SHA256SUMS.txt` and the
   changelog section as notes.

### Releasing from the GitHub website

You can also release without pushing a tag: open **Actions → Release → Run
workflow**, pick the branch (usually `main`) and type the tag, e.g.
`v1.0.0`. If the tag does not exist yet, the workflow checks it against
`pubspec.yaml`, creates it on that branch in your name, then builds and
publishes. Running it for an existing tag rebuilds that release (for
example after adding signing secrets) and replaces its files.

A version with a suffix, such as `1.5.0-beta.1`, is published as a
pre-release.

## Android signing

Without secrets, release APKs are signed with the debug key: fine for
sideloading, not accepted by Google Play, and a later switch to a real key
means users must uninstall first. To sign with your own key:

1. Create a keystore once and keep it (and its passwords) safe; losing it
   means you can never update the app under the same id:

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

2. Add these repository secrets (Settings → Secrets and variables → Actions):

   | Secret | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | `base64 -w0 upload-keystore.jks` |
   | `ANDROID_KEYSTORE_PASSWORD` | the store password |
   | `ANDROID_KEY_ALIAS` | `upload` |
   | `ANDROID_KEY_PASSWORD` | the key password |

3. For local release builds, create `android/key.properties` (it is
   git-ignored):

   ```properties
   storeFile=app/upload-keystore.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```

## Apple platforms

The macOS build is unsigned and the iOS archive is an unsigned `.ipa`. To
ship through the App Store or notarise for macOS, sign with your Apple
Developer certificates in Xcode or add a signing step to the workflow.
