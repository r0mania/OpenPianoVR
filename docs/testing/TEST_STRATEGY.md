# Test Strategy — OpenPianoVR

| Field | Value |
|---|---|
| Status | Active baseline |
| Date | 2026-12-26 |
| Automated suites | 125 unit tests (13 files) + scene smoke + scripted end-to-end self-test |
| Hardware status | **Not yet verified (no hardware attached)** |

## 1. Verification levels

| Level | What | Command | Runs where | Status |
|---|---|---|---|---|
| L0 Static | Godot import/parse, `gdformat --check`, `gdlint`, docs/licence completeness | `make lint docs-check` + `godot --import` | Local + CI | Passing locally (`gdtoolkit 4.8.0`) |
| L1 Unit | Pure GDScript engines via dependency-free runner | `./scripts/test.sh` / `make test` | Headless Linux (no XR runtime) | **125/125 passing** |
| L2 App simulation | Scene boots 30 frames headless; scripted end-to-end flow (`-- --selftest`) incl. practice controls | `./scripts/smoke.sh` / `make smoke` | Headless Linux | **Passing** |
| L2b Simulation benchmark | 46-note score through MIDI, synthetic hand contact (clean/noisy/stress) and combined fusion; metrics + threshold check | `./scripts/benchmark.sh` / `make benchmark` | Headless Linux | **Passing** (simulation only; see `SIMULATED_PARITY_BENCHMARK.md`) |
| L3 Hardware | Real headset/keyboard/audio tests per `HARDWARE_TEST_PLAN.md` | Manual procedures | Quest 3 / PICO 4 / PICO 4 Ultra + MIDI keyboards | **Not executed** |

CI (`.forgejo/workflows/ci.yml`) runs L0–L2b on every push/PR using the official Godot
4.8-stable binary; no paid service required.

## 2. How the test runner works

- `tests/run_tests.gd` extends `SceneTree`, discovers `res://tests/test_*.gd`, runs every
  method starting with `test_` in alphabetical order, prints per-test assertion counts and
  exits non-zero on failures.
- `tests/support/test_case.gd` provides `assert_true/false`, `assert_eq/ne` (deep compare
  for arrays/dicts), `assert_almost_eq`, `assert_lt/lte/gt/gte`, `assert_null/not_null`,
  `assert_has/not_has`, `fail`.
- `OPVR_TEST_FILTER=<substr>` runs a subset during development.
- Note: `scripts/test.sh` refreshes the class cache with `--import` and passes
  `--xr-mode off`. Without `--xr-mode off`, the OpenXR loader's failure to find a runtime on
  a headless host keeps the process alive after `quit()`. On real XR hardware the game runs
  with XR enabled normally.
- `tests/helpers/mock_midi_backend.gd` simulates devices, hot-plug/unplug, open failures,
  raw packet injection; `tests/test_contact_engine.gd` synthesises piano-local fingertips.

## 3. Suite map (125 tests)

