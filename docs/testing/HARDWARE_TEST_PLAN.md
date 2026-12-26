# Hardware Test Plan — OpenPianoVR

| Field | Value |
|---|---|
| Status | Active procedure; **no device tests executed yet** |
| Date | 2026-12-26 |
| Applies to | Meta Quest 3, PICO 4, PICO 4 Ultra (each independently) |
| Results go to | `docs/testing/hardware-test-log.md` |

> Rule: never mark a feature as passing on a device because it builds successfully or
> because an API/class exists. Record device, OS/SDK/firmware, build id/commit, Godot and
> plugin versions, procedure, actual result, logs and known issues. Anything not run is
> **Not yet verified (no hardware attached)**.

## 1. Preconditions per test session

- [ ] Headset charged / powered; controller-free hand tracking enabled in system settings.
- [ ] OS/firmware version, device model and serial recorded; developer mode enabled.
- [ ] Build installed is traceable: commit hash, export preset/vendor loader, Godot 4.8
      version, Godot OpenXR Vendors version (if bundled), build timestamp.
- [ ] Test piano/keyboard(s) available (at least 88-key and 61-key; USB-MIDI + BLE-MIDI if
      applicable), powered USB-C hub, USB-C OTG adapter.
- [ ] Room lighting variants (normal + dim) and a second person/recording device for MR
      capture and latency reference (acoustic/MIDI ground truth) as needed.
- [ ] Log capture enabled (`adb logcat` or Godot remote logs); do not log camera frames or
      raw microphone audio.

## 2. Test suites

### T1 — Boot, OpenXR loaders, rendering baseline (each device)

1. Install vendor-specific ARM64 build (Meta preset for Quest 3; PICO preset for PICO 4 and
   PICO 4 Ultra). Launch.
2. Confirm OpenXR session starts, stereo rendering, tracking origin at floor (LOCAL_FLOOR
   requested; note fallback if emulated), 72 Hz minimum maintained for 5 min idle.
3. On PICO 4 Ultra specifically: check for crash report #525 (SIGSEGV in PICO runtime); test
   with eye-tracked foveation disabled if crash occurs. Record result.
4. Record startup time, GPU/frame timing stats, thermal state, any warnings/errors.

Pass: app launches to main scene, piano visible in front of player at calibrated height,
no crash, stable frame timing ≥ 72 Hz idle.

### T2 — Spatial stability acceptance (each device)

Execute steps 1–10 of `SPATIAL_DESIGN.md` §9 with an 88-key profile placed in front of the
tester. Record per step: alignment (video/screenshot), observed drift/jump/clipping, any
near-plane artifacts, comfort notes. Add a 30 s head-motion loop and recentring event.

Pass: criteria in `SPATIAL_DESIGN.md` §9 met; piano transform unchanged by head motion;
falling notes remain aligned; recentring preserves or safely recovers calibration.

### T3 — Hand tracking provider (each device)

1. Verify native hand tracking starts (OpenXR `XR_EXT_hand_tracking`; vendor extensions per
   device: Quest FB aim/capsules/mesh, PICO 60 Hz flag).
2. Both hands tracked; all 26 joints per hand valid; fingertip jitter/accuracy measured
   against a reference plane (ruler/calibration target or MIDI benchmark rig) at playing
   distance; record lighting variants, fast passages, chords, finger/hand crossing, partial
   and complete occlusion, leaving/re-entering volume, different hand sizes.
3. Record: valid-tip frame rate, tracking-loss events and recovery time, spurious presses,
   latency estimate, fast-motion mode on/off trade-off (Quest), confidence derivation data.

Pass: both hands/all fingers with usable stability at the keybed; no invented confirmed
events during loss; recovery without retrigger; metrics recorded.

### T4 — Physical keyboard calibration (each device)

1. Run calibration wizard for 88-key, 61-key, 25-key (and a custom profile if wizard allows).
2. Save profile, restart app, verify profile reloads and transforms restore.
3. Measure alignment error: overlay probe points vs real keys; calibration RMSE target ≤ 3 mm
   (provisional); note key-boundary classification.
4. Verify falling notes land on the correct real keys across low/mid/high range.

