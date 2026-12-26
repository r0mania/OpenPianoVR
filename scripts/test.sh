#!/usr/bin/env bash
# Runs the dependency-free GDScript test suite headlessly.
# Requires Godot 4.8+ (set GODOT_BIN if it is not on PATH).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found. Set GODOT_BIN=/path/to/godot." >&2
  exit 127
fi
# Refresh the global class cache so `class_name` scripts resolve in --script mode.
"$GODOT_BIN" --headless --xr-mode off --path . --import >/dev/null 2>&1 || true
# --xr-mode off: no OpenXR runtime exists on CI/headless hosts; without it the
# failing loader keeps the process alive after quit().
"$GODOT_BIN" --headless --xr-mode off --path . --script res://tests/run_tests.gd
