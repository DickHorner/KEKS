# Android bootstrap

The initial screen supports adding and checking off items in one local SQLite
shopping list. The [reference data model](agrama-reference.md) records the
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
The generated template uses debug signing; production release signing is not
configured.

The app uses the standalone material_ui package.
