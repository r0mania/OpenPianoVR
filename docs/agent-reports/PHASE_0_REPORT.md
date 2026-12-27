# Phase 0 Report — Research, Architecture and First Vertical-Slice Groundwork

| Field | Value |
|---|---|
| Date | 2026-12-26 |
| Prepared by | Principal Architect / Technical Lead (reviewing four research agents + implementation) |
| Status | Phase 0 **complete**; Phase 1 groundwork delivered (desktop/headless), hardware slice **not yet verified** |
| Repository state | 3+ commits on `main`; 99 unit tests, scene smoke and scripted self-test passing; lint/format clean |
| Snapshot note | This report is a dated snapshot (2026-12-26). Later increments (e.g. `PianoHandTrackingEngine`, practice core) are recorded in separate reports; see README/ROADMAP for current counts. |

## 1. Executive summary

Phase 0 deliverables are complete: six research reports, platform compatibility matrix,
licence audit + dependency register + notices + SBoM, charter, requirements, architecture,
spatial design, risk register, roadmap, 12 ADRs, interface contracts and testing plans.
In addition, the first Phase 1 groundwork was implemented as a small, verified increment:
pure-GDScript core engines (calibration, MIDI, hand-contact recognition, sensor fusion,
gameplay, placeholder audio) plus a world-locked spatial prototype scene with a desktop
preview and an end-to-end headless self-test.

**The single most important constraint:** no target headset, XR runtime, Android build
toolchain or MIDI keyboard was available. Everything hardware-related is vendor-documented
only and labelled **Not yet verified (no hardware attached)**. No hardware compatibility is
claimed.

## 2. What was investigated (per role)

| Role | Deliverables | Top findings |
|---|---|---|
| Hand Tracking Research Engineer + Computer Vision Engineer | `HAND_TRACKING_RESEARCH.md`, `COMPUTER_VISION_RESEARCH.md` | `XR_EXT_hand_tracking` gives 26 joints, validity/tracked bits, radius, optional velocity — **no scalar confidence**, no contact semantics. Godot 4.8 exposes hand tracking via `XRNode3D` + skeleton + `XRHandModifier3D`; Vendors 5.2.1 wraps Meta aim/mesh/capsules + PICO flags but **no camera-image API**. Camera access: Quest 3 Passthrough Camera API (Horizon OS v74+, Camera2) and PICO 4 Ultra `XR_PICO_camera_image` (OS 5.15.0+) require custom Android/native plugins; PICO 4 has no documented app camera API. Only published headset hand accuracy found is Quest 2 (1.1 cm fingertip error, 45 ms delay); Quest 3/PICO 4 Ultra accuracy unverified. Quest Fast Motion Mode trades jitter for speed — risky for precision key contact. |
| Piano Recognition Engineer + Music Theory/Fingering Engineer | `PIANO_RECOGNITION_RESEARCH.md` | Primary paper verified: Lee et al., *Observing Pianist Accuracy and Form with Computer Vision*, WACV 2019 (DOI 10.1109/WACV.2019.00165): 85.69% one-hand / 75.37% two-hand pressed-key frame accuracy; >90% fingering on real pieces with known keys; no official code/dataset/licence found. No public headset hand-contact benchmark exists. Audio transcription models are offline-strong but not real-time on-device; visual key models work in fixed top-down settings, not headset passthrough. Fingering MVP should be an ergonomic cost/DP optimiser (Parncutt-style) with datasets (PIG/ThumbSet/MAESTRO) restricted to non-commercial use. Audiveris is AGPL-3.0 Java desktop-only → optional separate host-side tool. Proposed provisional bench gates (onset F1@50 ms ≥0.95, P95 ≤40 ms, calibration RMSE ≤3 mm, etc.). |
| XR Platform Engineer + MIDI Engineer | `PLATFORM_COMPATIBILITY_MATRIX.md`, `MIDI_RESEARCH.md` | Quest 3 runs Android 14 (Horizon OS v76+), OpenXR 1.1 conformant; PICO 4 Ultra OpenXR 1.1 conformant (OS 5.12+), PICO 4 via Khronos loader since OS 5.9. Vendors presets for Meta and PICO each bundle Khronos loader. Android `android.media.midi` (API 23) covers USB, BLE and virtual MIDI with monotonic ns timestamps; Godot 4.8 has **no Android MIDI input** → Godot Android plugin (Kotlin) recommended. MIDI on headsets is unverified: Quest 3 USB MIDI has only third-party positive reports; PICO 4/4 Ultra have no evidence. PICO 4 Ultra crash report #525 (plugin 5.1.0, Godot 4.6–4.7) must be re-tested on 4.8 + 5.2.1. BLE MIDI latency unknown. |
| Audio/DSP Engineer + Open Source Compliance Engineer | `AUDIO_RESEARCH.md`, `LICENSING_RESEARCH.md`, `DEPENDENCIES.md`, `LICENSE_AUDIT.md`, `THIRD_PARTY_NOTICES.md`, `SOFTWARE_BILL_OF_MATERIALS.md` | Godot 4.8 Android audio uses OpenSL ES (44.1 kHz, 1024×2 buffers ≈ 46 ms queued output; `output_latency` ignored; capture lacks unprocessed config). Recommended playback: TinySoundFont (MIT) via GDExtension or audited sampler; optional FluidSynth 2.6.4 (LGPL-2.1, dynamic only); SoundFonts verified: FluidR3_GM (MIT), MuseScore_General (MIT), Salamander (CC-BY 3.0), Upright Piano KW (CC0); excluded Sonatina, FreePats GM; GeneralUser GS/Iowa flagged. Vendors 5.2.1 addon is **mixed-licence**: Meta components carry proprietary Oculus/Meta SDK licence (`meta/LICENSE-SDK`), Lynx has no licence file, repo root MIT file missing in staged addon. Audiveris AGPL → separate host process only. |

