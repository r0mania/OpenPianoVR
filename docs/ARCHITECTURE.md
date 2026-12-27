# Architecture — OpenPianoVR

| Field | Value |
|---|---|
| Status | Approved baseline (Phase 0/1), implementation status annotated |
| Date | 2026-12-26 |
| Authority | Principal Architect; changes require ADR (`docs/adr/`) |
| Code baseline | 125 headless tests + scene smoke + scripted end-to-end self-test + simulation parity benchmark passing |

## 1. Architectural goals

1. **Hardware-agnostic core:** gameplay, recognition and music logic never reference vendor
   APIs; platform differences live behind providers/backends.
2. **Deterministic and testable:** engines take explicit timestamps and inputs, return
   events, and run headlessly on CI without hardware.
3. **Honest uncertainty:** every detection carries source, timestamp, confidence and status;
   estimates are never silently confirmed.
4. **One spatial truth:** the piano exists once in a world-locked coordinate system derived
   from a versioned calibration profile.
5. **One musical input path:** physical MIDI, physical hand contact, visual/audio
   corroboration and virtual piano keys all converge on the same fusion → gameplay → audio
   pipeline.
6. **Open-source clean:** optional dependencies with restrictive/proprietary licences are
   isolated at the edges (or run as separate host tools).

## 2. System context

```
┌────────────────────────────── Headset / Desktop host ──────────────────────────────┐
│                                                                                    │
│  Sensors & inputs               Core (pure GDScript)              Outputs          │
│  ────────────────               ────────────────────              ───────          │
│  OpenXR hand tracking ─┐        ┌────────────────────────┐        ┌──────────────┐ │
│  (provider, future)    ├───────►│ HandTrackingProvider   ├─┐      │ Keyboard 3D  │ │
│  Camera/Mic (optional) │        │ (normalized hands)     │ │      │ Falling notes│ │
│                        │        └────────────────────────┘ │      │ Hit feedback │ │
│  MIDI USB/BLE ─────────┤        ┌────────────────────────┐ │      └──────▲───────┘ │
│  (MidiBackend future)  ├───────►│ MidiInputEngine        ├─┤             │         │
│  QWERTY (desktop sim) ─┘        └────────────────────────┘ │      ┌──────┴───────┐ │
│                                 ┌────────────────────────┐ │      │ PianoSynth / │ │
│  Calibration profile ──────────►│ PianoCalibrationEngine │ │      │ AudioEngine  │ │
│  (JSON, versioned)              └───────────┬────────────┘ │      └──────▲───────┘ │
│                                             │ layout       ▼             │         │
│                                 ┌────────────────────────┐ ┌───────────────────┐   │
│                                 │ ContactRecognition     │ │ SensorFusion      │   │
│                                 │ (Source A, ESTIMATED)  ├►│ (statuses, finger │   │
│                                 │ Visual/Audio (future)  ├►│  attach, dedupe)  │   │
│                                 └────────────────────────┘ └─────────┬─────────┘   │
│                                                                      ▼             │
│                                 ┌────────────────────────┐ ┌───────────────────┐   │
│                                 │ Score Studio (host)    │ │ GameplayEngine    │   │
│                                 │ MusicXML/MIDI/.opvr    │ │ (timing, fingering│   │
│                                 │ optional Audiveris     │ │  stats, records)  │   │
│                                 └────────────────────────┘ └───────────────────┘   │
└────────────────────────────────────────────────────────────────────────────────────┘
```

## 3. Layers and dependency rules

```
src/app/            composition, scene bootstrap, desktop simulation, self-test
src/spatial/        world-locked view nodes (Node3D), purely derived from core data
src/platform/       capability descriptors and (future) native adapters
src/core/           pure GDScript engines (RefCounted) — no scene-tree/vendor imports
  domain → calibration → midi / contact / recognition / gameplay / audio
```

- Dependencies point **inward/downward**: app → spatial → core ← platform. Core never
  imports app/spatial/platform code. Platform adapters translate vendor data into core
  domain objects (`NormalizedHand`, `MidiRawPacket`, `PianoProfile`, ...).
- Shared enums/types live in `src/core/domain/opvr_types.gd` (`OPVRTypes`).
- No autoload singletons for core logic. `Main` (`src/app/main.gd`) composes engines.

