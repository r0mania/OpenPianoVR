#!/usr/bin/env bash
# Simulation-based MIDI vs hand-contact parity benchmark (headless, deterministic).
# This is a software regression/benchmark harness, NOT hardware validation.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
if ! command -v "$GODOT_BIN" >/dev/null 2>&1 && [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found. Set GODOT_BIN=/path/to/godot." >&2
  exit 127
fi
"$GODOT_BIN" --headless --xr-mode off --path . --import >/dev/null 2>&1 || true
"$GODOT_BIN" --headless --xr-mode off --path . --script res://tools/parity_benchmark.gd -- --check "$@"
