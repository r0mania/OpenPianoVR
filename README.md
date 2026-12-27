# OpenPianoVR

**Open-source VR/MR piano learning for real hands and real pianos.**

OpenPianoVR combines PianoVision-style falling-note guidance, rhythm-game feedback and
osu!-style timing precision with real-time hand tracking and MIDI. It is designed to work
with **any physical piano or keyboard** (acoustic, digital, MIDI, or non-MIDI) and also
**without any physical instrument** via a virtual piano. MIDI is supported and recommended
for precision, but is never required.

> **Project status: Phase 0 complete (research + architecture); Phase 1 in progress.**
> The repository contains a tested core engine suite (including Phase 4 practice features
> in the core) and a desktop/headless vertical-slice prototype. Native hardware paths
> (OpenXR hand provider, Android MIDI plugin, calibration wizard, passthrough, real
> SoundFont audio) are specified but **not yet implemented or verified on any headset** — no
> Quest 3, PICO 4 or PICO 4 Ultra hardware was attached during this increment. See
> [docs/testing/hardware-test-log.md](docs/testing/hardware-test-log.md).

## What works today

| Area | Status | Where |
|---|---|---|
| Domain model: normalized 26-joint hands, finger labels (`RightHand + Finger3`), note detections with explicit confidence/status | Implemented, unit-tested | `src/core/domain/` |
| `PianoHandTrackingEngine`: provider polling, per-finger state for all 10 fingers, fingertip velocity/trajectory, direction/flexion, hand orientation, derived coverage confidence, missing-hand recovery | Implemented, unit-tested (native OpenXR provider still pending) | `src/core/hand/` |
| Piano calibration geometry: 25–88 keys, custom dimensions, world transform, profile save/load (JSON, versioned) | Implemented, unit-tested | `src/core/calibration/`, `src/core/domain/piano_profile.gd` |
| MIDI 1.0 byte-stream parser (running status, realtime in-stream, SysEx, 14-bit pitch bend) | Implemented, unit-tested | `src/core/midi/midi_parser.gd` |
| MIDI input engine (discovery, selection, connect/disconnect, hot-plug, auto-reconnect, sustain, CC, pitch bend, all-notes-off, panic) | Implemented against an abstract backend, unit-tested | `src/core/midi/midi_input_engine.gd`, `src/core/midi/midi_backend.gd` |
| Android MIDI backend adapter (GDScript side of the planned Kotlin `android.media.midi` plugin; pull-based bridge protocol, fake-bridge tested) | Implemented software-side, unit-tested; **Kotlin plugin + device tests pending** | `src/platform/android_midi_backend.gd` |
| Hand-contact recognition (Source A): proximity/velocity/dwell press criteria, hysteresis, chords, slide, occlusion grace with explicit uncertainty | Implemented, unit-tested | `src/core/contact/piano_contact_recognition_engine.gd` |
| Sensor fusion: MIDI authority, estimate→confirm correlation, finger attachment, two-source non-MIDI confirmation, dedupe | Implemented, unit-tested | `src/core/recognition/sensor_fusion_engine.gd` |
| Gameplay judge: timing windows, Free/Guidance fingering, combo, accuracy, provisional→confirmed upgrades | Implemented, unit-tested | `src/core/gameplay/` |
| Practice core: hand filter, section slicing, loop A/B with per-pass resets/stats, speed 0.25–2.0x preserving position, pause/resume, stateless metronome grid, finish rules | Implemented, unit-tested; wired into the prototype | `src/core/practice/`, `src/core/gameplay/musical_timeline.gd` |
| Simulation parity benchmark: 46-note score through MIDI, synthetic hand contact (clean/noisy/stress) and combined fusion; metrics F1@50 ms, timing, finger top-1, chords, extras | Implemented, deterministic regression check (**simulation only, not hardware validation**) | `tools/parity_benchmark.gd`, `docs/testing/SIMULATED_PARITY_BENCHMARK.md` |
| Placeholder piano synth (polyphonic wavetable, sustain pedal, audio pump) | Implemented, unit-tested (DSP only) | `src/core/audio/piano_synth.gd` |
| `AudioEngine` sound modes: Virtual (headset synth), Physical-muted (no headset duplication), Hybrid (RH physical main + LH accompaniment in headset); independent piano/accompaniment/click outputs, gains + F8/F9 mutes, scheduled loop-aware accompaniment, metronome clicks independent of mode/mutes | Implemented, unit-tested; wired into the prototype | `src/core/audio/audio_engine.gd` |
| Spatial prototype: world-locked `PianoWorldAnchor` → `PianoRoot` → keys, falling notes, hit zone; desktop preview + OpenXR entry | Implemented, scene smoke + scripted end-to-end self-test | `src/spatial/`, `src/app/`, `scenes/main.tscn` |
| Platform capability descriptors (Generic OpenXR, Meta Quest 3, PICO 4, PICO 4 Ultra) | Implemented as descriptors only | `src/platform/` |
| Research: hand tracking, CV, piano recognition, MIDI, audio, platforms, licensing | Complete (2026-12-26), sources cited | `docs/` |
| Native OpenXR hand-tracking provider, Android `android.media.midi` plugin, 3D hand visualisation, calibration wizard, practice UI/results screen, Score Studio, real SoundFont engine | **Not implemented yet** | See [docs/ROADMAP.md](docs/ROADMAP.md) |

