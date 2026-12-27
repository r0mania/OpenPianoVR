# Technical Requirements — OpenPianoVR

| Field | Value |
|---|---|
| Status | Baseline (Phase 0); numeric targets marked provisional until measured |
| Date | 2026-12-26 |
| Related | `ARCHITECTURE.md`, `interfaces/CORE_CONTRACTS.md`, `SPATIAL_DESIGN.md`, `PIANO_RECOGNITION_RESEARCH.md`, `AUDIO_RESEARCH.md` |

## 1. Global conventions

| Concern | Convention |
|---|---|
| Units | Metres, seconds, Hertz, MIDI note 0–127. Time deltas in microseconds (`_us`) unless named otherwise. |
| Timestamps | Monotonic microseconds on the `Time.get_ticks_usec()` clock (gameplay timeline time is relative to song start). Core engines never read clocks directly; callers pass `now_us`. |
| Handedness | `HandId`: UNKNOWN=0, LEFT=1, RIGHT=2. |
| Fingers | 1=thumb, 2=index, 3=middle, 4=ring, 5=little. Every finger event carries hand + finger (`RightHand + Finger3`). |
| Piano-local frame | Origin: centre of keyboard, top surface of white keys at their front edge. +X = right (higher pitch), +Z = towards player, keys extend to −Z, +Y = up. |
| World frame | XR reference space origin (LOCAL_FLOOR preferred; STAGE fallback). Piano root transform = `keyboard_transform(profile)`; never parented to a camera. |
| Detection status | `CONFIRMED` (MIDI or ≥2 independent sources), `ESTIMATED` (single non-authoritative source), `UNCERTAIN` (degraded tracking / inferred release), `INVALID` (rejected). |
| Sources | `MIDI`, `HAND_CONTACT`, `VISUAL_KEY`, `AUDIO`, `VIRTUAL_KEY`. |
| Confidence | 0..1 float per detection and per finger assignment. Native OpenXR has no scalar confidence field; providers must derive it from valid/tracked joint bits, radius/velocity sanity and (when available) vendor aim flags — derivation must be documented per provider. |

## 2. Platform requirements

