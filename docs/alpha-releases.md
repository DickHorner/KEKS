# Alpha releases and Obtainium

The existing Flutter workflow publishes an ARM64 GitHub prerelease after
all tests, analysis, debug build, optimized build and size checks pass
on main. Pull requests cannot publish. The alpha job is disabled until
a public certificate fingerprint is configured. No extra Flutter build
or runtime dependency is needed: Android SDK apksigner replaces the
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

After setup and merge of this workflow, select Actions > Flutter >
Run workflow, branch main, to publish the first alpha without making
another commit, if one has not already been published. Later successful
main pushes publish automatically.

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

## Versioning and publication

The pubspec semantic version is the base. The existing Flutter
workflow's monotonically increasing run number N is both the Android
versionCode and the alpha suffix (e.g. 0.1.0-alpha.31). Release tags are
v<versionName>. Reruns keep the same number. Do not reset the workflow
numbering or change this scheme without maintaining increasing
versionCodes. The serialized publishing job skips older commits and
already superseded alpha numbers. Prereleases are not marked as latest
stable. Published releases are never overwritten by the workflow.
If a failed release upload leaves a draft, inspect it and remove only
the incomplete draft before retrying; do not replace published APKs.

Only the trusted main job receives signing secrets and write permission.
The ordinary CI artifacts remain debug-signed test builds and must not
be used as update sources. The PR signing smoke test uses a newly
generated disposable key, never the private release key. Production
distribution and Play Store signing are separate decisions.
