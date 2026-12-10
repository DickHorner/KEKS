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

Catalog lookup, unit hints, merchandise groups and store ordering are not
implemented by this UI slice. See [smart shopping design](smart-shopping.md).

The [reference data model](agrama-reference.md) records the
Agrama evidence and deliberate K.E.K.S. decisions. Firebase and sharing are not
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
manually requested, main-only alpha job re-signs the optimized ARM64 APK
using a persistent key and publishes it with user-facing release notes;
see [alpha release setup](alpha-releases.md). Automatic CI runs do not publish. Stable production distribution
is not configured.

The app uses the standalone material_ui package.
