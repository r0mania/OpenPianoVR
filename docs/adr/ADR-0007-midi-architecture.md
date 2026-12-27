# ADR-0007: MIDI architecture — raw-byte backends, GDScript parser/engine, Android plugin

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / MIDI Engineer
- **Related:** `MIDI_RESEARCH.md`, ADR-0004, `PLATFORM_COMPATIBILITY_MATRIX.md`

## Context

Direct MIDI from the headset is mandatory: USB MIDI (including 5-pin DIN via USB MIDI
interfaces) and Bluetooth LE MIDI, with device selection, hot-plug, sustain, pitch bend and
low latency. Godot 4.8 has no Android MIDI input, so Android requires a custom plugin around
`android.media.midi` (API 23+), which covers USB and BLE transports on modern Android. The
core parser/engine must be testable without hardware.

## Decision

1. **Transport abstraction:** `MidiBackend` lists/opens/closes devices and supplies
   `MidiRawPacket { timestamp_us, bytes, device_id }`. Backends never parse MIDI.
2. **Pure GDScript parser and engine:** `MidiParser` incrementally decodes raw bytes
   (running status, realtime interleaved anywhere, SysEx up to 16 KB, system common reset,
   14-bit pitch bend, malformed input recovery). `MidiInputEngine` owns one active device,
   hot-plug diffing, auto-reconnect (500 ms cooldown), state (active notes per
   channel+note, sustain per channel, pitch bend, CCs), release-all on disconnect/CC120/
   CC123, retrigger handling, and emits `CONFIRMED` `NoteDetection` events plus raw/CC/
   sustain/pitch-bend signals.
3. **Android backend:** implement `AndroidMidiBackend` in GDScript over a Godot Android
   plugin (Kotlin, `GodotPlugin` v2) using `android.media.midi`. Plugin protocol: emit
   device list changes and raw input bytes with monotonic receipt timestamps (from
   `MidiReceiver.onSend` or equivalent) to GDScript; expose open/close with USB permission
   and BLE scan/open flows. USB and BLE devices are distinguished in
   `MidiDeviceDescriptor.transport`.
4. **Desktop simulation:** `Main` injects QWERTY-generated raw MIDI bytes through
   `MidiInputEngine.ingest_raw_bytes()`, ensuring the real parser/engine/fusion path is
   exercised on desktop and in self-tests. A desktop OS MIDI backend can be added later.
5. **Fusion integration:** MIDI events enter `SensorFusionEngine`, which treats them as
   authoritative and correlates hand estimates for finger assignment.
6. **UX:** app recommends MIDI when a keyboard-like device is detected, but never blocks or
   degrades non-MIDI play. BLE latency/jitter is measured separately from USB and disclosed.
7. **Verification:** plugin/backend are not implemented in this increment; Phase 1 exit gate
   requires real-device USB + BLE tests and a compatibility list.

## Addendum (2026-12-27)

The GDScript side of the Android transport is now implemented as `AndroidMidiBackend`
(`src/platform/android_midi_backend.gd`) against a pull-based bridge protocol
(`getDevices`/`refreshDevices`, `openInput`, `closeInput`, `isInputOpen`, `drainPackets`,
optional `getDiagnostics`) resolving the planned engine singleton `"OpenPianoVRMidi"`.
It is unit-tested with a fake bridge (device parsing/transports, error paths, packet
conversion, engine integration with hot-unplug and cooldown reconnect, diagnostics,
rebinding) and does no MIDI parsing itself. Still pending: the Kotlin `GodotPlugin` wrapping
`android.media.midi` (USB permission flow, BLE scan/pair/open), the Android build, and all
on-device verification.

## Consequences

- All instrument semantics are covered by 22 parser + engine unit tests with a mock
  backend (hot-plug, reconnect, switching, sustain, retrigger, CC panic).
- Android plugin adds a Gradle/Kotlin build step and runtime permissions; failure or absence
  degrades gracefully (non-MIDI play remains).
- Timestamp quality depends on the plugin capturing receipt time promptly; OS/plugin
  buffering must be measured on device.

## Alternatives considered

- **Native C++ GDExtension with JNI:** more build complexity; Kotlin GodotPlugin is the
  documented Godot Android extension mechanism.
- **Parse MIDI in Kotlin:** splits instrument semantics across languages, harder to test
  and reuse; rejected.
- **Companion phone app forwarding MIDI over network:** extra device/latency and violates
  direct-connection requirement; rejected.

## References

- Android `android.media.midi`: https://developer.android.com/reference/android/media/midi/package-summary
- MIDI Association BLE MIDI specification; `docs/MIDI_RESEARCH.md`
- `src/core/midi/*`, `tests/test_midi_parser.gd`, `tests/test_midi_engine.gd`
