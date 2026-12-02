# Android bootstrap

The initial screen supports adding and checking off items in memory only.
No persistence, Firebase, or sharing is implemented.

The Android platform scaffold is not committed yet because the development
environment has no Flutter SDK. Generate it using Flutter 3.32.8 (the pinned bootstrap SDK):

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

The project owns `test/widget_test.dart` so scaffold generation does not introduce a counter-app test. The SDK is pinned to the Flutter Material API used by this bootstrap; upgrading the SDK requires a deliberate compatibility review.