| Suite | Tests | Covers |
|---|---|---|
| `test_hand_domain.gd` | 7 | finger numbering/labels, OpenXR 26-joint helper mapping, fingertip validity, flexion, deep copy, HandFrame accessors, MIDI freq/key colors |
| `test_hand_tracking_engine.gd` | 8 | 10-finger state init, null/fake provider polling, all ten fingers ingested, smoothed fingertip velocity + gap/clamp handling, bounded chronological trajectories, flexion/direction/hand orientation, missing-hand recovery isolation, provider vs derived coverage confidence, reset |
| `test_calibration.gd` | 9 | 88/76/61/49/25-key profiles, layout contiguity, black-key geometry/offsets, hit testing (black/white/gap/outside), transform roundtrip, validation failures, JSON roundtrip, profile store lifecycle |
| `test_android_midi_backend.gd` | 6 | fake bridge protocol: missing bridge graceful degradation; device parsing/transports/defaults/malformed entries; open/close/error text/int conventions/switching/self-close detection; packet conversion (PackedByteArray/Array[int]) + drain filtering; MidiInputEngine integration (confirmed notes, backend self-close + cooldown reconnect, hot-unplug + replug); diagnostics + rebinding |
| `test_midi_parser.gd` | 12 | Note On/Off, velocity-0 release, running status + split packets, realtime interleaving order, SysEx + realtime, SysEx/running-status reset, interrupted SysEx, system common, 14-bit pitch bend, 1-data-byte messages, malformed recovery, reset |
| `test_midi_engine.gd` | 10 | discovery/select/connect, note on/off + timestamps + device filtering, running status + sustain + pitch bend + CC121/123/120, retrigger ordering, explicit disconnect + no auto reconnect, hot-unplug + replug reconnect, failed-open cooldown, device switching + parser reset, multi-channel raw bytes |
| `test_contact_engine.gd` | 16 | hover/proximity never triggers, press/hold/release + hysteresis, slow dwell press, black vs white zone selection, chords (both hands), occlusion hold/resume, grace expiry → UNCERTAIN, return-away release, long gap, low confidence, slide, chatter, unconfigured/untracked/outside inputs/reset; tracking-loss re-press guard (hold until lift, re-arm on other key/exit), sticky key lock at black-key edges (+3 tests) |
| `test_sensor_fusion.gd` | 15 | MIDI authority, hand-only estimated, hand→MIDI supersede + finger inherit, MIDI→hand FINGER_ASSIGNED, attach window, attach to finger-less non-MIDI confirmed, stale estimate absorption, 2-source non-MIDI confirmation, low/uncertain confidence, uncertain baseline + 2 qualified sources, self-confirm capping, policy disable, fresh onset after window, uncertain release + monotonic ids, invalid passthrough/reset |
| `test_gameplay.gd` | 14 | timing boundaries, misses at boundary once-only, extra notes + nearest pending, free fingering, guidance correct/wrong/unknown, provisional upgrade in place, accept_estimated off / uncertain ignored, FINGER_ASSIGNED updates, combo order, missed note not revived, no finger on miss, mode switch recomputation, window clamping, reset/setup |
| `test_practice.gd` | 9 | metronome grid/accents/ranges/origin/clamping; timeline filter_by_hand and slice boundaries (no source mutation, renumbered ids); session option validation; speed/pause/resume/offset clock; finish rules (tail, pending notes, empty section, once-only signal); loop wrap beats/pass stats/gameplay reset/multi-wrap; hand-filtered practice + fingering switching; speed+loop+metronome toggles and restart |
| `test_piano_synth.gd` | 8 | silence, bounded audio + stereo, pitch autocorrelation (A4/A5), natural decay, note-off release/free, sustain pedal key-up behaviour, velocity 0/invalid notes, polyphony cap/no clipping/wavetable wrap |
| `test_audio_engine.gd` | 8 | virtual mode player notes + UNCERTAIN/INVALID filtering; physical mode cancels voices and never synthesizes; hybrid schedules accompaniment, skips player notes, loop restart; restart skip/backwards time/empty timelines; accompaniment mute advances without bursts; independent piano/accompaniment/master gains + piano mute; metronome click independent of mode/mutes; mode switching, panic and mix clamping |
| `test_platform.gd` | 3 | Meta/Quest 3 descriptor, PICO 4 vs PICO 4 Ultra never inferred (camera/depth differ), generic OpenXR conservatism, status vocabulary, `app_verified_on_device=false` |

## 4. Requirements → tests traceability (selected)

| Requirement | Automated evidence | Hardware evidence |
|---|---|---|
| CAL-02/03/06, ADR-0006 | `test_calibration.gd` (all) | Pending |
| CAL-05 | `test_profile_store_lifecycle` | Pending |
| MIDI-01..06 (protocol/state) | `test_midi_parser.gd`, `test_midi_engine.gd` | Pending (Android plugin + devices) |
| MIDI Android adapter (bridge protocol, hot-plug, reconnect) | `test_android_midi_backend.gd` (fake bridge) | Pending (Kotlin plugin + devices) |
| HAND-01/02 (data model) | `test_hand_domain.gd` | Pending (native provider) |
| HAND-04/05, REC-01/02 | `test_contact_engine.gd`, self-test hand phase | Pending (device accuracy) |
| REC-03/04/05 | `test_sensor_fusion.gd`, self-test MIDI+hand phases | Pending (real source timing) |
| GAME-01/02/03/07/08, FING-02/03/04 | `test_gameplay.gd`, self-test scoring checks | Playtest pending |
| GAME-04 (practice core: loop, speed, metronome, hand practice) | `test_practice.gd` (9 tests), self-test practice-control checks (F3/F4/F6/F7) | UI/device playtest pending |
| AUD-01/02/03/04 (sound modes, independent outputs/mutes, recognition independence) | `test_audio_engine.gd` (8 tests), self-test muted/HYBRID/F8/F9 checks | Pending (device audio, latency, real playback engine) |
| AUD-02/AUD-04 (mute independence) | self-test muted phase (`synth_active=false`, hits continue) | Pending (device audio) |
| SPA-01/02/03 (invariants) | code-enforced anchor invariants; scene smoke | Pending (10-step spatial test) |
| SYS-01/05 (honest descriptors) | `test_platform.gd` | Pending |
| SYS-03 (licences) | `tools/check_docs.py` + docs review | Pre-release audit |