## Quick start (desktop preview)

Requirements: **Godot 4.8-stable** (standard build, GDScript only), Linux/macOS/Windows.
No paid tools or services are required.

```bash
# Run the desktop preview
godot --path . --xr-mode off
# or simply `godot --path .` (if no OpenXR runtime is present Godot falls back to desktop)

# Run the unit tests (125 tests, dependency-free runner)
GODOT_BIN=/path/to/godot ./scripts/test.sh

# Scene smoke test + scripted end-to-end self-test (MIDI sim -> hand contact -> muted -> practice controls)
GODOT_BIN=/path/to/godot ./scripts/smoke.sh

# Simulation MIDI-vs-hand-contact parity benchmark (headless, deterministic; NOT hardware validation)
GODOT_BIN=/path/to/godot ./scripts/benchmark.sh
```

The project also has a `Makefile`: `make test`, `make smoke`, `make benchmark`,
`make verify`, `make lint` (needs optional `gdtoolkit==4.8.0`), `make docs-check`.

### Prototype controls (desktop)

| Input | Action |
|---|---|
| `Q 2 W 3 E R 5 T 6 Y 7 U I 9 O 0 P` | Upper octave C4–E5 |
| `Z S X D C V G B H N J M` | Lower octave C3–B3 |
| `Tab` | Toggle input mode: **MIDI simulation** (raw MIDI bytes → parser) / **Hand-contact simulation** (estimated fingertip trajectories → contact engine) |
| `F1` | Cycle sound mode: **Virtual** (headset synth) → **Physical** (headset piano muted, recognition continues) → **Hybrid** (physical piano plays the right-hand melody; headset plays the left-hand bass accompaniment). Metronome clicks remain audible in every mode as a practice cue. |
| `F2` | Toggle fingering mode: Free / Guidance |
| `F3` | Cycle practice hand: both → left only → right only (rebuilds and restarts the practice section; ignored in Hybrid mode, where the main part is fixed to the right hand) |
| `F8` / `F9` | Mute/unmute piano output / accompaniment output independently (shown in HUD) |
| `F4` | Toggle loop A/B over bars 1–2 (4.0–8.0 s at 120 BPM; pass counter shown; restarts) |
| `F5` | Restart the demo / current practice section |
| `F6` | Cycle speed live: 1.0 → 0.75 → 0.5 → 0.25 → 1.0 (song position preserved) |
| `F7` | Toggle metronome (120 BPM, 4/4, accented downbeats, aligned to loop start) |
| `Esc` | Quit |

