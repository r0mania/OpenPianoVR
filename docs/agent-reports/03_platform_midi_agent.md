# Agent report — XR Platform Engineer + MIDI Engineer — 2026-12-26

## What was investigated

- Meta Quest 3, PICO 4 and PICO 4 Ultra independently: Android base, OpenXR runtime/conformance,
  Godot 4.8 + Vendors 5.2.1 loader support, hand tracking/extensions/frequency, camera access
  APIs, passthrough, depth, spatial anchors, USB host, USB/BLE MIDI, microphone, audio output,
  permissions, export requirements.
- MIDI: Android `android.media.midi` (USB, BLE, virtual), BLE MIDI spec, USB host/power/hub
  considerations, Godot's lack of Android MIDI input, Godot Android plugin design, MIDI protocol
  requirements, latency/jitter measurement plan, compatibility list template.

## What was implemented

- `docs/PLATFORM_COMPATIBILITY_MATRIX.md` (333 lines, 74 sources) with the required five status
  labels, evidence tags and per-device independence.
- `docs/MIDI_RESEARCH.md` (288 lines, 41 sources) covering Android MIDI APIs, BLE MIDI, USB-OTG
  reality, plugin protocol, `MidiInputEngine` contract, parser/panic rules and benchmark plan.
- No application code (research role); findings informed ADR-0001/0007 and `src/platform/`.

## Files changed

- `docs/PLATFORM_COMPATIBILITY_MATRIX.md`, `docs/MIDI_RESEARCH.md`.

## Tests performed / passed / failed

- Documentation-only; checked local Vendors 5.2.1 addon (`CHANGES.md`, `plugin.gdextension`,
  `LICENSE*`). No device tests executed.

## Known limitations & unverified items

- Every app-level cell is **Not yet verified (no hardware attached)**.
- Open questions: `android.software.midi`, USB host mode and BLE MIDI actually enabled on Horizon
  OS/PICO OS; USB-C power limits; first-party latency/jitter numbers; Godot 4.8 + Vendors 5.2.1
  runtime launch on all three devices.
- PICO 4 Ultra crash report #525 (plugin 5.1.0, Godot 4.6.3/4.7.2) remains open; must be retested.
- Godot 4.8 Android XR docs still mention Compatibility renderer while Vendors 5.2.0 recommends
  Mobile for 4.7+; must verify on device.
- Camera APIs (Quest PCA, PICO 4 Ultra `XR_PICO_camera_image`) have no Godot wrapper path.

## Dependencies introduced

- None shipped. Planned: Godot Android plugin library (MIT), Kotlin (Apache-2.0), Android SDK
  build tools (proprietary build tools, not redistributed). Vendors 5.2.1 per-vendor licensing
  flagged (Meta proprietary SDK; Lynx unknown → exclude).

## Recommended next steps

1. Build Kotlin `android.media.midi` Godot plugin + `AndroidMidiBackend`; validate USB MIDI first
   on Quest 3, then PICO 4 Ultra/PICO 4; then BLE; measure latency/jitter; publish compatibility
   list with power/hub guidance.
2. Run T1 boot tests (including PICO 4 Ultra crash check) with separate vendor export presets.
3. Prototype hand tracking provider on device and confirm `Hand_Tracking_HighFrequency`/FMM
   trade-offs before tuning contact thresholds.
