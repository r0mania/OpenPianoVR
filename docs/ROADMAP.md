# Roadmap — OpenPianoVR

| Field | Value |
|---|---|
| Status | Living document; last updated 2026-12-27 |
| Current phase | **Phase 0 complete; Phase 1 in progress** (desktop slice + practice core done; hardware slice pending) |
| Gate rule | A phase closes only when every exit criterion is verified (tests + docs + device logs where applicable) |

## Phase 0 — Research and Architecture (COMPLETE, 2026-12-26)

Deliverables produced (all in `docs/`):

- [x] Technical research: `HAND_TRACKING_RESEARCH.md`, `COMPUTER_VISION_RESEARCH.md`,
      `PIANO_RECOGNITION_RESEARCH.md`, `MIDI_RESEARCH.md`, `AUDIO_RESEARCH.md`.
- [x] `PLATFORM_COMPATIBILITY_MATRIX.md` (Quest 3 / PICO 4 / PICO 4 Ultra, evidence-tagged).
- [x] Licensing: `LICENSING_RESEARCH.md`, `DEPENDENCIES.md`, `LICENSE_AUDIT.md`,
      `THIRD_PARTY_NOTICES.md`, `SOFTWARE_BILL_OF_MATERIALS.md`.
- [x] Architecture & planning: `PROJECT_CHARTER.md`, `PRODUCT_REQUIREMENTS.md`,
      `TECHNICAL_REQUIREMENTS.md`, `ARCHITECTURE.md`, `SPATIAL_DESIGN.md`, `RISK_REGISTER.md`,
      `ROADMAP.md`, ADR-0001…ADR-0012, `interfaces/CORE_CONTRACTS.md`, testing plans.