The built-in demo is the opening of *Ode to Joy* (public domain), 24 notes (16 right-hand
melody + 8 left-hand bass), with fingerings, starting 4 s after launch. The keyboard
mapping covers C3–E5, so the whole demo can be played on QWERTY. In loop mode each pass is
judged fresh (notes reset, pass stats saved); the loop slice shows only its own notes.

## How the prototype works

```
QWERTY ──► synthetic MIDI bytes ──► MidiParser ──► MidiInputEngine ──┐
QWERTY ──► simulated fingertip ──► PianoContactRecognitionEngine ───┼─► SensorFusionEngine
(optional) Android MIDI backend (future) ──► MidiInputEngine ───────┘         │
                                                                              ▼
                                                         GameplayEngine / PianoSynth / Keyboard / HUD
```

- The piano lives under a world-locked `PianoWorldAnchor`; it is never parented to or
  moved by the camera. Keys and falling notes are positioned from the calibrated
  `PianoCalibrationEngine` layout in piano-local space.
- Hand-contact events are **always** `ESTIMATED`; only MIDI (or two independent
  non-MIDI sources) can produce `CONFIRMED` events. Tracking loss produces an explicit
  `UNCERTAIN` release rather than an invented key press.
- Muting the headset audio only stops synthesizer playback; recognition and gameplay
  keep running unchanged.

## Repository layout

```
src/core/          Pure GDScript engines (no scene-tree or vendor dependencies)
  domain/          OPVRTypes, NormalizedHand, HandFrame, NoteDetection, PianoProfile, KeyGeometry
  calibration/     PianoCalibrationEngine, ProfileStore
  hand/            PianoHandTrackingEngine, FingerTrackingState, HandTrackingProvider, NullHandTrackingProvider
  midi/            MidiParser, MidiInputEngine, MidiBackend, MidiMessage, packets/devices
  contact/         PianoContactRecognitionEngine
  recognition/     SensorFusionEngine
  gameplay/        MusicalTimeline, ScoreNote, GameplayEngine, JudgementRecord
  practice/        PracticeSession (clock/loop/speed/pause/hand filter/pass stats), Metronome
  audio/           PianoSynth (placeholder; production audio engine still to come)
src/spatial/       PianoWorldAnchor, PianoKeyboardView, FallingNotesView
src/platform/      PlatformCapabilities, PlatformProvider, Generic/Meta/PicoXRProvider, AndroidMidiBackend
src/app/           main.gd (prototype scene logic), demo_score.gd
scenes/main.tscn   Main scene (root node + script; built procedurally in _ready)
tests/             Dependency-free GDScript test runner + 13 suites (125 tests)
scripts/           test.sh, smoke.sh, benchmark.sh
tools/             check_docs.py (docs/compliance check), parity_benchmark.gd (simulation benchmark)
.forgejo/          Self-hostable CI workflow (Forgejo Actions)
docs/              Research, architecture, ADRs, interfaces, testing, agent reports
.forgejo/          Primary self-hostable CI (Forgejo Actions)
.github/           CI mirror for GitHub hosting (same checks)
```

## Documentation map

**Start here**

- [docs/PROJECT_CHARTER.md](docs/PROJECT_CHARTER.md) — mission, scope, priorities, governance
- [docs/PRODUCT_REQUIREMENTS.md](docs/PRODUCT_REQUIREMENTS.md) — functional requirements & priorities
- [docs/TECHNICAL_REQUIREMENTS.md](docs/TECHNICAL_REQUIREMENTS.md) — non-functional targets, conventions, scoring rules
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) — system architecture and module responsibilities
- [docs/ROADMAP.md](docs/ROADMAP.md) — phases 0–8 with gates and current status
- [docs/SPATIAL_DESIGN.md](docs/SPATIAL_DESIGN.md) — world-locking, reference spaces, acceptance tests
- [docs/RISK_REGISTER.md](docs/RISK_REGISTER.md) — risks, mitigations, triggers
- [docs/DEVELOPMENT_STANDARDS.md](docs/DEVELOPMENT_STANDARDS.md) — coding, testing, review, agent rules
- [docs/interfaces/CORE_CONTRACTS.md](docs/interfaces/CORE_CONTRACTS.md) — data contracts and event semantics
- [docs/adr/](docs/adr/) — architecture decision records

