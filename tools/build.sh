#!/bin/sh
# Deneme APK'sı ve Windows sürümü. GODOT, ANDROID_HOME, JAVA_HOME ve GODOT_ANDROID_KEYSTORE_RELEASE_* ortamdan gelir.
set -e
cd "$(dirname "$0")/.."
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); C=$(git rev-parse --short HEAD)
mkdir -p build
trap 'git checkout -q build_info.gd' EXIT
sed -i "s/COMMIT := .*/COMMIT := \"$C\"/" build_info.gd
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Android deneme" "build/cliffworks-$V-$C.apk"
"$GODOT" --headless --path . --export-release "Windows" "build/Cliffworks-$V-$C.exe"
