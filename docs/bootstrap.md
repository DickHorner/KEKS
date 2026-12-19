# Android bootstrap

The app supports creating and switching between local SQLite shopping lists,
adding and checking off items, clearing completed items into history, and
reusing them from input suggestions, including their editable quantities
and optional units. The text-first shopping screen follows the system's German
or English locale (including Material controls), places pending items before
completed items, and keeps item entry at the bottom of the screen. History
suggestions are text rows, available when the entry field is focused or has
a prefix; their previous amounts are retained. The original default list title
is localized for display, without rewriting stored or user-defined titles.
The theme uses a muted green accent in light and dark mode. No product icons,
image tiles or bottom navigation are used.

Offline catalog lookup, unit hints and merchandise grouping are implemented
(PR #18). Local shopping sessions and outcomes are implemented (PR #24).
Shopping-first catalog relevance and physical shopping grouping
([#35](https://github.com/DickHorner/KEKS/issues/35)) and per-list assortment
profiles ([#33](https://github.com/DickHorner/KEKS/issues/33)) are implemented
in PR #50. General preserves the old default; the other profiles use
their own area order in planner and shopping mode. Profile-appropriate
manual area selection remains [#51](https://github.com/DickHorner/KEKS/issues/51).
See [smart shopping design and acceptance evidence](smart-shopping.md).

The [reference data model](agrama-reference.md) records the
Agrama evidence and deliberate K.E.K.S. decisions. Firebase sharing foundations (PR #30) are shared between the
debug/emulator entry point and the configurable Android app. The usual
build without an explicit project configuration remains local-only.
Production acceptance remains open in #21; see
[shared-list emulator](shared-list-emulator.md) and
[cloud setup and live-test plan](firestore-live-test.md).

Use Flutter 3.50.1 and JDK 21 for Android builds. Android Lint in the
pinned toolchain calls the Java 21 List.removeLast API when analyzing
FlutterFire release plugins; keep the lint checks enabled. The app's
Java/Kotlin compilation target remains 17. The Android scaffold and application dependency
lockfile are versioned. From a clean checkout run:

```sh
bash tools/check_flutter.sh
flutter build apk --debug --no-pub
```

The preflight runs the Python tool suite, locked pub resolution, Flutter
analysis and the full Flutter test suite, stopping at the first failure.
Flutter CI runs the same script for Dart and bundled runtime catalog
changes; Python-only changes retain the lightweight path. Native APK
checks also verify that the versioned scaffold and lockfile did not
change. SDK/pub and Gradle dependency caches are enabled; Gradle cache
keys include the lockfile and the workflow for each build graph.
Superseded PR runs are canceled per workflow and PR; manual release
runs retain their separate publication gate.
Flutter manages ignored local build files, including its Gradle wrapper
bootstrap files. Do not regenerate the project in routine CI.
The generated template uses debug signing for test artifacts. The separate
manually requested, main-only alpha job re-signs the optimized ARM64 APK
using a persistent key and publishes it with user-facing release notes;
see [alpha release setup](alpha-releases.md). Automatic CI runs do not publish. Stable production distribution
is not configured.

### CI dependency repositories

All three Android CI workflows install the same
`.github/gradle/flutter-plugin-resolution.init.gradle` and use the Gradle
cache. Before settings evaluation, Flutter's pinned included Gradle
build receives [Google's Maven Central mirror](https://docs.cloud.google.com/docs/buildpacks/java#google-cloud-hosted-maven-central-mirror)
for the entire plugin dependency graph, followed by the Plugin Portal
for portal-only markers. Canonical Central repository declarations in
the included build and KEKS settings, buildscript and project
repositories are redirected to the same mirror, including non-Kotlin
transitive dependencies such as JetBrains annotations. Google Maven
and the actual Flutter engine repository keep their own URLs. The
two canonical Central hostnames are not independent mirrors; see
[Sonatype's shared-egress guidance](https://central.sonatype.org/faq/429-shared-egress/).
KEKS's Android CI project repositories exclude the `io.flutter` group
unless their URL is Flutter's own SDK-configured `download.flutter.io`
repository, including repositories registered by plugin subprojects.
This avoids querying Central for engine artifacts it does not host.
No SDK version, lockfile, Flutter SDK file or local developer
configuration is changed. The real debug, ARM64 release, x86_64 release
and shared-emulator builds remain the verification gate; outages at
the actual artifact source can still fail a build.

### Android restart check

The Android 13 emulator verifies three force-stop cold launches, Back
to the launcher and OS task removal from Recents. The latter uses
`am stack remove <task-id>` (Android 13 delegates it to
ActivityTaskManager.removeTask), with the exact app task identified from
recent-task headers. The check requires the task to disappear before
relaunch and still requires the last selected list after every path.
It tests the app lifecycle, not Launcher3's coordinate-sensitive
swipe animation; launcher gesture UX remains a real-device check.

The app uses the standalone material_ui package.