## 4. Module map (current implementation)

| Module | Files | Responsibility | Status |
|---|---|---|---|
| Domain | `domain/opvr_types.gd`, `normalized_hand.gd`, `hand_frame.gd`, `note_detection.gd`, `piano_profile.gd`, `key_geometry.gd` | Shared data contracts, joint layout, profile schema | Implemented |
| Hand tracking | `hand/piano_hand_tracking_engine.gd`, `finger_tracking_state.gd`, `hand_tracking_provider.gd`, `null_hand_tracking_provider.gd` | Provider polling, per-finger derived state (velocity, trajectory, direction, flexion, confidence), hand orientation, missing-hand recovery | Implemented (provider base + null provider); native OpenXR provider pending |
| Calibration | `calibration/piano_calibration_engine.gd`, `profile_store.gd` | Validation, layout generation, hit-testing, world transform, JSON persistence | Implemented |
| MIDI | `midi/midi_parser.gd`, `midi_input_engine.gd`, `midi_backend.gd`, `midi_message.gd`, `midi_raw_packet.gd`, `midi_device_descriptor.gd` | Raw byte parsing, device lifecycle, note/sustain/CC state | Implemented (backend abstract; Android backend pending) |
| Hand contact | `contact/piano_contact_recognition_engine.gd` | Source A fingertip→key estimation with occlusion/uncertainty | Implemented |
| Fusion | `recognition/sensor_fusion_engine.gd` | Combine sources, correlate MIDI/finger, confirm multi-source, dedupe | Implemented |
| Gameplay | `gameplay/score_note.gd`, `musical_timeline.gd`, `judgement_record.gd`, `gameplay_engine.gd` | Timeline (hand filter/slice), judging, fingering modes, scoring stats | Implemented (core) |
| Practice | `practice/practice_session.gd`, `practice/metronome.gd` | Section selection, speed/pause clock, loop A/B resets + pass stats, hand-specific practice, metronome grid | Implemented (core + prototype controls); UI/analytics pending |
| Audio | `audio/piano_synth.gd`, `audio/audio_engine.gd` | Placeholder polyphonic wavetable synth; AudioEngine sound modes (virtual / physical-muted / hybrid), independent piano/accompaniment/click outputs, gains/mutes, hybrid accompaniment scheduler, metronome cue, stereo mix | Implemented with placeholder synths; SoundFont/sampler backend and audio-input recognition pending |
| Platform | `platform/platform_capabilities.gd`, `platform_provider.gd`, `generic_openxr_provider.gd`, `meta_xr_provider.gd`, `pico_xr_provider.gd`, `android_midi_backend.gd` | Capability descriptors mirroring the matrix; Android MIDI backend adapter (bridge protocol + fake-bridge tests) | Descriptors only for XR; Android MIDI GDScript adapter implemented, Kotlin plugin pending |
| Spatial | `spatial/piano_world_anchor.gd`, `piano_keyboard_view.gd`, `falling_notes_view.gd` | World anchor, procedural keyboard, note cascade | Implemented (prototype) |
| App | `app/main.gd`, `app/demo_score.gd` | Scene bootstrap, XR entry, desktop QWERTY simulation, HUD, audio pump, selftest | Implemented (prototype) |
| Tests | `tests/run_tests.gd`, `tests/support/test_case.gd`, 13 `test_*.gd`, `tests/helpers/mock_midi_backend.gd` | Dependency-free runner, mocks, asserts | 125 tests passing |

Not yet implemented (interfaces/designs exist or are referenced): native OpenXR hand
provider, Android MIDI plugin/backend, calibration wizard UI, camera/visual pipeline,
audio input/transcription, 3D hand visuals, practice UI/results analytics, Score Studio
(MusicXML/MIDI/`.opvr`, Audiveris workflow), virtual piano scene, passthrough
environments, production audio engine.

Practice clock/loop/metronome semantics are recorded in ADR-0013; at loop wrap `Main`
releases inputs, resets fusion/audio/highlights and updates the falling-note view to the
section timeline (hand-filtered and loop-sliced, renumbered ids). `_apply_records` looks up
required fingering in the active gameplay timeline, not the source timeline.