## 3. Architecture and decisions

- **ADR-0001** Godot 4.8 + OpenXR + Vendors 5.2.1; one export preset per vendor.
- **ADR-0002** Apache-2.0 project licence; open-source dependency policy; AGPL/LGPL/proprietary isolation rules.
- **ADR-0003** 26-joint normalized hand model, piano-local recognition space, provider abstraction, derived confidence.
- **ADR-0004** Detection status model + sensor fusion (MIDI authority, estimates emitted immediately, 2-source non-MIDI confirmation, finger attach, event correlation).
- **ADR-0005** World-locked anchor, LOCAL_FLOOR reference space, interface separation.
- **ADR-0006** Calibration model, coordinate system, schema-versioned profiles.
- **ADR-0007** MIDI raw-byte backend + GDScript parser/engine + Android plugin plan.
- **ADR-0008** Placeholder synth now; audited SoundFont/sampler engine later (decision deferred to measurements).
- **ADR-0009** MusicXML + MIDI + `.opvr`; Audiveris as separate host process.
- **ADR-0010** Gameplay windows/weights/fingering scoring/provisional upgrade rules.
- **ADR-0011** GDScript-first core + dependency-free headless test runner.
- **ADR-0012** Verification levels L0–L3, Forgejo CI, hardware evidence labels.

System architecture is in `ARCHITECTURE.md`; contracts in `interfaces/CORE_CONTRACTS.md`.

## 4. What was implemented (Phase 1 groundwork)

- **Core engines (pure GDScript):**
  - `OPVRTypes`, `NormalizedHand`, `HandFrame`, `NoteDetection`, `PianoProfile`, `KeyGeometry`.
  - `PianoHandTrackingEngine`, `HandTrackingProvider`/`NullHandTrackingProvider`, `FingerTrackingState` (10-finger derived state: velocity, bounded trajectories, flexion/orientation, provider/derived-coverage confidence).
  - `PianoCalibrationEngine` (validation, layout for 25–88 keys, hit testing, transforms) + `ProfileStore`.
  - `MidiParser` (running status, realtime, SysEx, pitch bend, malformed recovery) + `MidiInputEngine` (discovery, selection, connection, hot-plug, auto-reconnect, sustain/CC/pitch bend, all-notes-off, retrigger) over `MidiBackend`.
  - `PianoContactRecognitionEngine` (press criteria, hysteresis, chords, slide, occlusion grace → explicit UNCERTAIN, never CONFIRMED).
  - `SensorFusionEngine` (MIDI authority, correlation/upgrade, finger attach, 2-source confirmation, dedupe).
  - `GameplayEngine`, `MusicalTimeline`, `ScoreNote`, `JudgementRecord` (timing grades, Free/Guidance fingering, combo/accuracy, provisional upgrade, miss/extra handling).
  - `PianoSynth` placeholder wavetable synth (voices, decay, sustain pedal, voice stealing, bounded output).