- **Engine:** Godot 4.8-stable, Mobile renderer, GDScript core (no mandatory C#/.NET).
- **XR:** OpenXR via Godot's OpenXR module; vendor loaders/features via Godot OpenXR
  Vendors 5.2.1-stable per vendor export preset (Meta preset and PICO preset each bundle
  the Khronos loader). One export preset/APK per vendor; never combine two vendor loaders.
- **Devices:** Meta Quest 3, PICO 4, PICO 4 Ultra. Each capability must be verified
  independently (see `PLATFORM_COMPATIBILITY_MATRIX.md`); never infer PICO 4 Ultra support
  from PICO 4 or vice versa.
- **Android build:** ARM64 (arm64-v8a) primary; Gradle build enabled for Android plugins;
  target SDK per store requirement (Quest Store currently requires targetSdk 34 for non-2D
  apps while Godot 4.8 defaults to 36 — override in export when targeting Quest Store).
- **Reference space:** `xr/openxr/reference_space=2` (LOCAL_FLOOR) per Godot 4.8
  `openxr_api.cpp` mapping (0 LOCAL, 1 STAGE, 2 LOCAL_FLOOR). Godot falls back to
  STAGE/LOCAL emulation if LOCAL_FLOOR is unsupported.
- **No mandatory paid/proprietary service** may be required to build, test or use the app.

## 3. Functional engine requirements

### 3.1 Calibration

- Valid profiles: `low_midi`/`high_midi` within MIDI 21..108 (A0..C8), low ≤ high, count
  1..88 (product must support 25..88), both endpoints white keys, positive dimensions,
  black width < white width, black depth < white depth, black height ≥ 0, five black-key
  offsets within −0.5..0.5, `schema_version == 1`.
- Layout order: ascending MIDI = left-to-right; white keys contiguous; black keys centred
  near the boundary between neighbouring white keys with per-key offsets
  (C#, D#, F#, G#, A# = −0.10, +0.10, −0.13, 0.0, +0.13 × white width by default),
  clamped inside neighbouring white-key extents.
- Hit testing: black-key footprint takes priority in the back zone; exposed white front
  zone resolves by X; outside keyboard depth/width returns no key.
- Profiles stored as `user://piano_profiles/<id>.opvr-piano.json`, id sanitised
  (`[a-z0-9-_]`); invalid profiles refused on save.

### 3.2 MIDI

- Parser must handle running status, realtime bytes interleaved anywhere (including inside
  SysEx), SysEx accumulation (16 KB cap), system common cancelling running status,
  one/two-data-byte channel messages, 14-bit pitch bend, malformed/truncated streams, and
  reset on device switch; stray data bytes dropped and counted.
- Engine: one active input device; `Note On` velocity 0 = `Note Off`; repeated `Note On`
  without `Note Off` releases the previous instance first; `Note Off` without active note
  is dropped; sustain CC64 state tracked separately (does not release keys); CC120/CC123
  release active notes; CC121 resets sustain/pitch bend; pitch bend 0..16383.
- Hot-plug: device detachment releases all active notes with reason `device_detached` at
  poll time; replug auto-reconnects (default cooldown 500 ms) unless the user explicitly
  disconnected; switching devices releases notes and resets parser state.
- Backend contract: `MidiBackend` enumerates/opens/closes devices and returns raw packets
  (`timestamp_us`, bytes, device_id). No pre-parsing in backends. Android backend wraps
  `android.media.midi` (USB + BLE) in a Godot Android plugin (design in `MIDI_RESEARCH.md`).
- All output events are `CONFIRMED` with confidence 1.0 and `source = MIDI`.

### 3.3 Hand-contact recognition (Source A)

Default provisional thresholds (to be tuned against MIDI ground truth per device):

| Parameter | Default | Meaning |
|---|---|---|
| `hover_distance_m` | 60 mm | approach state begins |
| `press_enter_distance_m` | 10 mm | fingertip clearance enters contact zone |
| `deep_press_distance_m` | 4 mm | deep contact triggers immediately |
| `press_exit_distance_m` | 22 mm | release hysteresis threshold |
| `key_lock_tolerance_m` | 4 mm | sticky key lock: while pressed, stay locked to the key until the fingertip is farther than this horizontally outside its footprint |
| `min_press_speed_mps` | 0.04 m/s | downward speed that counts as a strike |
| `min_dwell_us` | 25 ms | slow-press acceptance time inside contact zone |
| `occlusion_grace_us` | 80 ms | hold time after tracking loss before uncertain release |
| `max_dt_us` | 100 ms | gap treated as tracking interruption |
| `min_tracking_confidence` | 0.20 | below this, tracking is unreliable |
| `max_confidence` | 0.90 | cap for hand-only estimates |

- Event timestamps use the frame timestamp passed to `evaluate()`. Every `evaluate()` call
  advances occlusion timers, even with empty frames.
- Press: fingertip within key footprint (strict XZ containment, optional edge tolerance) and
  clearance ≤ enter threshold and (clearance ≤ deep OR velocity ≤ −min speed OR dwell ≥ min
  dwell). Clearance is `tip.y − key.top_y` (black keys include +12 mm top height).
- Release: clearance ≥ exit threshold, or finger leaves keyboard, or key changes (slide:
  release old key as `slid_to_other_key`, clear residual vertical velocity, require fresh
  press criterion on new key).
- Occlusion: pressed → occluded (hold, no new events); reappears on same key within exit
  band → resume silently; reappears released/elsewhere → `NOTE_OFF` `ESTIMATED`
  `released_after_occlusion`; grace expires → `NOTE_OFF` `UNCERTAIN` confidence 0.15
  `tracking_lost`.
- Re-association guard (ADR-0014): after a `tracking_lost` release, a fingertip that
  reappears still resting on the same key (clearance below the exit threshold) must not
  emit a fresh press; the guard clears when the fingertip lifts to/above the exit
  threshold, moves to another key, or valid tracking is seen outside the keyboard.
- Sticky key lock (ADR-0014): while pressed, the candidate key does not switch as long as
  the fingertip is within `key_lock_tolerance_m` horizontally outside the pressed key's
  footprint and its clearance to that key is below the exit threshold (prevents
  jitter-induced slide/re-press at narrow black-key edges).
- Outputs are always `ESTIMATED` (or `UNCERTAIN` release); never `CONFIRMED`.
- Entry-point spatial check must later use the same semantics for virtual keys.

### 3.4 Sensor fusion

- Output events receive monotonically increasing `event_id`; correlation/upgrade events set
  `correlates_with_id`.
- Windows (default): correlation ±120 ms; finger attach ±180 ms; minimum corroborating
  confidence 0.30; non-MIDI confirmation requires 2 distinct qualifying sources (can be
  disabled by policy).
- MIDI Note On → `CONFIRMED`; if a provisional voice for the same note exists within the
  correlation window, inherit finger/hand and emit `CONFIRMED` correlating to it and absorb
  the provisional; otherwise emit `CONFIRMED` without finger. A hand estimate arriving
  within the attach window for a finger-less active voice emits `FINGER_ASSIGNED` only.
- Non-MIDI Note On: never self-confirms (incoming `CONFIRMED` is capped to `ESTIMATED`);
  emitted immediately as `ESTIMATED`/`UNCERTAIN`. Same-note second distinct qualifying
  source within window promotes to `CONFIRMED` (`reason = non_midi_corroboration`,
  `corroborating_sources` lists sources, confidence = max input + 0.05 capped 0.99).
- Releases: MIDI is authoritative for held notes (non-MIDI release ignored while MIDI voice
  active); non-MIDI release emits only for a contributing source and removes the voice;
  MIDI release emits `CONFIRMED` and correlates with the MIDI onset.
- Absorbed/stale provisional voices never produce phantom releases.

### 3.5 Gameplay judgement and scoring

| Rule | Value | Notes |
|---|---|---|
| Perfect window | ±45 ms | configurable |
| Great window | ±90 ms | clamped ≥ Perfect |
| Good window | ±140 ms | clamped ≥ Great |
| Timing weights | Perfect 1.0, Great 0.7, Good 0.4, Miss 0.0 | |
| Free mode | any finger accepted; `finger_match = NOT_REQUIRED` | actual finger still recorded |
| Guidance: correct finger | no change to timing credit | `CORRECT` |
| Guidance: wrong finger | weight × 0.5, breaks combo | `WRONG` |
| Guidance: unknown finger (e.g. MIDI only) | full timing credit, does not break combo | `UNKNOWN` |
| Accuracy | sum(note weights) / judged notes; 0.0 when nothing judged | Miss counts as 0 |
| Total score | round(sum(weights) × 100) | |
| Combo | consecutive hit order (`judged_at_us`, then insertion sequence) without Miss or guidance wrong-finger | `max_combo` tracked |
| Estimated onsets | judged provisionally when `accept_estimated`; later `CONFIRMED` with matching `correlates_with_id` revises the same record (timing updated only if confirmation is inside Good window) | no double scoring |
| Uncertain onsets | never scored | counted as ignored |
| Extra notes | note onsets not matching a pending note within Good window | counted, not scored |
| Miss | created by `advance_to(now_us)` strictly after `start + Good window` | once per note |
| `FINGER_ASSIGNED` | revises finger/finger_match of an existing hit record | ignored for misses/unknown ids |

### 3.6 Spatial rendering

- `PianoWorldAnchor` (world-locked) → `PianoRoot` (calibrated transform) →
  `KeyboardGeometry`, `FallingNotes`, `HitZone`, `HandVisualizations`, `ScoreIndicators`.
- Piano transform changes only via `apply_profile()`. No code path reads camera distance to
  scale/move the piano.
- Preview camera near plane 0.03 m, far 50 m (ratio < 2000). XR near plane configured in
  project settings when XR builds are enabled; verify depth precision on device.
- Falling notes: bottom edge reaches `hit_line_y = 0.035 m` at `note.start_us`; approach
  time 2.5 s; fall height 0.55 m; white notes lane above exposed white front (z = −0.055),
  black notes above black-key footprint; hidden before spawn and after release + 120 ms.
- Utility HUD may be head-relative (CanvasLayer on desktop; Label3D under XRCamera on XR)
  and never owns piano transform. Spatial acceptance procedure: `SPATIAL_DESIGN.md`.

### 3.7 Audio

- Three sound modes; in this increment only Mode 1 (virtual synth) and Mode 2 (physical
  muted: synth note calls skipped, recognition unchanged) are wired in the prototype.
- Prototype synth: 44.1 kHz wavetable, 8 harmonics, 24-voice cap, 4 ms linear attack,
  exponential decay (rate = 0.6 + 0.035·(midi−21) /s), release 18/s, sustain CC64 semantics,
  output clamped to [−1, 1], base gain 0.15. Placeholder only.
- Production playback: SoundFont/sampler engine (TinySoundFont via GDExtension and/or
  FluidSynth dynamic LGPL build, or audited sample playback) — decision after on-device
  latency/performance measurements (ADR-0008). No SoundFont bundled until licence manifest.
- Output playback and input recognition must be independent components; muting output must
  not affect analysis.

## 4. Non-functional requirements

| ID | Requirement | Target / status |
|---|---|---|
| NFR-PERF-01 | Standalone XR frame rate | 72 Hz minimum on all three target headsets (Meta/PICO refresh), 90 Hz preferred; **not yet measured** |
| NFR-PERF-02 | Recognition compute cost | Hand-contact + fusion per 60 Hz frame well below 1 ms on desktop test host; ARM64 target budget ≤ 2 ms/frame (to verify) |
| NFR-LAT-01 | USB MIDI event → gameplay state | P95 ≤ 15 ms measured on device (provisional; includes parser/engine only, excludes OS polling) |
| NFR-LAT-02 | BLE MIDI event → gameplay state | Measure P50/P95 and jitter per device; disclose; no parity claim with USB |
| NFR-LAT-03 | No-MIDI glass-to-state latency | P95 ≤ 100 ms provisional target; measure against reference sensor/MIDI |
| NFR-LAT-04 | Virtual piano key → sound latency | Target ≤ 40 ms on device; current Android OpenSL ES queued output ~46 ms buffer is a known risk (AUDIO_RESEARCH) |
| NFR-ACC-01 | No-MIDI vs MIDI parity | Provisional gates: onset F1@50 ms ≥ 0.95, timing P95 ≤ 40 ms, offset F1@100 ms ≥ 0.85, chord exact ≥ 0.92 (2-note)/≥ 0.82 (3+), finger top-1 ≥ 0.90, ≤ 2 false activations/100 notes, calibration RMSE ≤ 3 mm. **Provisional until baseline measured** (see PIANO_RECOGNITION_RESEARCH) |
| NFR-ROBUST-01 | Tracking loss | No invented confirmed events; uncertain release after grace; recovery without retrigger when same key/contact |
| NFR-REL-01 | Stability | No crash across scripted flow and 30-minute soak on each device (to execute) |
| NFR-SEC-01 | Privacy | No camera/audio persistence or upload; see SECURITY_AND_PRIVACY.md |
| NFR-MAINT-01 | Testability | Core engines deterministic, headless-testable, no hardware/network needed; ≥ 1 test per requirement cluster |
| NFR-OPEN-01 | Licensing | All mandatory dependencies open source and audited; optional proprietary adapters isolated; docs/licence checks in CI |
| NFR-ACCESS-01 | Accessibility | Rebindable/simulated keyboard, left-handed and seated-height options before stable release (Phase 7) |

## 5. Accuracy and latency benchmark protocol (summary)

Metric definitions, participant/setup guidance and the full provisional gate table are in
`PIANO_RECOGNITION_RESEARCH.md` §"Benchmarks" (onset timing bias/MAE/P95, offset F1 and
duration error, chord exact match, finger top-1/top-2, false activations per 100 notes,
glass-to-state latency P50/P95, tracking-loss recovery time, calibration RMSE and fingertip
depth error). Rules:

- Use MIDI-connected instruments as ground truth for non-MIDI recognition benchmarks.
- Tune thresholds only on a calibration split; evaluate on held-out pieces and participants.
- Report per device, lighting, keyboard and hand size; never generalise across devices.
- Do not claim MIDI/no-MIDI equivalence until these measurements pass the ratified gates.

## 6. Definition of "verified"

A requirement is **verified** only when: code exists, compiles, automated tests pass,
documentation is updated, dependencies are audited, and (if hardware-related) a real-device
test record with build/OS/procedure/result/logs is present in
`docs/testing/hardware-test-log.md`. Until then it is **implemented (desktop-tested)**,
**documented**, or **not yet verified**.
