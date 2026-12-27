#!/usr/bin/env bash
# Builds the Android library (AAR) into addons/firebase_tester_feedback/bin.
# Needs JAVA_HOME (JDK 17), ANDROID_HOME and Godot's export templates. TEMPLATES overrides their folder.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${JAVA_HOME:?Set JAVA_HOME to a JDK 17}"
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK}"
VERSION="4.7.stable"
if [ "$(uname)" = Darwin ]; then
  DEFAULT="$HOME/Library/Application Support/Godot/export_templates/$VERSION"
else
  DEFAULT="$HOME/.local/share/godot/export_templates/$VERSION"
fi
ZIP="${TEMPLATES:-$DEFAULT}/android_source.zip"
[ -f "$ZIP" ] || { echo "Not found: $ZIP. Install the export templates for Godot $VERSION."; exit 1; }
OUT="$PWD/addons/firebase_tester_feedback/bin"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cp -R android_plugin/. "$WORK/"
# The Gradle wrapper and the Godot library come from Godot's own build template.
unzip -q "$ZIP" 'gradlew' 'gradle/*' 'libs/*' -d "$WORK"
chmod +x "$WORK/gradlew"
echo "sdk.dir=$ANDROID_HOME" > "$WORK/local.properties"
mkdir -p "$OUT"
for v in release debug; do
  case $v in release) task=assembleRelease ;; *) task=assembleDebug ;; esac
  (cd "$WORK" && ./gradlew --no-daemon -q ":firebasetesterfeedback:$task" -PgodotLib="$WORK/libs/$v/godot-lib.template_$v.aar")
  cp "$WORK/firebasetesterfeedback/build/outputs/aar/firebasetesterfeedback-$v.aar" "$OUT/FirebaseTesterFeedback.$v.aar"
done
ls -l "$OUT"