- **Spatial prototype (`scenes/main.tscn`, `src/spatial/`, `src/app/`):**
  - `PianoWorldAnchor → PianoRoot → KeyboardGeometry, FallingNotes, HitZone, HandVisualizations, ScoreIndicators`.
  - Procedural keyboard from calibration layout; falling notes aligned to keys by song clock; XR origin/camera entry or desktop preview camera; head-relative utility HUD only.
  - Desktop two-row QWERTY simulation of both MIDI bytes and fingertip contact; sound-mode toggle (virtual synth vs physical muted); fingering mode toggle; demo score (*Ode to Joy* opening, public domain) with fingerings; in-app `--selftest`.
- **Platform descriptors:** `PlatformCapabilities`, `PlatformProvider`, `GenericOpenXRProvider`, `MetaXRProvider`, `PicoXRProvider` (PICO 4 vs 4 Ultra differences preserved, `app_verified_on_device=false`).
- **Tests/tooling:** 99 unit tests in 10 suites, scene smoke, scripted self-test, `scripts/test.sh`, `scripts/smoke.sh`, `Makefile`, `tools/check_docs.py`, `gdlintrc`, CI workflow, dev standards.

### Delivery verification performed

- `godot --headless --xr-mode off --path . --import` → success.
- `./scripts/test.sh` → `TOTAL 99 PASS 99 FAIL 0` (~0.45 s).
- `./scripts/smoke.sh` → scene smoke 30 frames exit 0; self-test PASS:
  MIDI phase 6 judged / 6 confirmed / 6 perfect / 0 misses / combo 6;
  hand phase 3 estimated provisional hits; muted phase 5 hits with synth inactive;
  fingering toggle + restart verified.
- `gdformat --check src tests` and `gdlint src tests` → clean (gdtoolkit 4.8.0).
- Self-test caught and fixed a key-mapping collision (R/P/G as controls conflicted with piano notes → moved to F1/F2/F5).

## 5. Known limitations & unverified items

- **All L3 hardware verification is pending** (T1–T9 in `HARDWARE_TEST_PLAN.md`).
- Not implemented: native OpenXR hand provider, Android MIDI plugin/backend, calibration
  wizard UI, camera/visual detection, audio input/transcription, production SoundFont audio,
  3D hand visualizations, virtual-piano interaction, practice/loop/speed/metronome, Score
  Studio/OMR/fingering engine, MR/hybrid environments, Android export presets.
- Prototype synth is a placeholder, not realistic piano audio; no audio listening test.
- Contact thresholds and fusion windows are provisional until measured on devices.
- No legal advice; compliance assessments need counsel review before distribution.
- Godot `--quit-after` smoke emits a harmless AudioStreamGenerator leak warning; normal quit
  path (`--selftest` / Esc) exits cleanly.

## 6. Dependencies introduced (repo/runtime)

- Godot 4.8-stable (MIT) — engine, not vendored.
- gdtoolkit 4.8.0 (developer-only formatter/linter, not runtime; installed in a local venv
  for verification, licence per `DEPENDENCIES.md`).
- No third-party GDScript addons, SoundFonts, sample packs, binaries or Android plugins were
  added to the repository. Godot OpenXR Vendors 5.2.1 was inspected in a temporary staging
  copy only (not vendored) due to mixed licensing; see `LICENSE_AUDIT.md`.

## 7. Recommended next steps (Phase 1)

1. Acquire/host access to Quest 3, PICO 4, PICO 4 Ultra; set up Android/Gradle + vendor
   export presets; produce first ARM64 APK and run T1 (including PICO 4 Ultra crash check).
2. Implement Kotlin `android.media.midi` plugin + `AndroidMidiBackend`, validate USB MIDI
   first (T5), then BLE; measure latency/jitter; publish compatibility list.
3. Implement native OpenXR hand-tracking provider (Godot 4.8 hand tracking → normalized
   hands in piano-local space), then run T3.
4. Build calibration wizard UI; run T4 and T2 (10-step spatial acceptance).
5. Integrate audited v1 audio playback and run T7 latency measurements.
6. Record all results in `hardware-test-log.md`; update roadmap, risks and ADRs accordingly.

## 8. Individual reports

- `docs/agent-reports/01_hand_tracking_cv_agent.md`
- `docs/agent-reports/02_piano_recognition_agent.md`
- `docs/agent-reports/03_platform_midi_agent.md`
- `docs/agent-reports/04_audio_licensing_agent.md`
- `docs/agent-reports/05_core_and_prototype_implementation.md`