## 5. Data flow

### 5.1 MIDI path (authoritative)

1. Transport backend produces `MidiRawPacket { timestamp_us, bytes, device_id }`.
2. `MidiInputEngine.poll(now_us)` refreshes devices, handles hot-plug/reconnect, drains
   packets, calls `ingest_raw_bytes(bytes, ts)`.
3. `MidiParser` incrementally decodes bytes into `MidiMessage`s (running status, realtime,
   SysEx, channel voice).
4. `MidiInputEngine` updates active notes/pedals and emits `NoteDetection` events:
   `CONFIRMED`, confidence 1.0, `source = MIDI`, velocity, `source_id = device_id`.
5. `SensorFusionEngine.ingest()` emits `CONFIRMED` note events (or `FINGER_ASSIGNED` when a
   hand estimate correlates), assigning monotonic `event_id`s.
6. `Main` routes fused events to `GameplayEngine`, `PianoSynth` (only in virtual-sound
   mode), and keyboard highlights.

### 5.2 Hand-contact path (no MIDI)

1. A `HandTrackingProvider` (future native adapter) or the desktop simulator produces
   `HandFrame { timestamp_us, hands: [NormalizedHand × ≤2] }` with fingertips/joints in
   piano-local metres. `PianoHandTrackingEngine` ingests the frame and maintains derived
   per-finger state (velocity, bounded trajectory, direction/flexion, confidence, orientation).
2. `PianoContactRecognitionEngine.evaluate(frame, ts)` tracks per-finger state, emits
   `ESTIMATED` Note On/Off (or `UNCERTAIN` release on tracking loss).
3. `SensorFusionEngine` emits an `ESTIMATED` event immediately (no waiting for MIDI). If a
   second independent source (e.g. `VISUAL_KEY`, `AUDIO`) corroborates within 120 ms, it
   emits a `CONFIRMED` event correlated with the provisional one. If MIDI arrives within
   ±120 ms, MIDI confirmation correlates with the estimate and inherits its finger.
4. `GameplayEngine` judges estimated onsets provisionally (when `accept_estimated` is on)
   and revises the same record in place when confirmation arrives.

### 5.3 Virtual piano path (Phase 3 design)

Virtual keys use the same `PianoProfile`/layout and `PianoContactRecognitionEngine` in
piano-local space. Activated virtual keys emit detection events through the same fusion
pipeline (a deterministic virtual-key source may only become `CONFIRMED` if fusion policy
explicitly allows it; by default virtual hand contact is `ESTIMATED`/corroborated the same
way as physical hand contact). No second hand-tracking implementation.

## 6. Core engine design

### 6.1 Hand representation

`NormalizedHand` stores 26 joint positions (`PackedVector3Array`) + per-joint validity
mirroring `XR_EXT_hand_tracking` (0 palm, 1 wrist, thumb 2–5, index 6–10, middle 11–15,
ring 16–20, little 21–25), hand id, timestamp, `tracked`, optional scalar confidence, and
space id. Helpers: fingertip index/joints, fingertip validity, direction, flexion (sum of
bend angles), deep-copy duplication. `HandFrame` holds ≤1 left + ≤1 right hand.

### 6.2 Calibration

`PianoProfile` (Resource) holds schema version, range, dimensions, black-key offsets,
anchor position/rotation. `PianoCalibrationEngine` is stateless: `validate()`,
`build_layout()` → `Array[KeyGeometry]` in ascending MIDI order with x/z/top extents,
`find_key_at(layout, x, z)`, `find_key_by_midi()`, `keyboard_transform()`, local↔world
conversion. `ProfileStore` handles sanitised JSON files. Coordinate conventions and
validation rules are in `TECHNICAL_REQUIREMENTS.md` §3.1.

### 6.3 Contact recognition state machine

Per finger `(hand_id, finger_id)`: `IDLE → APPROACHING → PRESSED ⇄ OCCLUDED → IDLE`.
Press requires key-footprint containment + contact-zone clearance + (deep contact OR
downward speed OR dwell). Hysteresis between enter (10 mm) and exit (22 mm) avoids chatter.
Occlusion holds the press for 80 ms, then emits `UNCERTAIN tracking_lost`; resumption on the
same key within the exit band is silent. Lateral slides release the old key and clear
residual vertical velocity. Thresholds are provisional tunables (see
`TECHNICAL_REQUIREMENTS.md` §3.3). Confidence combines depth, speed and (when available)
provider confidence, capped at 0.90 because hand contact alone is never confirmed.