Pass: alignment error within target (or documented), profiles persist, all sizes supported.

### T5 — MIDI USB and BLE (each device; plugin required)

1. Connect class-compliant USB-MIDI keyboard (direct, then via powered hub). Grant USB
   permission. Verify discovery, selection, Note On/Off, velocity, sustain, pitch bend, CC.
2. Hot-unplug while holding notes → no stuck notes; replug → auto-reconnect.
3. Switch devices; verify parser state reset.
4. Repeat with BLE MIDI keyboard (scan/pair/open); measure latency and jitter.
5. Measure MIDI event → gameplay state latency: reference via acoustic/optical or MIDI
   loopback; report P50/P95 for USB and BLE separately.
6. Record keyboards tested (make/model/firmware) in a compatibility list; note failures
   (power, proprietary drivers, pairing).

Pass: USB and BLE (or documented restricted status) work; hot-plug and panic behaviour
clean; latency measured and disclosed.

### T6 — No-MIDI recognition vs MIDI ground truth (each device; plugin + provider)

Follow the benchmark protocol in `PIANO_RECOGNITION_RESEARCH.md` (metrics defined in
`TECHNICAL_REQUIREMENTS.md` §5):

- ≥ 12 participants (beginner/intermediate/advanced) if available; otherwise at least 2
  pilot operators and clearly label pilot data.
- Counterbalanced MIDI (reference) and non-MIDI blocks; scales/arpeggios, Hanon-like
  patterns, 2–4 note chords, two pieces with held notes/pedal; calibration split vs
  held-out evaluation.
- Metrics: onset F1@50 ms, timing bias/MAE/P95, offset F1@100 ms, chord exact, finger top-1,
  false activations/100 notes, glass-to-state latency, tracking-loss recovery, calibration
  RMSE, fingertip depth error.

Pass: ratified gates met, or limitations documented and no equivalence claim made.

### T7 — Audio (each device)

1. Mode 1 (virtual piano): verify sound output, no dropouts, polyphony/chords; measure
   key→sound latency with loopback/recording (target ≤ 40 ms provisional).
2. Mode 2 (physical muted): confirm no headset note playback while recognition/scoring/
   visuals continue.
3. Mode 3 (hybrid, when implemented): accompaniment independent volume/mute.
4. Audio input recognition (when implemented): permission prompt, sample integrity, AEC/AGC/
   NS effects, CPU/battery impact.

Pass: modes behave as specified; latency measured; mute leaves recognition unaffected.

### T8 — Camera/passthrough and environments (each device, when implemented)

1. Mode A passthrough: keyboard overlay alignment with real keys, latency/ghosting, comfort,
   battery/thermal impact.
2. Mode C hybrid: passthrough windows/selective passthrough fallbacks; verify spatial
   stability unchanged.
3. Camera API prototype (Quest 3 PCA; PICO 4 Ultra `XR_PICO_camera_image`; PICO 4 expected
   unavailable): permission prompts, resolution/fps, latency, CPU/GPU load, no frame
   persistence/logging.

Pass: environment works with documented fallbacks; no spatial regression.

### T9 — Stability, performance and soak (each device)

- 30-minute continuous play (mixed MIDI/non-MIDI) with logging: no crash, stuck notes,
  memory growth or thermal throttling below target frame rate; battery drain noted.

## 3. Result recording template

Copy into `hardware-test-log.md` for each suite/session:

```
### [Suite ID] — [Device] — [Date] — [Result: PASS / FAIL / PARTIAL / BLOCKED]
- Device / OS build / firmware:
- App build: commit / preset / Godot / OpenXR Vendors version:
- Tester / environment:
- Procedure & inputs (keyboard models, profiles):
- Expected vs actual:
- Measurements (latency ms P50/P95, FPS, error mm, F1, etc.):
- Logs / artifacts (paths or issue links; no camera/audio content):
- Issues / limitations / follow-ups:
- Verification label: Verified on device / Not yet verified
```

## 4. Current status

All suites T1–T9: **Not yet verified (no hardware attached)** on Quest 3, PICO 4 and
PICO 4 Ultra. L0–L2 desktop/headless verification is documented in `TEST_STRATEGY.md`.
