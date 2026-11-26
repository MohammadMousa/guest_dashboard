#!/usr/bin/env bash
# Builds the dashboard into build/web. Always build with this script:
# --no-web-resources-cdn keeps the drawing engine inside the app instead of loading it from Google.
set -euo pipefail
cd "$(dirname "$0")/.."
flutter pub get
flutter build web --release --no-web-resources-cdn "$@"