### 6.4 Sensor fusion

State: `_midi_voices[note]` (authoritative held notes with optional finger),
`_provisional[note]` (non-MIDI voices: status, sources, qualified sources, finger data,
latest event id). Full rule table in `interfaces/CORE_CONTRACTS.md` §5. Key invariants:

- Only MIDI (always) or two independent qualifying sources (policy-gated) can produce
  `CONFIRMED`.
- MIDI Note On correlates with a provisional voice in ±120 ms, inherits finger, emits
  `CONFIRMED` with `correlates_with_id`, and absorbs the provisional.
- A finger estimate arriving after a finger-less confirmed onset within ±180 ms becomes
  `FINGER_ASSIGNED` (no duplicate note).
- Non-MIDI releases are ignored while a MIDI voice holds the same note; stray releases are
  dropped.
- Event ids monotonically increase; `reset()` clears all voices.

### 6.5 Gameplay

`GameplayEngine.setup(timeline, fingering_mode)`; `process_detection(detection)` returns
`JudgementRecord`s created or revised; `advance_to(now_us)` creates `MISS` records for
pending notes past the Good window. Records are keyed by timeline note id and revised in
place on confirmation/finger attachment; stats are recomputed deterministically (counts,
accuracy = sum weights / judged, total score = weights×100, combo/max combo in hit order).
Exact rules: `TECHNICAL_REQUIREMENTS.md` §3.5 and ADR-0010.

### 6.6 Audio

Prototype: `PianoSynth` renders mono/stereo blocks from a wavetable with per-voice envelope,
sustain pedal logic and voice stealing; `Main._pump_audio()` feeds
`AudioStreamGeneratorPlayback`. Production architecture (ADR-0008): `AudioEngine` abstraction
with virtual/physical/hybrid modes; playback engine independent from recognition input;
candidate engines TinySoundFont/FluidSynth/sampler; SoundFont audit mandatory.

## 7. Spatial architecture

```
Main (world origin = XR reference-space origin)
├── PianoWorldAnchor          world-locked; validates it has no Camera3D ancestor
│   └── PianoRoot             fixed transform = keyboard_transform(profile)
│       ├── KeyboardGeometry  PianoKeyboardView (keys from layout)
│       ├── FallingNotes      FallingNotesView (aligned by key geometry + song clock)
│       ├── HitZone           strike line marker
│       ├── HandVisualizations (placeholder)
│       └── ScoreIndicators    (placeholder)
├── XROrigin → XRCamera3D  (XR only)   |  DesktopPreviewCamera (desktop)
└── UtilityHUD (CanvasLayer or Label3D under XRCamera; never affects piano transform)
```

- `PianoWorldAnchor.apply_profile()` is the only transform mutation path for the piano.
- Falling notes are computed in piano-local space from the calibrated key centre/width and
  the song clock; the cascade never follows the camera.
- Reference space is requested as `LOCAL_FLOOR` (`xr/openxr/reference_space=2`); Godot
  emulates it via STAGE/LOCAL when unsupported. Details and acceptance tests:
  `SPATIAL_DESIGN.md`.

## 8. Platform adapter architecture

- `PlatformProvider` exposes `get_provider_id()`, `get_capabilities()`,
  `get_reference_space()`, `is_native()`. Current providers (`GenericOpenXRProvider`,
  `MetaXRProvider`, `PicoXRProvider`) return documentation-derived `PlatformCapabilities`
  and honestly report `is_native() == false`.
- Native direction: one provider per vendor loader/export preset (Meta preset, PICO
  preset, generic Khronos preset). Hand tracking arrives via Godot's OpenXR hand tracking
  (`XRNode3D` + skeleton + `XRHandModifier3D`) and/or vendor plugin extensions; the provider
  converts tracking-space poses to piano-local metres using `PianoWorldAnchor.world_to_piano()`.
