# ADR-0011: GDScript-first core with a dependency-free headless test runner

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect
- **Related:** `DEVELOPMENT_STANDARDS.md`, `tests/`, ADR-0001

## Context

The core engines (calibration, MIDI parsing, contact recognition, fusion, gameplay, synth)
must be developed and validated without target headsets, without paid tooling and without
introducing a heavy test framework dependency. Godot 4.8 is the engine. A choice is needed
between GDScript-first logic with lightweight tests, C#/.NET, C++ GDExtension, or an
external test addon (e.g. GUT).

## Decision

1. Implement all core engines in **typed GDScript** as `RefCounted` classes with no
   scene-tree dependencies, explicit timestamps and deterministic outputs. Keep them small
   and allocation-conscious.
2. Use a **dependency-free test runner** (`tests/run_tests.gd`, `tests/support/test_case.gd`)
   discovered via `res://tests/test_*.gd`, runnable with
   `godot --headless --xr-mode off --path . --import` then
   `godot --headless --xr-mode off --path . --script res://tests/run_tests.gd`.
   `--xr-mode off` avoids a headless OpenXR loader shutdown hang when no runtime exists.
3. Provide fakes in tests (`tests/helpers/mock_midi_backend.gd`, synthetic hands in
   piano-local space, deterministic timelines). No network/hardware/GUI needed in unit tests.
4. Use **GDExtension/C++ or Kotlin/Java** only where a measured capability requires it
   (Android MIDI plugin, camera bridge, possibly audio/CV acceleration). Core contracts stay
   in GDScript and are not bypassed.
5. Add a scripted end-to-end self-test (`-- --selftest` user arg) inside the app for
   headless CI verification of the real scene pipeline (MIDI sim, hand-contact sim, muted
   mode, fingering toggle, restart). Formatting/lint via `gdtoolkit` are optional developer
   tools (not runtime dependencies).

## Consequences

- Fast feedback: 111 unit tests run in ~0.45 s on the development host; the full suite plus
  import takes a few seconds; no external test addon licence/maintenance risk.
- GDScript dynamic typing pitfalls are mitigated by typed signatures and tests; type
  inference limits (e.g. cannot infer from `Dictionary.get`) require explicit annotations.
- Performance of GDScript for audio synthesis and per-frame contact checks is adequate for
  the prototype; if profiling shows cost on ARM64, hot DSP/CV can move to native code
  behind unchanged contracts.
- The test runner is intentionally minimal (no mocking framework, no parameterized tests);
  structure tests as methods on `TestCase` subclasses.

## Alternatives considered

- **GUT/GdUnit (external Godot test addons):** extra dependency, version coupling and
  licence audit for little benefit at this scale; can be revisited if needs grow.
- **C#/.NET (Godot Mono):** heavier Android export, runtime dependency and build tooling;
  no measured performance need yet.
- **C++ core from day one:** slows iteration and increases build complexity without
  evidence that GDScript is insufficient.

## References

- `tests/run_tests.gd`, `tests/support/test_case.gd`, `scripts/test.sh`, `scripts/smoke.sh`
- `docs/DEVELOPMENT_STANDARDS.md` §4