**Research (accessed 2026-12-26)**

- [PLATFORM_COMPATIBILITY_MATRIX.md](docs/PLATFORM_COMPATIBILITY_MATRIX.md) — Quest 3 / PICO 4 / PICO 4 Ultra, capability by capability
- [HAND_TRACKING_RESEARCH.md](docs/HAND_TRACKING_RESEARCH.md), [COMPUTER_VISION_RESEARCH.md](docs/COMPUTER_VISION_RESEARCH.md)
- [PIANO_RECOGNITION_RESEARCH.md](docs/PIANO_RECOGNITION_RESEARCH.md) — including the WACV 2019 paper and follow-ups
- [MIDI_RESEARCH.md](docs/MIDI_RESEARCH.md), [AUDIO_RESEARCH.md](docs/AUDIO_RESEARCH.md)
- [LICENSING_RESEARCH.md](docs/LICENSING_RESEARCH.md), [DEPENDENCIES.md](docs/DEPENDENCIES.md), [LICENSE_AUDIT.md](docs/LICENSE_AUDIT.md), [THIRD_PARTY_NOTICES.md](docs/THIRD_PARTY_NOTICES.md), [SOFTWARE_BILL_OF_MATERIALS.md](docs/SOFTWARE_BILL_OF_MATERIALS.md)

**Testing & reports**

- [docs/testing/TEST_STRATEGY.md](docs/testing/TEST_STRATEGY.md), [HARDWARE_TEST_PLAN.md](docs/testing/HARDWARE_TEST_PLAN.md), [hardware-test-log.md](docs/testing/hardware-test-log.md), [SIMULATED_PARITY_BENCHMARK.md](docs/testing/SIMULATED_PARITY_BENCHMARK.md)
- [docs/agent-reports/PHASE_0_REPORT.md](docs/agent-reports/PHASE_0_REPORT.md)

## Open-source and licensing

- Project source is licensed under **Apache-2.0** (see [LICENSE](LICENSE)).
- Every dependency is tracked with licence, redistribution/commercial-use rights and
  proprietary-dependency flags in [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md).
- **Important audit findings:** Godot OpenXR Vendors 5.2.1 is a *mixed-licence* addon
  (repo MIT; PICO/Khronos/Magic Leap/Android XR Apache-2.0; **Meta components carry the
  proprietary Oculus/Meta SDK licence**; no licence file for Lynx binaries). Audiveris is
  AGPL-3.0 and must stay a separate optional host-side tool. FluidSynth is LGPL-2.1 and
  requires dynamic linking plus notices/source offer. No SoundFont or sample pack is
  bundled yet. See [docs/LICENSE_AUDIT.md](docs/LICENSE_AUDIT.md) before distributing.
- No paid service, proprietary engine or paid API is required for core functionality.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [docs/DEVELOPMENT_STANDARDS.md](docs/DEVELOPMENT_STANDARDS.md).
Substantial changes require an ADR, tests, updated docs and a structured agent/PR report.
Hardware-related claims must state whether they were verified on a real device.

## Honest limitations of this increment

- No headset, hand-tracking runtime, MIDI keyboard or Android build environment was
  available. Everything hardware-related is **unverified on device**.
- The Android `android.media.midi` backend and native OpenXR hand-tracking provider are
  contracts and designs, not code, yet.
- The synth is a licensed-clean placeholder, not a realistic piano.
- No calibration wizard UI, score importer, fingering generator or 3D hand visuals yet.
- The scripted self-test verifies the app pipeline headlessly (MIDI sim, hand-contact sim,
  muted mode, fingering toggle, restart), not perceptual quality or VR comfort.
