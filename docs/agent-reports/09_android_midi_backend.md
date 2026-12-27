# Agent report — MIDI Engineer (Android backend GDScript adapter) — 2026-12-27

## What was investigated

- How to make progress on Phase 1 MIDI integration without an Android SDK, Gradle build or
  headset: define the plugin↔GDScript boundary, implement and test the GDScript transport
  adapter against a fake bridge, and keep all MIDI semantics in the tested core.
- Existing `MidiBackend` contract, `MidiInputEngine` poll/hot-plug/reconnect logic, and
  Android `android.media.midi` facts from `MIDI_RESEARCH.md` / `PLATFORM_COMPATIBILITY_MATRIX.md`.

## What was implemented

- **`AndroidMidiBackend`** (`src/platform/android_midi_backend.gd`, extends `MidiBackend`):
  - Resolves the planned Godot Android plugin singleton `"OpenPianoVRMidi"` lazily; accepts
    an injected bridge object for tests; `bind_bridge()` closes/clears and rebinds; missing
    bridge degrades gracefully (`ERR_UNAVAILABLE`, `"bridge_unavailable"`).
  - Pull-based bridge protocol (no MIDI parsing in the adapter): `getDevices()` /
    optional `refreshDevices()`, `openInput(device_id) -> String` (empty = OK) or `-> int`
    (0 = OK), `closeInput()`, optional `isInputOpen()`, `drainPackets() -> Array`,
    optional `getDiagnostics()`.
  - Tolerant device parsing (dictionary validation, id required, default name, transport
    strings for USB/BLE/virtual/desktop → `OPVRTypes.Transport`, ports/connected defaults,
    extra diagnostics); returns copies; caches refreshed list.
  - Open error preservation (`ERR_CANT_OPEN` + bridge text, or integer error code); switching
    devices closes the old input first; bridge-reported self-close (stream error) makes
    `is_device_open()` false so `MidiInputEngine` releases notes and reconnects after the
    cooldown.
  - Packet conversion for `PackedByteArray` or numeric `Array` bytes; drops malformed/empty
    packets; defaults missing `device_id` to the open device; preserves non-positive
    timestamps so the engine substitutes poll time.
- **Tests** (`tests/test_android_midi_backend.gd`, 6 tests, fake bridge): missing bridge
  degradation; device parsing/transports/defaults/malformed tolerance; open/close/error/
  switching/int-vs-string conventions/self-close detection; packet conversion and drain
  filtering; full `MidiInputEngine` integration (raw bytes → confirmed Note On/Off,
  backend self-close release + cooldown reconnect, hot-unplug release + replug reconnect);
  diagnostics passthrough and rebinding.
- **Docs**: `CORE_CONTRACTS.md` §9 Android adapter protocol; ADR-0007 addendum;
  ARCHITECTURE module/data-flow updates; ROADMAP Phase 1 split into GDScript adapter (done)
  and native Kotlin plugin/device validation (pending); README, TEST_STRATEGY,
  hardware-test-log, test counts (117 tests, 12 suites).

## Files changed

- Added: `src/platform/android_midi_backend.gd`, `tests/test_android_midi_backend.gd`,
  `docs/agent-reports/09_android_midi_backend.md`.
- Modified: `docs/interfaces/CORE_CONTRACTS.md`, `docs/adr/ADR-0007-midi-architecture.md`,
  `docs/ARCHITECTURE.md`, `docs/ROADMAP.md`, `README.md`, `docs/testing/TEST_STRATEGY.md`,
  `docs/testing/hardware-test-log.md`, `.forgejo/workflows/ci.yml`, `docs/adr/ADR-0011`,
  `docs/adr/ADR-0012` (counts).

## Tests performed

- `scripts/test.sh` → **117/117 passing** (~0.5 s), including 6 new Android backend tests.
- `scripts/smoke.sh` (scene smoke + end-to-end self-test) → PASS (unchanged).
- `scripts/benchmark.sh` (simulation parity benchmark) → PASS (0 extras, F1 1.000 all modes).
- `gdformat --check src tests` + `gdlint src tests` clean; `tools/check_docs.py` OK.

## Known limitations & unverified items

- **No Kotlin plugin, no Android build, no device test.** `OpenPianoVRMidi` does not exist
  yet; real Android behaviour (USB permission dialog, device hot-plug broadcast, BLE
  scan/pair/open via `MidiManager.openBluetoothDevice`, packet delivery threads, clock
  alignment between `System.nanoTime()/1000` and `Time.get_ticks_usec()`) is unverified.
- Bridge method names/return conventions are a design contract that the Kotlin plugin must
  implement exactly; if the native API needs async permission flows, the plugin should
  queue errors and return them from `openInput` (or expose a status method) — to be settled
  during the Android implementation.
- No latency/jitter measurements (USB/BLE) yet; no compatibility list yet.
- No Main integration (desktop prototype uses raw-byte simulation); Android wiring happens
  once the plugin exists.

## Dependencies introduced

- None (pure GDScript; no native plugin added).

## Recommended next steps

1. When an Android toolchain is available: create the Kotlin `GodotPlugin` singleton
   `OpenPianoVRMidi` implementing the bridge protocol, add the Gradle build, verify on
   Quest 3 / PICO 4 Ultra / PICO 4 (USB first, then BLE), record T5 results + latency.
2. Continue software-testable work: AudioEngine sound modes (virtual/physical-muted/hybrid
   with independent accompaniment/mute controls), Score Studio package + MIDI/MusicXML
   import, virtual-piano engine path.
