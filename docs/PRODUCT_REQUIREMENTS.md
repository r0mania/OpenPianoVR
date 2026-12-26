# Product Requirements — OpenPianoVR

| Field | Value |
|---|---|
| Status | Baseline (Phase 0); refined after each hardware validation |
| Date | 2026-12-26 |
| Priority scale | Must / Should / Could / Won't (this release) |
| Traceability | Requirement IDs are referenced by tests, ADRs and reports |

## 1. Users and scenarios

- **Learner with a digital piano:** wants falling notes over their real keys, finger
  guidance, feedback, and reliable note detection. MIDI may or may not be connected.
- **Acoustic pianist:** no MIDI; wants the app to follow what they play using hand tracking
  (and optionally audio/camera), without blocking or degrading the experience.
- **VR-only user:** no instrument; wants a virtual piano with the same tracking and
  gameplay.
- **Practising musician:** wants practice loops, speed control, metronome, hand-specific
  practice, score import and fingering suggestions.
- **Contributor/modder (Phase 8):** wants documented formats and an open plugin/mod path.

Primary end-to-end journeys:

1. Start app → calibrate physical keyboard → see falling notes aligned with real keys →
   play with MIDI → select virtual/physical/hybrid sound → complete sequence with score.
2. Repeat the same journey with MIDI disconnected (hand-based, optionally audio/visual).
3. Calibrate/choose virtual piano → play entirely in VR without physical hardware.
4. Import a score → correct it / assign fingering → practise with guidance or free fingering.

## 2. Functional requirements

### 2.1 Calibration (`CAL`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| CAL-01 | User can calibrate a physical keyboard by defining number of keys, lowest and highest MIDI note. | Must | 1 |
| CAL-02 | Support keyboard ranges from 25 to 88 keys (and custom ranges within a standard 88-key piano); lowest/highest notes must be white keys. | Must | 1 |
| CAL-03 | User can adjust position, rotation, height, keyboard width/depth, white/black key geometry. | Must | 1 |
| CAL-04 | Calibration UI must be simple: guided positioning with visual preview of the keyboard over the real instrument. | Must | 1 |
| CAL-05 | Save multiple named piano profiles and reload them; profiles are versioned JSON (`schema_version`). | Must | 1 |
| CAL-06 | Falling notes, key highlights and hit zones are derived from the calibrated layout in piano-local coordinates. | Must | 1 |
| CAL-07 | Calibration changes are the only way the piano transform changes; recentring must preserve calibration or provide a controlled recalibration flow. | Must | 1/6 |
| CAL-08 | Optional calibration aids (marker/edge detection, camera) must remain optional and not block manual calibration. | Could | 2/6 |

### 2.2 MIDI (`MIDI`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| MIDI-01 | Support USB MIDI directly connected to the headset (class-compliant), including 5-pin DIN via USB MIDI interfaces. | Must | 1 |
| MIDI-02 | Support Bluetooth LE MIDI independently of USB. | Must | 1 |
| MIDI-03 | Device discovery, device selection, connect, disconnect, hot-plug detection and automatic reconnection. | Must | 1 |
| MIDI-04 | Decode Note On/Off, velocity, channel, sustain pedal (CC64), pitch bend, control changes; handle running status, realtime bytes and SysEx safely. | Must | 1 |
| MIDI-05 | On disconnect/unplug/all-notes-off, release active notes so the app never leaves stuck notes or voices. | Must | 1 |
| MIDI-06 | When connected, MIDI is the authoritative source of key activation; hand tracking is correlated to identify the finger. | Must | 1 |
| MIDI-07 | Keyboard shortcuts for sustain and other pedal CCs (e.g. Sostenuto CC66, Soft CC67) are handled when applicable. | Should | 1/4 |
| MIDI-08 | Device timestamps are preserved in microseconds; USB is the preferred low-latency reference; BLE latency/jitter is measured and disclosed. | Must | 1 |
| MIDI-09 | App suggests connecting MIDI when a digital piano is detected, explaining improved precision, but never blocks play without MIDI, never reduces visual quality, never disables acoustic support. | Must | 1/2 |
| MIDI-10 | Maintain and publish a MIDI compatibility list with known limitations (proprietary drivers, power requirements, BLE pairing quirks). | Should | 1/2 |

### 2.3 Hand tracking (`HAND`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| HAND-01 | Track left and right hands simultaneously, all ten fingers independently, with consistent numbering (1 thumb … 5 little) and hand identity (`RightHand + Finger3`). | Must | 1 |
| HAND-02 | Track wrist, palm, finger joints, fingertips, finger orientation, flexion/extension, trajectories, velocities, hand orientation and derived confidence. | Must | 1 |
| HAND-03 | Prefer native OpenXR hand tracking (via generic/vendor providers); normalized data structures isolate gameplay from vendor origin. | Must | 1 |
| HAND-04 | Handle fast passages, chords, finger/hand crossing, partial and complete occlusion, fingers leaving/entering tracking volume, recovery, lighting and hand-size variation. | Must | 1/2 |
| HAND-05 | When tracking confidence falls or tracking is lost, never invent a confirmed finger movement; hold briefly, then release with explicit uncertainty. | Must | 1 |
| HAND-06 | Finger-to-key association for physical and virtual keyboards using the same engine. | Must | 1/3 |
| HAND-07 | Alternative camera-based tracking (e.g. MediaPipe on passthrough camera) is optional research; only adopted if native tracking fails measured gates. | Could | 2 |
| HAND-08 | 3D hand visualisation (skinned or joint-based) is a Should; correctness of recognition outranks appearance. | Should | 6 |

