# Android bootstrap

The initial screen supports adding and checking off items in memory only.
No persistence, Firebase, or sharing is implemented.

The Android platform scaffold is not committed yet because the development
environment has no Flutter SDK. Generate it using Flutter 3.50.1:

```sh
flutter create --platforms=android --org com.github.dickhorner --project-name keks --no-pub .
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The CI workflow runs the same commands and uploads a debug APK on success.
The generated platform files and dependency lockfile should be reviewed and
committed in a follow-up before treating the bootstrap as complete.

The project owns `test/widget_test.dart` so scaffold generation does not introduce a counter-app test. Use the standalone material_ui package. Pin the verified current stable SDK for reproducibility.
