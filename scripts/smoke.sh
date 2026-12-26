#!/usr/bin/env bash
# Headless scene smoke test + end-to-end scripted self-test.
# Requires Godot 4.8+ (set GODOT_BIN if it is not on PATH).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found. Set GODOT_BIN=/path/to/godot." >&2
  exit 127
fi
"$GODOT_BIN" --headless --xr-mode off --path . --import >/dev/null 2>&1 || true
echo "== scene smoke (30 frames) =="
"$GODOT_BIN" --headless --xr-mode off --path . --quit-after 30
echo "== end-to-end self-test (MIDI -> hand contact -> muted) =="
"$GODOT_BIN" --headless --xr-mode off --path . -- --selftest