## 5. Scripted end-to-end self-test (L2)

`godot --headless --xr-mode off --path . -- --selftest` runs the real `Main` scene with a
song clock starting at 3.7 s and executes 20 scheduled steps:

1. **MIDI-simulation phase (4.0–5.5 s):** QWERTY-like key presses generate raw MIDI bytes
   through `MidiParser → MidiInputEngine → SensorFusionEngine → GameplayEngine → PianoSynth`.
   Checks at 5.8 s: 6 judged notes, 6 confirmed hits, 6 PERFECT, 0 misses, 0 extras, combo 6,
   synth active.
2. **Hand-contact phase (6.0–6.5 s):** switches to simulated fingertip trajectories through
   `PianoContactRecognitionEngine → SensorFusionEngine → GameplayEngine`. Checks at 6.9 s:
   3 estimated hand hits, 3 provisional records, 0 misses.
3. **Muted phase (7.0 s):** switches to physical-piano (muted) mode, continues hand-contact
   play. Checks at 7.15 s: 5 total hand hits, synth inactive.
4. **Finish (7.35 s):** checks no misses; toggles fingering to GUIDANCE; restarts; verifies
   judgements cleared, all notes pending, fingering mode preserved; then exercises practice
   controls: metronome toggle (F7), loop A/B (F4 → 12 notes in 4.0–8.0 s), practice hand
   cycle (F3: left → 4 notes, right → 8 notes, both), loop off (24 notes), speed cycle
   (F6: 0.75x → back to 1.0x), metronome off; then sound modes: HYBRID judges 16
   right-hand notes with 8 left-hand accompaniment notes and no piano synthesis, leaving
   HYBRID restores 24 notes and stops accompaniment, F8/F9 piano/accompaniment mutes toggle
   independently. Prints `[SELFTEST] PASS`.

This caught a real bug during development (control keys R/P/G colliding with the two-row
piano key mapping → F4 restarted the song); controls moved to F1/F2/F5 and the case is now
covered by the self-test.

## 5.1 Simulation parity benchmark (L2b)

`tools/parity_benchmark.gd` (run via `scripts/benchmark.sh --check`) drives the real MIDI,
contact, fusion and gameplay engines with a deterministic 46-note score (scale, fast
passage, chords + bass, repeated notes, black-key passage) in five modes: MIDI-only, clean
hand contact, noisy hand contact (jitter/drops/67 ms blackout within grace), stress hand
contact (jitter/drops/117 ms blackout beyond grace) and MIDI + hand through one fusion.
It computes onset F1@±50 ms, precision/recall, timing bias/MAE/P95, finger top-1, chord
exactness and extras/100 notes, and fails on regression thresholds. Full methodology,
results and limitations are in `SIMULATED_PARITY_BENCHMARK.md`. The first run uncovered
hand-only re-press and black-key-edge defects; both were fixed under ADR-0014 (contact
recovery guards) and are now covered by unit tests and the stress profile. **It is not
hardware validation and does not satisfy the Phase 2 parity gates.**

## 6. What is NOT tested automatically

- Real OpenXR runtime/hand tracking, vendor loader boot, camera/passthrough, spatial
  stability/comfort, audio output/input latency, Android MIDI plugin, BLE pairing, power
  behaviour, thermal/soak performance, real piano acoustic accuracy, OMR/fingering UI,
  perception/readability of VR UI.
- Perceptual audio quality of the placeholder synth (no listening test on hardware).

## 7. Adding tests & benchmarks

- Add a `tests/test_<area>.gd` extending `TestCase`; deterministic, no hardware/network.
- Cover happy path + edge/uncertainty cases; regression test for every bug.
- Keep unit suites fast (< 2 s total). Use explicit timestamps and synthetic inputs.
- Accuracy/latency benchmarks follow the protocol in `HARDWARE_TEST_PLAN.md` and
  `PIANO_RECOGNITION_RESEARCH.md`; raw results + procedure go to `hardware-test-log.md` and
  summary tables in `docs/agent-reports/`.
