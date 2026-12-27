#!/usr/bin/env bash
# Runs the checks without a device. GODOT is the Godot 4.7 program.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --path . --import > /dev/null
"$GODOT" --headless --path . --script tests/firebase_tester_feedback_tests.gd