- Camera access (Quest 3 Passthrough Camera API, PICO 4 Ultra `XR_PICO_camera_image`) is not
  wrapped by Godot OpenXR Vendors 5.2.1 and requires a custom Android plugin; it stays an
  optional adapter feeding `VISUAL_KEY` detections, never a core dependency.
- Export: separate Android export presets per vendor with the corresponding Godot OpenXR
  Vendors loader/features. Meta components carry proprietary SDK terms (see
  `LICENSE_AUDIT.md`) — decide build/distribution strategy before store submission.

## 9. MIDI transport architecture

```
MidiBackend (abstract) ──► MidiInputEngine ──► SensorFusionEngine
  ├─ MockMidiBackend (tests)
  ├─ AndroidMidiBackend (GDScript adapter implemented): bridge singleton "OpenPianoVRMidi"
  │     • Kotlin Godot Android plugin (android.media.midi) — NOT built/tested yet
  │     • bridge protocol: getDevices/refreshDevices, openInput/closeInput/isInputOpen,
  │       drainPackets (raw bytes + timestamps, pull-based), optional getDiagnostics
  │     • hot-plug diffing, USB permission flow, BLE scan/pair/openBluetoothDevice
  ├─ DesktopMidiBackend (future optional: OS MIDI via native plugin)
  └─ KeyboardMidiBackend (desktop simulation implemented inside Main via raw bytes)
```

- The Android plugin protocol and open questions are specified in `MIDI_RESEARCH.md`.
- No MIDI parsing in Kotlin/Java; the plugin only forwards raw bytes with monotonic
  receipt timestamps so all instrument semantics stay in tested GDScript.
- USB and BLE share `android.media.midi` on Android; the engine marks transport in
  `MidiDeviceDescriptor` and never treats BLE latency like USB (measurement required).

## 10. Host tools & Score Studio architecture (Phase 5 design)

- Host-side Python/Java tools convert/validate scores and OMR; the app consumes a portable
  `.opvr` package (ZIP: manifest with version, MusicXML score, normalised note/timing
  events, fingering data, assets, licence/provenance metadata).
- **Audiveris (AGPL-3.0)** runs as a separate optional host process (GUI/CLI) converting
  PDF/image to MusicXML. No Audiveris code is linked or bundled in the app. OMR output is
  always treated as unverified until user-corrected.
- MusicXML is the primary score representation; MIDI is used for event playback; fingering
  is stored separately (MIDI cannot carry it). Automatic fingering uses an ergonomic cost
  model/DP (see `PIANO_RECOGNITION_RESEARCH.md` §fingering); verified fingering is never
  silently overwritten.

## 11. Frame, clock and error model

- `Main._process` sample: read `Time.get_ticks_usec()`, call `PracticeSession.tick(raw)` to
  obtain song time, loop-wrap state and metronome beats (handling wrap resets), run selftest
  steps (if enabled), step hand simulation (if active), advance misses, update falling
  notes/HUD, reconcile highlights, pump audio.
- `PracticeSession` owns the raw-time → song-time mapping (`speed` 0.25–2.0x, pause/resume,
  loop wrap) and resets gameplay per loop pass; `Main` never derives musical time by
  subtracting a start timestamp directly.
- `GameplayEngine` and fusion use explicit song/event timestamps; audio rendering uses
  `AudioStreamGenerator` sample clock. Frame time never drives musical timing directly.
- Errors are contained: malformed MIDI/SysEx is discarded or recovered; invalid profiles
  are rejected; tracking loss becomes explicit uncertainty; device loss releases all notes;
  audio/visual updates are guarded against null playback.

## 12. Architectural invariants (review checklist)

1. Gameplay/recognition/core never import vendor/platform-specific classes.
2. No vendor SDK becomes required for non-MIDI, non-camera core play.
3. Piano/falling notes never follow the camera; piano transform changes only via
   calibration.
4. No `ESTIMATED` detection is emitted or displayed as `CONFIRMED`.
5. Every dependency/asset is recorded in the licence documents before shipping.
6. `main` builds and `make verify` passes; hardware claims carry device evidence labels.
7. New shared architecture decisions get an ADR; interface changes update
   `docs/interfaces/CORE_CONTRACTS.md` and tests.
