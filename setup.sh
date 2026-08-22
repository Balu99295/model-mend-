#!/usr/bin/env bash
# ModelMend — one-command local setup.
#
# This sandbox has no Flutter SDK, so this repo ships as `lib/` + `test/` +
# `pubspec.yaml` only (no android/, ios/, etc). Run this script on your own
# machine (with Flutter installed) to turn it into a buildable project.
#
# Usage:
#   ./setup.sh [target_dir]     # default target_dir: ../modelmend_app
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="${1:-$SRC_DIR/../modelmend_app}"

if ! command -v flutter >/dev/null 2>&1; then
  echo "error: 'flutter' not found on PATH. Install Flutter first: https://docs.flutter.dev/get-started/install" >&2
  exit 1
fi

echo "==> Creating Flutter project scaffolding at: $TARGET_DIR"
flutter create --org com.modelmend --project-name modelmend "$TARGET_DIR"

echo "==> Copying pubspec.yaml, lib/, test/"
cp "$SRC_DIR/pubspec.yaml" "$TARGET_DIR/pubspec.yaml"
rm -rf "$TARGET_DIR/lib" "$TARGET_DIR/test"
cp -r "$SRC_DIR/lib" "$TARGET_DIR/lib"
cp -r "$SRC_DIR/test" "$TARGET_DIR/test"

cd "$TARGET_DIR"
echo "==> flutter pub get"
flutter pub get

echo "==> flutter analyze (non-fatal — review any warnings before the demo)"
flutter analyze || true

echo "==> flutter test"
flutter test || true

cat <<EOF

Done. Project ready at: $TARGET_DIR

Next steps:
  cd "$TARGET_DIR"
  flutter run                 # run on a connected device/emulator
  flutter build apk --release # produce the hackathon-deliverable APK
EOF