### 2.4 Note and key recognition without MIDI (`REC`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| REC-01 | Recognize a key press from hand tracking alone as **Estimated** using fingertip-to-key geometry, downward velocity, dwell, hysteresis, release movement, per-finger state. | Must | 1/2 |
| REC-02 | Proximity alone must not produce a note; occlusion/recovery/slide/jitter must be handled. | Must | 1/2 |
| REC-03 | Sensor fusion combines sources (MIDI, hand contact, visual key, audio, virtual) with timestamp, note, finger, hand, source, confidence, event type. | Must | 1/2 |
| REC-04 | Detection statuses Confirmed, Estimated, Uncertain, Invalid are explicit and never silently upgraded. | Must | 1 |
| REC-05 | MIDI confirms notes and supplies velocity; hand contact provides finger. Non-MIDI requires independent corroboration (default 2 sources) for Confirmed. | Must | 1/2 |
| REC-06 | Visual key recognition (camera) is researched and added as optional corroboration where camera APIs are available (Quest 3, PICO 4 Ultra); never a common-core dependency. | Should | 2 |
| REC-07 | Audio recognition is optional/independent of playback, supports polyphonic notes/chords/sustain, and is only used where required/useful (acoustic piano corroboration, host-side transcription). | Could | 2+ |
| REC-08 | Recognition must work without MIDI and retain the same visual/gameplay/scoring experience; measured parity against MIDI ground truth is required before claiming equivalence. | Must | 2 |

### 2.5 Sound modes (`AUD`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| AUD-01 | Mode 1 Virtual Piano Sound: user plays a physical piano, headset generates piano audio. | Must | 1 |
| AUD-02 | Mode 2 Physical Piano Sound: headset does not reproduce the played notes; all tracking/recognition/scoring continues; no accidental headset duplication. | Must | 1 |
| AUD-03 | Mode 3 Hybrid: physical piano plays main part, headset plays accompaniment tracks; independent track volume/mute. | Must | 4/6 |
| AUD-04 | Audio output and audio input recognition are independent; muting piano output never disables recognition. | Must | 1 |
| AUD-05 | Audio engine uses open-source, licence-audited playback (SoundFont/samples); every SoundFont/sample pack is licence-verified. | Must | 1/7 |
| AUD-06 | Low-latency output and input are measured on each device; latency numbers are published. | Must | 1/2 |

### 2.6 Virtual piano (`VIRT`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| VIRT-01 | Fully usable without any physical instrument: 3D virtual keyboard with adjustable size, position, height and range. | Must | 3 |
| VIRT-02 | Hand/finger interaction with virtual keys uses the normalized hand data and contact engine, not a separate tracking implementation. | Must | 3 |
| VIRT-03 | Virtual key activation produces audio, falling notes, scoring and same hit semantics as physical play. | Must | 3 |
| VIRT-04 | Same musical input architecture as physical piano (fusion + gameplay); output events are confirmed or estimated according to source. | Must | 3 |

### 2.7 Spatial stability and environments (`SPA`, `ENV`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| SPA-01 | Piano is world-locked in a stable reference space (STAGE / LOCAL_FLOOR preferred); never parented to the head camera. | Must | 1 |
| SPA-02 | Piano transform and dimensions never change with head distance; no 2D screen floating before the face. | Must | 1 |
| SPA-03 | Spatial interface (piano, keys, falling notes, hit zones, indicators) stays world-locked; utility interface (menus/settings) may be head-relative without controlling piano transform. | Must | 1/6 |
| SPA-04 | Near-field behaviour: close head movement, looking down/sideways/up, leaning, moving sideways/backwards and returning must keep geometry, alignment and perspective correct; nothing disappears due to near clipping. | Must | 1/6 |
| SPA-05 | Falling notes remain aligned with keys through all spatial acceptance movements (10-step procedure in SPATIAL_DESIGN.md). | Must | 1 |
| SPA-06 | Recentring/reference-space change is handled; calibration is preserved or recovered through controlled recalibration. | Must | 1/6 |
| SPA-07 | Spatial anchors used for persistence where available; not required for correctness. | Should | 6 |
| ENV-01 | Mode A Mixed Reality Physical Piano (passthrough) with calibrated physical keyboard and aligned overlay. | Must | 1/6 |
| ENV-02 | Mode B Immersive VR Virtual Piano. | Must | 3/6 |
| ENV-03 | Mode C Hybrid VR Physical Piano (virtual environment + visible/aligned physical piano; passthrough windows/portals/selective passthrough investigated with fallbacks). | Must | 6 |