- [x] Git repository (public on GitHub: https://github.com/r0mania/OpenPianoVR), development
      standards, CI workflows (`.forgejo/workflows/ci.yml` primary, `.github/workflows/ci.yml`
      mirror), licence, test harness.
- [x] Provisional Phase 0 thresholds established (in `PIANO_RECOGNITION_RESEARCH.md` and
      `TECHNICAL_REQUIREMENTS.md`; to be ratified after baseline measurements).
- [x] Phase 0 report: `docs/agent-reports/PHASE_0_REPORT.md`.

Phase 0 exit gate: research questions answered with sources; architecture, platform matrix,
licence audit, risk register and plan reviewed. **Met** (hardware capabilities remain
vendor-documented only; app-level device verification is Phase 1+ work).

## Phase 1 — First Working Physical Piano Prototype (IN PROGRESS)

Goal: the most important initial vertical slice — start app, track hands, calibrate a real
keyboard, connect MIDI (USB + BLE), render falling notes aligned to real keys, detect notes,
play or mute headset audio, stay spatially stable.

### Already delivered in Phase 1 groundwork (desktop/headless, no hardware)

- [x] Core domain model, calibration engine + profile persistence, MIDI parser + input
      engine (hot-plug/reconnect/sustain/pitch bend/CC), hand-contact engine, sensor fusion,
      gameplay judge, placeholder synth — 99 passing unit tests at that snapshot (125 now).
- [x] World-locked spatial prototype scene (`PianoWorldAnchor → PianoRoot → KeyboardGeometry,
      FallingNotes, HitZone`) with desktop preview, XR entry path, utility HUD.
- [x] Scripted end-to-end self-test: MIDI simulation hits → hand-contact estimated hits →
      muted recognition → fingering mode toggle → restart → practice-control checks
      (`make smoke`).
- [x] Phase 4 practice core groundwork: `PracticeSession`/`Metronome` (loop A/B, speed,
      metronome, hand-specific practice, pass stats) with 9 tests and prototype controls;
      practice UI/analytics and device playtests remain open.
- [x] AudioEngine sound modes (virtual / physical-muted / hybrid), independent outputs,
      mutes/gains, scheduled accompaniment and metronome cue (8 tests, ADR-0015); production
      SoundFont/sampler playback, audio-input recognition and device latency tests remain open.
- [x] Platform capability descriptors and provider contracts; docs/licence baseline.

### Remaining Phase 1 work (not yet done)

- [ ] **Hardware access & environment:** obtain/test on Quest 3, PICO 4, PICO 4 Ultra;
      install Godot Android export templates, JDK 17, Android SDK; configure one export
      preset per vendor with Godot OpenXR Vendors 5.2.1 (exclude Lynx; legal review for Meta
      components before distribution).
- [x] **Android MIDI backend — GDScript adapter (software-verified 2026-12-27):**
      `AndroidMidiBackend` against the pull-based bridge protocol for singleton
      `"OpenPianoVRMidi"` (device parsing/transports, open/close/error/switch, packet
      conversion/filtering, cooldown reconnect, hot-unplug/replug integration with
      `MidiInputEngine`, diagnostics, rebinding); 6 tests with a fake bridge; protocol in
      `CORE_CONTRACTS.md` §9, ADR-0007 addendum. **No MIDI parsing in the adapter.**
- [ ] **Android MIDI plugin/backend — native side:** Kotlin `GodotPlugin` wrapping
      `android.media.midi` (USB permission flow, hot-plug, BLE scan/pair/open, raw packets
      + monotonic timestamps), Gradle build, device test with real keyboards; latency/jitter
      measurement; compatibility list. Blocked on Android toolchain + hardware.
- [ ] **Native OpenXR hand-tracking provider:** Godot 4.8 hand tracking
      (`XRNode3D`/skeleton/`XRHandModifier3D`) → `NormalizedHand` in piano-local space;
      derived confidence; both hands; tracking-loss behaviour verified.
- [ ] **Calibration wizard UI:** guided placement of 3D keyboard over real keys, range/dimension
      editing, profile save/load/selection; verify 25/49/61/76/88-key layouts on device.
- [ ] **On-device spatial stability:** execute the 10-step acceptance procedure in
      `SPATIAL_DESIGN.md` on all three headsets; log evidence.
- [x] **AudioEngine sound modes (software-verified 2026-12-27, ADR-0015):** virtual piano /
      physical-muted / hybrid; independent piano, accompaniment and click outputs with
      gains + mutes (F8/F9); scheduled loop-aware hybrid accompaniment (prototype: RH main
      on physical piano + LH bass in headset); metronome cue independent of mode/mutes;
      recognition decoupled from output. 8 unit tests; prototype controls + self-test checks.
- [ ] **Audio engine v1 (production playback):** replace placeholder synths with audited
      piano playback (MIT TinySoundFont or audited samples; no unlicensed SoundFont);
      verify sound modes and output latency on device.
- [ ] **Hardware test log:** record actual results for every Phase 1 feature per device.

**Exit gate:** real-device Phase 1 slice works on each claimed device: MIDI USB & BLE
connect and play, falling notes align with real keys, head movement preserves alignment,
hand tracking (as available) feeds fusion, audio mute does not affect recognition, and
results are recorded in `hardware-test-log.md`. No Phase 2 work closes without this gate
(desktop research/prototypes may run in parallel).

## Phase 2 — No-MIDI Recognition (CORE PRIORITY, not optional)

- [x] **Simulation parity benchmark harness (software only, 2026-12-27):** deterministic
      46-note score through real MIDI → fusion → gameplay, synthetic hand-contact
      (clean/noisy/stress) and combined MIDI+hand; metrics F1@50 ms, timing, finger top-1,
      chords, extras/100 notes; `scripts/benchmark.sh --check` in CI
      (`docs/testing/SIMULATED_PARITY_BENCHMARK.md`). First run exposed hand-only defects
      (5 extras / F1 0.948 under a >grace tracking outage; 1 extra from black-key edge
      jitter) → fixed by ADR-0014 re-association guard + sticky key lock (unit tests +
      benchmark regression now 0 extras / F1 1.000; 125 tests total).
- [ ] Add capture/replay of real recordings (OpenXR hand frames + MIDI ground truth) into
      the same metric harness; establish the hardware MIDI ground-truth benchmark
      (calibration split / held-out pieces, metrics defined in `TECHNICAL_REQUIREMENTS.md`
      §5 and `PIANO_RECOGNITION_RESEARCH.md`). Real recordings and T6 execution remain
      blocked on hardware.
- [ ] Baseline hand-contact accuracy/latency on Quest 3 and PICO 4 Ultra; tune thresholds
      per device; verify occlusion/fast passage/chord/ring-finger cases.
- [ ] Visual key detection prototype (camera plugin; Quest 3 first, PICO 4 Ultra second) —
      only pursue if measurable gain over hand tracking; keep optional.
- [ ] Audio input path & corroboration experiments (unprocessed capture; Basic Pitch/
      on-device feasibility; acoustic piano); no real-time parity claim without data.
- [ ] Fusion calibration: probability calibration, multi-source confirmation policy,
      disagreement handling (docs currently specify 2-source confirmation default).
- [ ] Ratify or revise provisional gates; publish per-device results; update UX status
      language (estimated vs confirmed) and practice feedback.

**Exit gate:** documented, reproducible measurements of no-MIDI vs MIDI on target devices;
ratified thresholds met or limitations explicitly accepted with user-facing honesty.

## Phase 3 — Virtual Piano

- [ ] Virtual keyboard interaction in the same contact engine/piano-local space; keys can
      be confirmed by deterministic virtual-key semantics per fusion policy.
- [ ] Adjustable keyboard size/position/height/range; studio VR environment; hand visuals
      (joint-based or skinned) using normalized hand data.
- [ ] Full audio/falling-notes/scoring parity without physical hardware; device testing.

**Exit gate:** complete playable virtual-piano slice on all target headsets without
physical instrument; same musical input architecture as physical play.

## Phase 4 — Complete Gameplay

- [x] **Practice core (software-verified 2026-12-27):** `PracticeSession` + `Metronome` —
      hand filter/section slicing, loop A/B with fresh pass resets + pass stats, speed
      0.25–2.0x preserving position, pause/resume, stateless metronome grid (loop-aligned),
      finish rules; 9 unit tests + prototype controls F3/F4/F6/F7 in the self-test
      (ADR-0013). No hardware/UI validation yet.
- [ ] Practice UI/results screen, pass analytics/cumulative scoring, count-in, loop-bound
      selection by the user, metronome BPM/time-signature UI; device playtesting of practice
      modes.
- [ ] Range-aware UI: greyed unavailable notes, optional extra virtual keyboard for
      out-of-range notes; 25–88 key layouts.
- [ ] Guidance visuals (hand/finger colors, finger numbers, press/release) and Free mode
      indicators; feedback for correct/wrong finger, wrong note, miss, uncertain.
- [ ] Polish HUD (as spatial score indicator + utility controls), results screen, timing
      feedback; high-precision audio/gameplay clock; performance profiling.

**Exit gate:** gameplay acceptance scenarios pass on device in both MIDI and no-MIDI modes.

## Phase 5 — Score Studio and Fingering

- [ ] `.opvr` v1 package format (manifest, MusicXML, events, fingering, assets, licences).
- [ ] Host-side tools: MusicXML/MIDI import/export, PDF/image OMR via optional separate
      Audiveris process, correction workflow; never link AGPL code into app.
- [ ] Fingering assignment/editing UI and automatic fingering engine (ergonomic cost/DP;
      verified fingering preserved); MusicXML fingering export.
- [ ] In-app score loading/sync with score display and guidance mode.

**Exit gate:** import → correct → fingering → export → play round trip demonstrated with
licence-compliant assets and tests.

## Phase 6 — Complete MR/VR Experience

- [ ] Mode A MR physical piano with passthrough; Mode C hybrid VR physical piano with
      passthrough windows/selective passthrough and fallbacks; Mode B polished VR studio.
- [ ] Spatial anchors/persistence where supported (optional enhancement); recentring
      recovery flow; spatial acceptance re-run on all devices.
- [ ] Final spatial UI: hand visualisation, score indicators, utility menus comfortable in
      XR (no head-locked piano regressions).

**Exit gate:** all three environments verified on supported devices with spatial acceptance
tests and fallbacks documented.

## Phase 7 — Optimization and Stable Release

- [ ] Performance (frame rate ≥ 72 Hz target, load times, thermals, memory), accessibility
      and comfort options, battery/soak tests.
- [ ] Full QA matrix, compatibility lists (MIDI keyboards, headsets), documentation,
      installer/store instructions, reproducible release builds, in-app third-party notices
      and licence screen.
- [ ] Security/privacy review, final licence audit and SBoM hashes, legal review of
      proprietary/vendor components before distribution.

**Exit gate:** release acceptance criteria met; all mandatory dependencies verified;
reproducible builds; no open Critical/High unmitigated risk without documented acceptance.

## Phase 8 — Online Music Library and Mods (ONLY after core stable)

- [ ] Online library/community uploads, MIDI imports, multitrack, MP3 accompaniment,
      alternative instruments, General MIDI, plugin API — opt-in, self-hostable, open-source
      friendly, privacy-reviewed, license metadata enforced. Not started; do not pull into
      earlier phases.

## Immediate next increments (Phase 1, in order)

1. Set up Android/Gradle build pipeline + vendor export presets; produce first ARM64 APK.
2. Implement Kotlin MIDI plugin + `AndroidMidiBackend`; validate USB MIDI on Quest 3, then
   PICO 4 Ultra/PICO 4; measure latency; add BLE.
3. Implement native OpenXR hand provider; run hand-tracking baseline capture on devices.
4. Build calibration wizard UI and run the 10-step spatial acceptance procedure.
5. Integrate audited v1 audio playback and measure key-to-sound latency.
6. Create/execute hardware test log entries; update roadmap/risks/ADRs with results.
