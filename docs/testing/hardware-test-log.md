# Hardware Test Log — OpenPianoVR

| Field | Value |
|---|---|
| Status | No hardware tests executed yet |
| Date opened | 2026-12-26 |
| Procedure | `docs/testing/HARDWARE_TEST_PLAN.md` |
| Evidence rule | A row changes from "Not yet verified" only with a real-device run; record device, OS build, app build, procedure, actual result, logs and issues. |

## 1. Device verification summary

| Device | OS / firmware | App build (commit / preset) | T1 Boot/OpenXR | T2 Spatial | T3 Hand tracking | T4 Calibration | T5 MIDI USB | T5 MIDI BLE | T6 No-MIDI vs MIDI | T7 Audio | T8 Camera/Passthrough | T9 Soak | Overall |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Meta Quest 3 | Not recorded | None built | Not yet verified (no hardware attached) | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | **Not yet verified** |
| PICO 4 | Not recorded | None built | Not yet verified (no hardware attached) | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified (no documented app camera API) | Not yet verified | **Not yet verified** |
| PICO 4 Ultra | Not recorded | None built | Not yet verified (no hardware attached) | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | Not yet verified | **Not yet verified** |

Legend: **PASS** = criteria met with recorded evidence; **FAIL** = criteria not met;
**PARTIAL** = some scenarios pass, limitations recorded; **BLOCKED** = could not run;
**Not yet verified** = no real-device evidence.

## 2. Desktop / headless verification (not hardware)

These are **not** device results; they are recorded for traceability of what has been
verified in the development environment (WSL2 Linux, x86_64, no headset/XR runtime/MIDI
keyboard attached, Godot 4.8-stable official Linux binary).

| Date | Check | Command | Result |
|---|---|---|---|
| 2026-12-26 | Unit tests (99 at that snapshot) | `GODOT_BIN=... ./scripts/test.sh` | PASS — `TOTAL 99 PASS 99 FAIL 0` (~0.45 s) |
| 2026-12-26 | GDScript format | `gdformat --check src tests` (gdtoolkit 4.8.0) | PASS — 43 files unchanged |
| 2026-12-26 | GDScript lint | `gdlint src tests` | PASS — no problems |
| 2026-12-26 | Scene smoke (30 frames, headless, desktop preview) | `godot --headless --xr-mode off --path . --quit-after 30` | PASS — exits 0; desktop preview message (harmless AudioStreamGenerator leak warning at forced `--quit-after`) |
| 2026-12-26 | End-to-end self-test | `godot --headless --xr-mode off --path . -- --selftest` | PASS — MIDI 6 perfect confirmed; hand contact 3 provisional hits; muted 5 hits with synth inactive; toggle/restart verified |
| 2026-12-27 | Unit tests (125) incl. practice core, contact guards, Android MIDI adapter, AudioEngine | `GODOT_BIN=... ./scripts/test.sh` | PASS — `TOTAL 125 PASS 125 FAIL 0` (~1.0 s); new `test_practice.gd` (9), `test_contact_engine.gd` guards (16 total), `test_android_midi_backend.gd` (6, fake bridge), `test_audio_engine.gd` (8: virtual/physical/hybrid modes, accompaniment schedule/mute, gains/mutes, click independence, clamping) |
| 2026-12-27 | End-to-end self-test + practice/sound-mode controls | `GODOT_BIN=... ./scripts/smoke.sh` | PASS — existing phases unchanged; F7 metronome, F4 loop (12 notes in 4.0–8.0 s), F3 hand filter (left 4 / right 8 / both), loop off (24 notes), F6 speed cycle 0.75x → 1.0x; HYBRID judges RH 16 notes + LH 8 accompaniment notes without piano synthesis, leaving HYBRID restores 24 notes/stops accompaniment, F8/F9 mutes toggle; muted/AudioEngine phases verified |
| 2026-12-27 | Simulation parity benchmark (L2b, **not hardware**) — first run | `GODOT_BIN=... ./scripts/benchmark.sh` | PASS (thresholds) — 46-note score, 5 modes: F1 1.000 (MIDI/clean/noisy/combined); stress (117 ms blackout beyond grace) F1 0.948 with 5 extras in hand-only (found defects → ADR-0014) |
| 2026-12-27 | Simulation parity benchmark (L2b, **not hardware**) — after ADR-0014 | `GODOT_BIN=... ./scripts/benchmark.sh` | PASS — all 5 modes: 46/46 hits, 0 extras, F1 1.000, chords 6/6; combined finger 46/46; hand-only bias −12.1/−13.9 ms, MAE 13.0/15.5 ms, P95 33.0/33.3 ms (synthetic). See `SIMULATED_PARITY_BENCHMARK.md` |
| 2026-12-26 | OpenXR runtime | host has no XR runtime | Not available on dev host (expected) |

## 3. Device test entries

_No entries yet. Append a section per session using the template in
`HARDWARE_TEST_PLAN.md` §3. Do not record camera frames, raw microphone audio or personal
data in logs._

## 4. Known device issues to check first

| Issue | Devices | Action |
|---|---|---|
| OpenXR loader crash report #525 (SIGSEGV in PICO runtime, reported with plugin 5.1.0 / Godot 4.6.3–4.7.2) | PICO 4 Ultra | Re-test on Godot 4.8 + Vendors 5.2.1 + current firmware; try disabling eye-tracked foveation; log result. |
| Godot Android audio driver OpenSL ES (~46 ms queued output) | All | Measure key→sound latency; evaluate native audio path if above target. |
| PICO 4 has no documented app camera API | PICO 4 | Do not expect camera-based visual key detection; validate hand/audio paths only. |
| USB MIDI host capability/power undocumented on headsets | All | Test direct and powered hub; record keyboards needing external power. |
