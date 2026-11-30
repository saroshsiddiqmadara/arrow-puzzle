#!/bin/sh
# Release build from a neutral path.
#
# Dart bakes absolute source paths into libapp.so, so building inside
# /Users/<yourname>/... leaves your account name inside the shipped binary.
# This script builds in a copy under /tmp and copies the artifacts back.
set -e
SRC="$(cd "$(dirname "$0")/.." && pwd)"
WORK="${TMPDIR:-/tmp}/arrow-build"

rm -rf "$WORK"
mkdir -p "$WORK"
rsync -a --exclude build --exclude .dart_tool --exclude .git "$SRC"/ "$WORK"/

cd "$WORK"
flutter pub get
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
flutter build apk --release --obfuscate --split-debug-info=build/symbols

mkdir -p "$SRC/build/app/outputs/bundle/release" "$SRC/build/app/outputs/flutter-apk"
cp build/app/outputs/bundle/release/app-release.aab "$SRC/build/app/outputs/bundle/release/"
cp build/app/outputs/flutter-apk/app-release.apk "$SRC/build/app/outputs/flutter-apk/"
rm -rf "$SRC/build/symbols"
cp -R build/symbols "$SRC/build/symbols"
echo "done: $SRC/build/app/outputs"
