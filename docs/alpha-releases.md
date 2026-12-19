# Alpha releases and Obtainium

The Flutter workflow selects checks by changed paths on pull requests:
Python tests for catalog and tools, the shared Python/Flutter preflight
(`bash tools/check_flutter.sh`) for Dart and bundled runtime catalog
assets, full APK checks for native Android, dependency and build
workflow changes. Documentation-only changes do not build APKs.
Targeted Android emulator workflows retain their own path filters.
Manual dispatch runs the full checks and builds. Merging to main does
not trigger another build. Automatic PR runs never publish releases. An ARM64 alpha
prerelease requires a maintainer-triggered workflow_dispatch on main with
nonempty user-facing release notes. The alpha job also requires the public
certificate fingerprint and a successful Firebase-configured build in the
same run. Without valid Firebase client configuration, alpha publication fails.
No extra Flutter build or runtime dependency is needed: Android SDK apksigner replaces the
temporary debug signature of the optimized APK and verifies the result,
including package ID, architecture, version and certificate.

## One-time maintainer setup

Use JDK 17+ and an authenticated GitHub CLI (gh auth login). Generate a
private PKCS12 signing keystore on your own machine, outside the repo.
Use a strong password; do not share the password or keystore in a chat,
commit, issue, artifact or release. Back up the keystore and password
securely offline. The same key is required for subsequent APK updates.

Windows PowerShell:

~~~powershell
$dir = Join-Path $HOME ".keks-signing"
New-Item -ItemType Directory -Force $dir | Out-Null
$key = Join-Path $dir "keks-alpha.p12"
$cert = Join-Path $dir "keks-alpha.der"
if (Test-Path $key) { throw "Keystore already exists. Reuse it; do not generate a replacement." }
keytool -genkeypair -storetype PKCS12 -keystore $key -alias keks -keyalg RSA -keysize 3072 -validity 10000 -dname "CN=KEKS"
if ($LASTEXITCODE -ne 0) { throw "Key generation failed." }
keytool -exportcert -storetype PKCS12 -keystore $key -alias keks -file $cert
if ($LASTEXITCODE -ne 0) { throw "Certificate export failed." }
[Convert]::ToBase64String([IO.File]::ReadAllBytes($key)) | gh secret set KEKS_ALPHA_KEYSTORE_BASE64 --repo DickHorner/KEKS
if ($LASTEXITCODE -ne 0) { throw "Keystore upload failed." }
gh secret set KEKS_ALPHA_KEYSTORE_PASSWORD --repo DickHorner/KEKS
if ($LASTEXITCODE -ne 0) { throw "Password upload failed." }
$fingerprint = (Get-FileHash $cert -Algorithm SHA256).Hash.ToLowerInvariant()
gh variable set KEKS_ALPHA_CERT_SHA256 --repo DickHorner/KEKS --body $fingerprint
~~~

When gh asks for the password secret, enter the same keystore password.
PKCS12 uses the same password for the key and keystore. The SHA-256
fingerprint is public and deliberately stored as an Actions variable;
it prevents an accidental key replacement from publishing incompatible
updates. Create that variable only after both secrets are set. If setup
is interrupted, reuse the existing keystore and continue from the
certificate export step instead of generating another key.

Alternatively configure the two secrets and the fingerprint variable
in Settings > Secrets and variables > Actions. The key must have alias
keks. No personal access token is stored for the workflow; the publishing
job uses its scoped GITHUB_TOKEN.

For Firestore, add a repository Actions secret `KEKS_FIREBASE_CONFIG`
containing the complete Android `google-services.json` (public client
metadata, never a service-account key). Every published alpha is built with
this configuration and the existing parser test checks it before packaging.
Keep the Firebase project unchanged once shared lists exist. Private lists
remain local; normal PR and manual CI-only builds do not receive the config.
See [the Firebase setup and acceptance guide](firestore-live-test.md).

## Publish a user-facing alpha

