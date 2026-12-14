#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Shared local and CI preflight. Use the repository-pinned Flutter SDK.
set -x
python3 -B -m unittest discover -s tools
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