### 2.8 Gameplay (`GAME`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| GAME-01 | Falling notes, musical timeline, hit zones, note duration, chords, arpeggios, left/right hand, velocity. | Must | 1/4 |
| GAME-02 | Judgement grades Perfect/Great/Good/Miss with explicit timing windows (defaults 45/90/140 ms, configurable). | Must | 1/4 |
| GAME-03 | Combo, accuracy and score consistent across MIDI and non-MIDI sources (estimated vs confirmed handling). | Must | 4 |
| GAME-04 | Practice mode, loop A/B, adjustable speed, metronome, hand-specific practice. | Must | 4 |
| GAME-05 | Support keyboard ranges 25–88 keys; unavailable notes shown greyed; optional extra virtual keyboard for out-of-range notes. | Must | 4 |
| GAME-06 | Musical clock based on high-precision monotonic audio/gameplay time, not rendered frame time. | Must | 1/4 |
| GAME-07 | Distinguish correct note + correct finger, correct note + wrong finger, wrong note (extra), missed note, uncertain tracking. | Must | 1/4 |
| GAME-08 | Provisional estimated hits are upgraded in place when later confirmed; never double-scored. | Must | 1/4 |

### 2.9 Fingering (`FING`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| FING-01 | Finger Guidance mode shows required hand, finger number, finger color, expected key, timing, press/release. | Must | 5 |
| FING-02 | Hand tracking + fusion detect whether the correct finger was used; wrong/unknown finger states reported explicitly. | Must | 1/5 |
| FING-03 | Free Fingering mode accepts any finger while still recording actual fingers; no fingering penalty. | Must | 1/4 |
| FING-04 | Both modes use the same engine and data contracts. | Must | 1/5 |
| FING-05 | Automatic fingering suggestion engine considers ergonomics, chords, crossings, hand position/shifts; verified fingering is never silently replaced. | Should | 5 |
| FING-06 | Fingering data is stored separately from MIDI (MIDI lacks fingering) in MusicXML/`.opvr`. | Must | 5 |

### 2.10 Score Studio and music data (`SCORE`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| SCORE-01 | MusicXML is the primary score representation; MIDI is used for musical event playback; internal versioned `.opvr` package format. | Must | 5 |
| SCORE-02 | Import MIDI, MusicXML, PDF scores and images (PDF/image OMR via optional Audiveris host-side workflow). | Must | 5 |
| SCORE-03 | Correct recognized notes, assign/edit fingering, generate fingering suggestions. | Must | 5 |
| SCORE-04 | Export MusicXML, MIDI and `.opvr` packages. | Must | 5 |
| SCORE-05 | Never silently overwrite user-verified fingering. | Must | 5 |
| SCORE-06 | Host-side OMR tooling must respect licence boundaries (Audiveris AGPL as separate process; no bundled AGPL code). | Must | 5 |

### 2.11 Platform, mods and system (`SYS`, `MOD`)

| ID | Requirement | Priority | Phase |
|---|---|---|---|
| SYS-01 | Common application core with normalized provider interfaces (GenericOpenXRProvider, MetaXRProvider, PicoXRProvider; extension points for others). | Must | 1 |
| SYS-02 | Manufacturer-specific functionality never inside gameplay; core communicates only via normalized interfaces. | Must | 1 |
| SYS-03 | Every mandatory dependency has verified licence and is recorded; no mandatory paid/proprietary service. | Must | 0–7 |
| SYS-04 | Reproducible local build instructions and self-hostable CI (format, lint, tests, docs/licence checks, Android ARM64 build preparation). | Must | 1/7 |
| SYS-05 | Maintain platform compatibility matrix and hardware test log with evidence labels. | Must | 0–7 |
| SYS-06 | Accessibility and comfort settings (left-handed layouts, height, UI scaling, motion comfort) considered before release. | Should | 7 |
| MOD-01 | Online library, community uploads, multitrack, MP3 accompaniment, alternative instruments, General MIDI, plugin API — only after core stability. | Won't (until Phase 8) | 8 |

## 3. Release acceptance criteria

A release candidate must satisfy:

- **Physical piano:** calibration works (25–88 keys); falling notes align with keys; head
  movement does not disturb alignment; MIDI works on verified hardware; non-MIDI recognition
  has measured results; audio can be muted without affecting recognition.
- **Hand tracking:** both hands; all ten fingers represented; actual finger identified;
  finger-to-key mapping works; recovery handled; chords/simultaneous play supported.
- **MIDI:** USB input; BLE input; hot-plugging; Note On/Off; sustain; device selection;
  low-latency event processing — verified on each target device (or explicitly listed as
  unsupported/restricted with user-facing explanation).
- **Virtual piano:** works without physical hardware; hand tracking; same musical input
  architecture; headset audio output.
- **Spatial stability:** world-locked piano; stable geometry; persistent note alignment;
  close head movements do not break the interface; recentring handled; calibration preserved
  or safely recovered.
- **Open source:** every mandatory dependency has a verified licence; local builds work; no
  paid service required for core features; documentation and third-party notices complete.

Current status of each criterion is tracked in `ROADMAP.md`, `docs/testing/hardware-test-log.md`
and `docs/agent-reports/PHASE_0_REPORT.md`. None of the hardware criteria are verified yet.
