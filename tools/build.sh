#!/bin/sh
# Deneme APK'sı ve Windows sürümü: build/Cliffworks-<sürüm>.apk ve .exe
# GODOT, ANDROID_HOME, JAVA_HOME ve GODOT_ANDROID_KEYSTORE_RELEASE_* ortamdan gelir.
set -e
cd "$(dirname "$0")/.."
V=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot); C=$(git rev-parse --short HEAD)
# Dosya adı, menü ve telefondaki sürüm aynı olmalı.
grep -q "^version/name=\"$V\"" export_presets.cfg || { echo "Sürüm farklı: project.godot $V, export_presets.cfg başka" >&2; exit 1; }
mkdir -p build
trap 'git checkout -q build_info.gd' EXIT
sed -i "s/COMMIT := .*/COMMIT := \"$C\"/" build_info.gd
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Android deneme" "build/Cliffworks-$V.apk"
"$GODOT" --headless --path . --export-release "Windows" "build/Cliffworks-$V.exe"
test -s "build/Cliffworks-$V.apk"
test -s "build/Cliffworks-$V.exe"