When a tested change (including a meaningful reliability or security fix)
is ready for users, open Actions > Flutter > Run workflow and choose
branch main. Enter a concise description of the user-visible changes
since the last published alpha in the `release_notes` field, then run
the workflow. The same run builds, tests, signs and publishes the APK
with those notes and the source commit. An empty field runs CI only;
whitespace-only notes are rejected before signing. Neither a merge nor
a successful automatic build publishes an update. Do not publish an
alpha solely for CI, documentation or emulator-only development.

CLI equivalent (from an authenticated maintainer account):

~~~sh
gh workflow run flutter.yml --repo DickHorner/KEKS --ref main \
  -f 'release_notes=<describe the actual changes since the last alpha>'
~~~

Replace the placeholder with actual release notes. No manual signing,
tag creation or Obtainium configuration change is needed.

## Install / update

In Obtainium, add https://github.com/DickHorner/KEKS as a GitHub source.
Enable inclusion of prereleases, leave Verify Latest Tag disabled, and
optionally filter APK filenames with ^keks-arm64\.apk$. Do not include
draft releases. The sole APK asset is keks-arm64.apk.

The app ID remains com.github.dickhorner.keks. An APK installed from
earlier CI artifacts is signed with a different temporary debug key.
Android will not update it in place with the new alpha key. Uninstalling
would delete local shopping lists; do not uninstall if you need that
data without first arranging a backup. Once installed from the signed
alpha channel, future alphas with the same certificate update in place.

## Local shopping trip data

Schema v6 records the last successfully selected list by UUID and adds local
shopping trips. A partial unique index allows one open trip per list. The
shopping view displays that list's current pending items and excludes items with
a recorded trip outcome. The outcome stores the item details at the time of the
decision. Buying an item updates its planning status and records the outcome in
one transaction. Undo removes the newest decision and restores its purchase
status and previous confirmation when that confirmation still belongs to the
trip. Completing a trip stamps it once and leaves unpurchased items pending.
Existing purchased items keep their original history without retrospective trip
dates. These are K.E.K.S. decisions.

## Real-device acceptance for local shopping trips

Use a previously installed signed alpha and update it in Obtainium. Record the
build, commit and phone model in [issue #23](https://github.com/DickHorner/KEKS/issues/23).

1. Confirm the drawer shows **K.E.K.S.** and its mascot. Check the listing in
   Obtainium separately and record any difference after the normal update.
2. Open a second list, close the app, and reopen it. The selected list, its
   previous purchases and entered item details should survive. After a phone
   restart, reopen the app and confirm the same selection.
3. In airplane mode, open **Jetzt einkaufen**, choose a list, and mark items
   **Gekauft**, **Nicht gefunden** and **Ausverkauft**. Undo the latest result
   and confirm the restored row still has its amount and note.
4. Force-stop and reopen the app while offline. Resume the same list and verify
   the outcomes already recorded. Finish the trip and check its dated history.
5. Start another trip on that list. Check that the unpurchased items are back,
   the purchased ones stay checked in the planner, and the previous trip's
   recorded outcomes remain intact.

## Versioning and publication

The pubspec semantic version is the base. The existing Flutter
workflow's monotonically increasing run number N is both the Android
versionCode and the alpha suffix (e.g. 0.1.0-alpha.31). Release tags are
v<versionName>. CI-only runs consume numbers, so gaps between published
alpha suffixes are expected and safe. Reruns keep the same number. Do not reset the workflow
numbering or change this scheme without maintaining increasing
versionCodes. The serialized publishing job skips older commits and
already superseded alpha numbers. Prereleases are not marked as latest
stable. Published releases are never overwritten by the workflow.
If a failed release upload leaves a draft, inspect it and remove only
the incomplete draft before retrying; do not replace published APKs.

Only the explicitly requested alpha job on main receives signing secrets
and write permission.
The ordinary CI artifacts remain debug-signed test builds and must not
be used as update sources. The PR signing smoke test uses a newly
generated disposable key, never the private release key. Production
distribution and Play Store signing are separate decisions.
