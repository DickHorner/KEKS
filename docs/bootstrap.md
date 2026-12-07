# Android bootstrap

The app supports creating and switching between local SQLite shopping lists,
adding and checking off items, clearing completed items into history, and
reusing them from input suggestions, including their editable quantities
and optional units. The [reference data model](agrama-reference.md) records the
Agrama evidence and deliberate KEKS decisions. Firebase and sharing are not
implemented.

Use Flutter 3.50.1 and JDK 17. The Android scaffold and application dependency
lockfile are versioned. From a clean checkout run:

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```

The CI workflow runs the same commands, verifies that the versioned Android
scaffold and lockfile did not change, and uploads a debug APK on success.
Flutter manages ignored local build files, including its Gradle wrapper
bootstrap files. Do not regenerate the project in routine CI.
The generated template uses debug signing for test artifacts. The separate
main-only alpha job re-signs the optimized ARM64 APK using a persistent key;
see [alpha release setup](alpha-releases.md). Stable production distribution
is not configured.

The app uses the standalone material_ui package.
