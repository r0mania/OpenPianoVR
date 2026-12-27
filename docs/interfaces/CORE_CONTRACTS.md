# Core Contracts — OpenPianoVR

| Field | Value |
|---|---|
| Status | Baseline (Phase 0/1); code-verified by 125 tests |
| Date | 2026-12-26 |
| Scope | Interfaces shared between providers, recognition, fusion, gameplay, audio, spatial views |
| Change rule | Interface changes require tests + updated doc + (if architectural) ADR |

All code references are under `src/core/`, `src/platform/`, `src/spatial/`, `src/app/`.

## 1. Global conventions

- **Units:** metres, seconds/microseconds as named, Hertz, MIDI pitch 0–127.
- **Timestamps:** monotonic microseconds (`Time.get_ticks_usec()` domain). Gameplay/song
  timestamps are relative to song start (`ticks − _song_start_us`). Engines never read the
  clock; callers pass `now_us`/timestamps explicitly.
- **Piano-local space:** origin = keyboard centre, white-key top surface at front edge;
  +X right (higher pitch), +Y up, +Z towards player; keys occupy z ∈ [−white_depth, 0].
- **World space:** XR reference-space origin (LOCAL_FLOOR requested). Conversion via
  `PianoWorldAnchor.piano_to_world()` / `world_to_piano()`.
- **Determinism:** same inputs → same outputs/timestamps; no randomness or wall-clock use in
  core engines.

## 2. Enumerations (`OPVRTypes`)

| Enum | Values |
|---|---|
| `HandId` | UNKNOWN=0, LEFT=1, RIGHT=2 |
| `FingerId` | UNKNOWN=0, THUMB=1, INDEX=2, MIDDLE=3, RING=4, LITTLE=5 |
| `DetectionSource` | UNKNOWN=0, MIDI=1, HAND_CONTACT=2, VISUAL_KEY=3, AUDIO=4, VIRTUAL_KEY=5 |
| `DetectionStatus` | INVALID=0, UNCERTAIN=1, ESTIMATED=2, CONFIRMED=3 |
| `NoteEventType` | NOTE_ON=1, NOTE_OFF=2, FINGER_ASSIGNED=3, SUSTAIN_ON=4, SUSTAIN_OFF=5, CONTROL_CHANGE=6, PITCH_BEND=7 |
| `JudgementGrade` | NONE=0, PERFECT=1, GREAT=2, GOOD=3, MISS=4 |
| `FingerMatch` | NOT_REQUIRED=0, CORRECT=1, WRONG=2, UNKNOWN=3 |
| `SoundMode` | VIRTUAL_PIANO=1, PHYSICAL_PIANO=2, HYBRID=3 |
| `FingeringMode` | FREE=1, GUIDANCE=2 |
| `PlayEnvironment` | MR_PHYSICAL=1, VR_VIRTUAL=2, HYBRID_VR=3 |
| `Transport` | UNKNOWN=0, USB=1, BLUETOOTH_LE=2, VIRTUAL=3, DESKTOP=4 |

Naming helpers: `OPVRTypes.finger_label(hand_id, finger_id)` → `"RightHand + Finger3"`;
`hand_name`, `finger_name`, `source_name`, `status_name`, `event_type_name`, `grade_name`,
`finger_match_name`, `transport_name`; `is_black_key(midi)`, `is_white_key(midi)`,
`midi_to_hz(midi)`.

## 3. Hand contracts

### 3.1 `NormalizedHand` (`domain/normalized_hand.gd`)

Fields: `hand_id: int`, `timestamp_us: int`, `tracked: bool`, `confidence: float`,
`confidence_available: bool`, `joints: PackedVector3Array[26]`,
`joint_valid: PackedByteArray[26]`, `space_id: String = "piano_local"`.

Joint indices (OpenXR `XR_EXT_hand_tracking` order):

| Index | Joint | Index | Joint |
|---|---|---|---|
| 0 | PALM | 1 | WRIST |
| 2–5 | THUMB: metacarpal, proximal, distal, tip | 6–10 | INDEX: metacarpal, proximal, intermediate, distal, tip |
| 11–15 | MIDDLE (same 5-joint layout) | 16–20 | RING (same) |
| 21–25 | LITTLE (same) | | |

Helpers: `fingertip_index(finger_id)` (5/10/15/20/25), `finger_joint_indices(finger_id)`,
`is_joint_valid(i)`, `set_joint(i, pos, valid)`, `get_joint(i)`, `is_fingertip_valid(f)`,
`get_fingertip(f)`, `set_fingertip(f, tip_pos, approach_dir=UP)` (tests/simulator),
`get_finger_direction(f)` (penultimate joint → tip), `get_finger_flexion_deg(f)` (sum of chain
bend angles), `get_fingertips()`, `duplicate_hand()`.

**Provider obligations (native providers, future):**
- Convert tracking-space joint poses into piano-local metres before recognition.
- Populate per-joint validity; mark `tracked = false` when the hand is unavailable.
- Confidence: OpenXR provides no scalar confidence; providers derive it in 0..1 from valid
  joint coverage, radius/motion sanity and optional vendor aim/pinch flags, set
  `confidence_available = true`, and document their derivation. Contact recognition treats
  `confidence < 0.20` or invalid tracking as unreliable.

### 3.2 `HandFrame` (`domain/hand_frame.gd`)

`timestamp_us`, `hands: Array[NormalizedHand]` (≤1 left, ≤1 right). Methods: `get_hand`,
`get_tracked_hand`, `set_hand` (replaces same hand id), `get_tracked_hands`, `is_empty`.

### 3.3 Hand tracking engine and provider contract (`PianoHandTrackingEngine`, `src/core/hand/`)

**`HandTrackingProvider`** (abstract `RefCounted`): `get_provider_name() -> String`,
`is_available() -> bool`, `poll(timestamp_us) -> HandFrame`, `reset()`. Concrete providers
wrap native runtimes (OpenXR hand tracking via Godot `XRNode3D`/skeleton/`XRHandModifier3D`
or vendor extensions — **not implemented yet**) and must return hands in piano-local metres
with the sample timestamp. `NullHandTrackingProvider` returns empty frames and reports
`"null"`. Providers must not leak `XRNode3D`/vendor classes into recognition.

**`PianoHandTrackingEngine`** wraps a provider (or receives frames directly) and maintains
derived state for all 10 fingers:
- Tunables: `max_dt_us=100000`, `velocity_smoothing=0.5`, `max_tracked_speed_mps=10.0`,
  `max_trajectory_samples=16`.
- Methods: `bind_provider(provider)`, `get_provider()`, `get_provider_name()` (`"none"` if
  unbound), `poll(timestamp_us) -> HandFrame` (polls bound provider, or ingests an empty
  frame if unbound/unavailable), `ingest_frame(frame) -> HandFrame`,
  `get_finger_state(hand_id, finger_id) -> FingerTrackingState`, `get_finger_states_for_hand`,
  `get_tracked_finger_count()`, `is_hand_tracked(hand_id)`,
  `get_hand_orientation(hand_id) -> {tracked, forward, palm_normal, timestamp_us}`,
  `get_trajectory(hand_id, finger_id) -> Array[{timestamp_us, position}]` (copy),
  `get_last_frame()`, `get_empty_frame_count()`, `reset()` (clears state, forwards reset to
  provider, keeps binding).
- `FingerTrackingState`: `hand_id`, `finger_id`, `valid` (true only when the current frame
  has a valid fingertip on a tracked hand), `tip_position` (last valid, piano-local),
  `tip_velocity_mps` (smoothed finite difference; zero on first observation, recovery,
  duplicate timestamp or gap > `max_dt_us`; raw speed clamped to `max_tracked_speed_mps`),
  `tip_speed_mps`, `direction` (normalized penultimate joint → tip), `flexion_deg` (sum of
  chain bend angles), `confidence` 0..1, `confidence_source` (`"provider"`,
  `"derived_coverage"`, `"none"`), `first_seen_us`, `last_seen_us`, `frames_tracked`.
- Confidence: if `hand.confidence_available` → provider value clamped 0..1
  (`"provider"`). Otherwise derived coverage = `0.85 * (valid chain joints / chain length) +
  0.15 * (0.5 * (wrist valid + palm valid))` labelled `"derived_coverage"` — a skeleton
  completeness quality, **not** a calibrated probability. Missing fingers get `valid=false`,
  zero velocity/speed/confidence, `confidence_source="none"`, retaining last tip position.
- Hand orientation: `forward` = normalized (middle MCP − wrist), else (palm − wrist);
  `palm_normal` = normalized(forward × (index metacarpal − little metacarpal)) if available;
  `tracked` true when wrist/palm/middle-MCP anchors are valid and hand tracked.
- The desktop simulator in `Main._step_hand_simulation()` builds piano-local `HandFrame`s and
  ingests them into the engine before contact recognition; no provider class is faked there.

## 4. Calibration contracts

### 4.1 `PianoProfile` (`domain/piano_profile.gd`)

Resource fields with defaults: `schema_version=1`, `id`, `display_name="Standard 88-key
piano"`, `low_midi=21`, `high_midi=108`, `white_key_width_m=0.0235`, `white_key_depth_m=0.150`,
`black_key_width_m=0.0137`, `black_key_depth_m=0.095`, `black_key_height_m=0.012`,
`black_key_offsets=[-0.10, 0.10, -0.13, 0.0, 0.13]` (C#,D#,F#,G#,A# fractions of white width),
`anchor_position_m=(0,0.78,-0.50)`, `anchor_rotation_deg=(0,0,0)`. Methods: `key_count()`,
`duplicate_profile()`, `to_dict()`, `from_dict(dict)` (missing → defaults), `for_range(name,
low, high)`.

### 4.2 `KeyGeometry` (`domain/key_geometry.gd`)

`midi_note`, `is_black`, `white_index`, `order_index`, `x_min`, `x_max`, `z_min`, `z_max`,
`top_y`; methods `center_x/z`, `width/depth`, `top_center()`, `contains_x/xz`,
`get_aabb()`, `clearance_of(point)` (= point.y − top_y), `horizontal_distance_xz(x,z)`.

### 4.3 `PianoCalibrationEngine` (`calibration/piano_calibration_engine.gd`) — all static

- `validate(profile) -> PackedStringArray` (empty = valid). Rules: schema 1; MIDI 21..108;
  low ≤ high; 1..88 keys; both endpoints white; positive dimensions; black width < white
  width; black depth < white depth; height ≥ 0; exactly 5 offsets in −0.5..0.5.
- `is_valid(profile) -> bool`, `count_white_keys(low, high)`, `count_black_keys(low, high)`,
  `total_width_m(profile)`.
- `build_layout(profile) -> Array[KeyGeometry]` (empty if invalid); ascending MIDI = left to
  right; white keys contiguous from −total_width/2; black keys centred on boundary between
  neighbouring whites + offset, clamped within the two adjacent white keys; black z range
  [−white_depth, −white_depth+black_depth].
- `find_key_at(layout, x, z) -> KeyGeometry` (black footprint first in back zone; white by
  X; z outside [−white_depth, 0] → null); `find_key_by_midi(layout, midi)`;
  `key_index_by_midi(layout, midi)`.
- `keyboard_transform(profile) -> Transform3D` (Euler YXZ rotation + anchor position),
  `local_to_world`, `world_to_local`, `clamp_to_keyboard`.

### 4.4 `ProfileStore` (`calibration/profile_store.gd`)

`ProfileStore.new(base_dir = "user://piano_profiles")`; `sanitize_id(raw)` (lowercase,
`[a-z0-9-_]`, spaces → `-`); `profile_path(id)` → `<dir>/<id>.opvr-piano.json`;
`save_profile(profile) -> Error` (validates, normalises `profile.id`, refuses invalid with
`ERR_INVALID_DATA`); `load_profile(id) -> PianoProfile|null`; `list_profile_ids() ->
PackedStringArray`; `delete_profile(id) -> Error`.

## 5. Detection contract (`domain/note_detection.gd`)

Fields: `event_id` (0 on input; fusion assigns monotonic ids), `correlates_with_id` (earlier
event this confirms/upgrades/refines), `timestamp_us`, `midi_note`, `velocity` (Note On),
`event_type`, `source`, `status`, `confidence` (0..1), `hand_id`, `finger_id`,
`finger_confidence`, `key_index` (layout index or −1), `source_id` (device/camera id),
`reason`, `corroborating_sources: Array[int]`. Helpers: `is_note_on/is_note_off`,
`is_confirmed`, `has_finger`, `clone`, `describe`, `to_dict`.

Status semantics:

| Status | Meaning | Typical producer |
|---|---|---|
| CONFIRMED | Authoritative or corroborated by ≥2 independent qualifying sources | MIDI engine, fusion upgrades |
| ESTIMATED | Single non-authoritative source; usable for provisional play, must not be presented as fact | Contact engine, fusion single-source |
| UNCERTAIN | Degraded/inferred (tracking loss release, low confidence) | Contact engine `tracking_lost`, fusion |
| INVALID | Rejected; never scored | Consumers/tests |

## 6. Contact recognition contract

`PianoContactRecognitionEngine` (`contact/piano_contact_recognition_engine.gd`):

- Configure: `configure(profile, layout)` (resets state); `is_configured()`; `reset()`.
- Tunables (defaults): `hover_distance_m=0.060`, `press_enter_distance_m=0.010`,
  `deep_press_distance_m=0.004`, `press_exit_distance_m=0.022`, `edge_tolerance_m=0.0`,
  `key_lock_tolerance_m=0.004`, `min_press_speed_mps=0.04`, `min_dwell_us=25000`,
  `occlusion_grace_us=80000`, `max_dt_us=100000`, `min_tracking_confidence=0.20`,
  `max_confidence=0.90`, `velocity_smoothing=0.5`.
- `evaluate(frame: HandFrame, timestamp_us: int) -> Array[NoteDetection]`: call every tick,
  even with empty frames (advances occlusion timers). Clears `key_index` from layout.
- Internal state per `(hand_id, finger_id)`: `IDLE`, `APPROACHING`, `PRESSED`, `OCCLUDED`.
  Queries: `get_active_press_count()` (PRESSED + OCCLUDED), `get_finger_state(hand,
  finger)`, `get_all_states()`.
- Event contract:
  - Note On: `event_type=NOTE_ON`, `source=HAND_CONTACT`, `status=ESTIMATED`,
    `confidence∈[0.05,0.90]`, `velocity=0`, hand/finger/key_index set, `reason="hand_contact"`.
  - Note Off: `NOTE_OFF`, `HAND_CONTACT`, finger preserved, correlated timestamps from frame;
    status `ESTIMATED` reasons `lifted`, `left_key_zone`, `slid_to_other_key`,
    `released_after_occlusion`; or `UNCERTAIN` confidence 0.15 `tracking_lost`.
  - No event is ever `CONFIRMED`.
  - Re-association guard (ADR-0014): the per-finger state field `suppress_midi` holds the
    key of the last `tracking_lost` release (`-1` when none). While tracking is reliable
    and the fingertip is on that key with clearance < exit threshold, no press is emitted;
    the field clears on lift to/above exit threshold, on a key change, or on valid tracking
    outside the keyboard (`key == null`).
  - Sticky key lock (ADR-0014): while `PRESSED`, the candidate key stays the pressed key
    when the raw candidate differs, provided horizontal distance from the pressed key
    footprint ≤ `key_lock_tolerance_m` and clearance to the pressed key < exit threshold.
- Press criteria, hysteresis, slide, occlusion rules: `TECHNICAL_REQUIREMENTS.md` §3.3.

## 7. Sensor fusion contract

`SensorFusionEngine` (`recognition/sensor_fusion_engine.gd`):

Policy fields: `correlation_window_us=120000`, `finger_attach_window_us=180000`,
`min_non_midi_sources_for_confirmation=2`, `allow_non_midi_confirmation=true`,
`min_corroboration_confidence=0.30`.

API: `ingest(det) -> Array[NoteDetection]`, `ingest_many(dets) -> Array[NoteDetection]`,
`reset()`, `get_provisional_count()`, `get_midi_voice_count()`,
`is_midi_voice_active(note)`, `is_provisional_active(note)`.

| Input | State | Output |
|---|---|---|
| MIDI NOTE_ON | provisional same note within ±correlation window | CONFIRMED NOTE_ON, `source=MIDI`, `correlates_with_id=prov.id`, finger copied, `corroborating_sources=[prov sources..., MIDI]`, `reason=midi_confirmed`; provisional absorbed |
| MIDI NOTE_ON | no correlating provisional | CONFIRMED NOTE_ON, `corroborating_sources=[MIDI]`, finger unknown; stale provisional absorbed |
| Non-MIDI NOTE_ON | MIDI voice active, finger-less, finger data present, within attach window | `FINGER_ASSIGNED` (`correlates_with_id = voice onset id`, `source = estimator source`, `status=CONFIRMED`, finger data, velocity from voice, `reason=finger_attached_to_midi`); no duplicate note |
| Non-MIDI NOTE_ON | MIDI voice active otherwise | ignored (empty) |
| Non-MIDI NOTE_ON | no provisional | NOTE_ON with status capped to ESTIMATED (or UNCERTAIN), `corroborating_sources=[source]`; stored provisional with sources/qualified sources |
| Non-MIDI NOTE_ON | provisional exists within window, same source | merged finger updates only (FINGER_ASSIGNED if newly learned finger); no duplicate note |
| Non-MIDI NOTE_ON | provisional exists within window, new source | merged; if qualified sources ≥ policy min and policy allows → CONFIRMED NOTE_ON `correlates_with_id=prev id`, `corroborating_sources=qualified sources`, `confidence=clamp(max input + 0.05, 0, 0.99)`, `reason=non_midi_corroboration`; else no note output (optional FINGER_ASSIGNED if finger newly learned) |
| Non-MIDI NOTE_ON | existing provisional older than window | old provisional replaced; new provisional/note emitted |
| MIDI NOTE_OFF | MIDI voice active | CONFIRMED NOTE_OFF, `correlates_with_id = MIDI voice onset id`, finger + `corroborating_sources=[MIDI, finger source?]`, clears voice/provisional |
| MIDI NOTE_OFF | no MIDI voice | ignored |
| Non-MIDI NOTE_OFF | MIDI voice active | ignored (MIDI authoritative) |
| Non-MIDI NOTE_OFF | provisional active & source contributed | NOTE_OFF correlated with provisional canonical event id; status CONFIRMED if provisional confirmed (unless release UNCERTAIN → UNCERTAIN), else ESTIMATED/UNCERTAIN; finger copied; clears provisional |
| Non-MIDI NOTE_OFF | no provisional / non-contributing source | ignored |
| Invalid / out-of-range | — | ignored |
| Other event types | — | passthrough with fresh event id |

Qualification for corroboration: source ≠ UNKNOWN, confidence ≥ 0.30, detection status not
UNCERTAIN. Non-MIDI inputs are never allowed to self-declare CONFIRMED.

## 8. Gameplay contract

`MusicalTimeline` (`gameplay/musical_timeline.gd`): `notes: Array[ScoreNote]`, `add_note`,
`finalize()` (sorts by start, midi, id; assigns unique positive ids), `get_note(id)`,
`duration_us()`, `get_midi_range()`, `first_start_us()`,
`filter_by_hand(practice_hand) -> MusicalTimeline` (0 both / LEFT / RIGHT; copies notes,
preserves absolute times, renumbers ids from 1), `slice(start_us, end_us) -> MusicalTimeline`
(notes with start in [start, end), copies + renumbers), `from_note_list(entries, title)`,
`to_dict/from_dict`, `validate()`. `ScoreNote`: `id`, `midi_note`, `start_us`,
`duration_us`, `hand_id`, `finger_id`, `velocity` (0 unspecified), `end_us()`,
`has_required_fingering()`.

`GameplayEngine` (`gameplay/gameplay_engine.gd`):
- Config: `perfect_window_us=45000`, `great_window_us=90000`, `good_window_us=140000`
  (clamped order via `set_timing_windows`), `accept_estimated=true`, `fingering_mode`
  (`set_fingering_mode(mode)` recomputes stats).
- Lifecycle: `setup(timeline, fingering_mode=FREE)`, `reset()`, `get_timeline()`.
- Input: `process_detection(det) -> Array[JudgementRecord]`: NOTE_ON (CONFIRMED, ESTIMATED if
  accepted, UNCERTAIN/INVALID ignored), FINGER_ASSIGNED (updates finger of hit record via
  correlate map). Notify via signals `judgement_made(record)`, `extra_note(midi, ts)`.
- Time: `advance_to(now_us) -> Array[JudgementRecord]` marks pending notes with
  `now_us > start + good_window_us` as MISS once.
- Queries: `get_stats() -> Dictionary` keys `judged_count`, `pending_count`, `total_notes`,
  `combo`, `max_combo`, `accuracy`, `total_score`, `perfect_count`, `great_count`,
  `good_count`, `miss_count`, `wrong_finger_count`, `provisional_count`,
  `confirmed_hit_count`, `extra_note_count`, `ignored_uncertain_count`,
  `ignored_estimated_count`; `get_record(note_id)`, `get_records_in_order()`,
  `get_pending_note_ids()`, `is_note_judged(note_id)`.
- `JudgementRecord` fields: note_id, midi_note, grade, timing_error_us, finger_match,
  hand_id, finger_id, finger_confidence, detection_status, detection_source, confirmed,
  provisional, source_event_id, judged_at_us, sequence, revision, required_hand_id,
  required_finger_id, timing_weight, finger_weight, weight, velocity; helpers `is_miss`,
  `is_hit`, `describe`, `to_dict`.
- Rules (authoritative): `TECHNICAL_REQUIREMENTS.md` §3.5 / ADR-0010.

### 8.1 Practice contracts (`practice/metronome.gd`, `practice/practice_session.gd`)

**`Metronome`** (per ADR-0013): fields `bpm` (20–320, clamped; NaN/inf ignored),
`beats_per_bar` (1–32 effective), `grid_origin_us`, `enabled`; `set_bpm(value)`,
`beat_interval_us() -> float` (60e6 / bpm), `beats_between(from_exclusive_us,
to_inclusive_us) -> Array[Dictionary]` (returns `{index, bar_index, beat_in_bar, time_us,
accent}`; beat i at `origin + round(i × interval)`; accent when `i % beats_per_bar == 0`;
empty when disabled, when `to <= from`, or for negative indices).

**`PracticeSession`**:
- Signals: `loop_restarted(pass_index, previous_stats)`, `beat(beat_index, accent,
  song_time_us)`, `finished()`.
- Fields: `source_timeline`, `section_timeline`, `gameplay: GameplayEngine`,
  `metronome: Metronome`, `pass_stats: Array[Dictionary]`, `fingering_mode`,
  `practice_hand` (0/LEFT/RIGHT), `loop_enabled`, `loop_start_us`, `loop_end_us`, `speed`,
  `finish_tail_us` (default 2_500_000).
- `configure(source, options = {}) -> PackedStringArray`: validates `fingering_mode`,
  `practice_hand`, `speed` (0.25..2.0), loop bounds (if enabled: start ≥ 0, end > start),
  `bpm`, `beats_per_bar`, `finish_tail_us`; returns errors and leaves the session
  unconfigured on failure. On success builds section = filter_by_hand → slice (if looping),
  configures metronome (grid origin = loop_start if looping else 0), resets clock and calls
  `gameplay.setup(section, fingering_mode)`.
- `start(raw_now_us, start_song_us = -1) -> bool`: starts at 0, or at loop_start when
  looping, or at an explicit start_song_us (selftest lead-in). Resets passes, pass stats and
  gameplay; returns false only when the session is unconfigured.
  `restart(raw_now_us)` = `start(raw_now_us)`.
- `tick(raw_now_us) -> Dictionary`: keys `song_time_us`, `wrapped`, `wraps`, `beats`,
  `finished`, `playing`, `paused`, `pass_index`. Song time = `anchor_song + floor((raw −
  anchor_raw) × speed)`. When looping and song ≥ loop_end: wraps into [loop_start, loop_end),
  appends previous stats, increments pass index/wraps, calls `gameplay.reset()`, emits
  beats (ending-pass beats up to loop_end − 1 µs, then restarted beat 0 onward) and
  `loop_restarted`. Without loop: finishes once when song > section_end + finish_tail and
  gameplay has no pending notes; then stays frozen. Paused ticks return the frozen song
  time with no beats.
- `pause(raw_now_us)`, `resume(raw_now_us)`, `set_speed(new_speed, raw_now_us) -> float`
  (clamps, preserves position by re-anchoring), `set_fingering_mode(mode)` (updates stored
  mode + gameplay, recomputes), `set_metronome_enabled(enabled)`,
  `get_current_song_time(raw_now_us) -> int` (side-effect free, loop-wrapped),
  `process_detection(det) -> Array[JudgementRecord]` (delegates to gameplay),
  `section_end_us()`, `loop_length_us()`, `is_configured/playing/paused/finished()`,
  `get_pass_index()`, `get_pass_stats()` (deep copy).
- Loop bounds are `[loop_start_us, loop_end_us)`; notes at loop_end belong to the next
  section/pass boundary and are excluded. Hand/loop changes call for reconfigure; speed and
  metronome toggles apply live.

## 9. MIDI contracts

- `MidiDeviceDescriptor`: `id`, `name`, `manufacturer`, `transport` (OPVRTypes.Transport),
  `input_ports`, `output_ports`, `connected`, `is_ble`, `is_usb`, `extra`; factory
  `make(id, name, transport, input_ports=1)`; `is_keyboard_like()`, `describe()`, `to_dict()`.
- `MidiRawPacket`: `timestamp_us`, `bytes`, `device_id`; factory `make(bytes, ts, device_id)`.
- `MidiBackend` (abstract): `get_backend_name()`, `get_devices()`, `refresh_devices()`,
  `open_device(id) -> Error`, `close_device()`, `is_device_open()`, `get_open_device_id()`,
  `drain_raw_packets() -> Array[MidiRawPacket]`, `get_last_error()`, `get_diagnostics()`.
- `MidiParser`: `feed_bytes(bytes, base_timestamp_us=0) -> Array[MidiMessage]`,
  `feed_byte(byte, ts=0)`, `reset()`, `get_running_status()`, counters
  `dropped_data_bytes`, `truncated_sysex_count`; constants `MAX_SYSEX_BYTES=16384`.
  All bytes of a packet share its timestamp; real-time messages are emitted at their stream
  position (even between data bytes).
- `MidiMessage`: `kind` (INVALID, NOTE_OFF, NOTE_ON, POLY_AFTERTOUCH, CONTROL_CHANGE,
  PROGRAM_CHANGE, CHANNEL_PRESSURE, PITCH_BEND, SYSEX, SYSTEM_COMMON, REALTIME), `channel`
  (0..15 or −1), `data1`, `data2`, `status`, `timestamp_us`, `payload`; `is_note_on()`
  (velocity > 0), `is_note_off()` (NOTE_OFF or NOTE_ON velocity 0), `pitch_bend_centered()`
  (−8192..8191), `pitch_bend_raw()` (0..16383), `kind_name()`, `describe()`.
- `MidiInputEngine`: signals `note_on(det)`, `note_off(det)`, `sustain_changed(ch, pressed,
  ts)`, `control_change(ch, cc, value, ts)`, `pitch_bend_changed(ch, value_14bit, ts)`,
  `devices_changed(devices)`, `device_attached(device)`, `device_detached(id)`,
  `device_opened(device)`, `device_closed(id, reason)`, `raw_message(msg)`.
  Methods: `bind_backend(backend)`, `refresh_devices()`, `get_devices()`, `get_device(id)`,
  `select_device(id)`, `connect_device(id, now_us=0)`, `select_and_connect(...)`,
  `disconnect_device(now_us, reason="user_disconnect")`, `poll(now_us)`,
  `ingest_raw_bytes(bytes, ts)`, `is_device_connected()`, `get_selected_device_id()`,
  `get_connected_device()`, `get_active_note_count()`, `get_active_notes()`,
  `get_sustain(ch)`, `get_pitch_bend(ch)`, `get_control_value(ch, cc)`, `get_last_error()`,
  `get_parser()`. `auto_reconnect=true`, `RECONNECT_INTERVAL_US=500000`.
  MIDI note detection: `source=MIDI`, `status=CONFIRMED`, `confidence=1.0`,
  `source_id=connected device id`, `reason="<event>:ch<channel>"` (event: `midi_note_on`,
  `midi_note_off`, `midi_retrigger`, `<reason>` for batch releases).
- **Android MIDI adapter (implemented GDScript side, `src/platform/android_midi_backend.gd`):**
  `AndroidMidiBackend extends MidiBackend`, constructed with an optional bridge object
  (tests) or resolving the Godot Android engine singleton `"OpenPianoVRMidi"`
  (`Engine.has_singleton` / `Engine.get_singleton`) lazily. `bind_bridge(bridge)` closes the
  current input and clears state. Backend id = `"android_midi"`.
  Bridge protocol (camelCase, matching the planned Kotlin `GodotPlugin`):
  - `getDevices() -> Array` and optional `refreshDevices() -> Array` returning dictionaries
    `{id, name, manufacturer, transport, input_ports, output_ports, connected, extra?}`.
    Transport strings: `"usb"`, `"ble"`/`"bluetooth_le"`/`"bluetooth"`, `"virtual"`,
    `"desktop"`/`"keyboard"`, anything else → `UNKNOWN`. Entries without an `id` or not
    dictionaries are skipped; empty names become `"Unknown MIDI device"`; `connected`
    defaults true; `input_ports` defaults 1, `output_ports` 0. The adapter caches the last
    refreshed list (`get_devices()` returns copies).
  - `openInput(device_id) -> String` (`""` = success, non-empty = error text) or `-> int`
    (`0`/`OK` = success). Non-OK maps to `ERR_CANT_OPEN` (or the returned error code) with
    `get_last_error()` preserved. Opening while another input is open closes it first.
  - `closeInput() -> void`, optional `isInputOpen() -> bool` (if present it is trusted, so
    a stream closed by the plugin is detected as not open on the next poll).
  - `drainPackets() -> Array` of `{timestamp_us, bytes, device_id}` oldest first; `bytes`
    may be `PackedByteArray` or `Array` of numeric bytes (empty/malformed packets dropped;
    missing `device_id` becomes the open device id; missing timestamp = 0 so
    `MidiInputEngine` substitutes its poll time). Bridge queue is cleared by draining;
    draining while closed returns `[]` without calling the bridge.
  - optional `getDiagnostics() -> Dictionary` passthrough.
  Timestamps are monotonic microseconds; Android `System.nanoTime()/1000` is
  `CLOCK_MONOTONIC` like Godot's `Time.get_ticks_usec()` — verify clock alignment on
  device. The adapter does **no** MIDI parsing; bytes flow into `MidiInputEngine`/`MidiParser`.
  `MidiInputEngine` hot-plug (device detach/replug, backend self-close + cooldown reconnect,
  note panic) is verified against a fake bridge; the Kotlin plugin itself is not built or
  tested yet. USB permission flow and BLE scan/pair/open remain plugin responsibilities
  (see `MIDI_RESEARCH.md`).

## 10. Audio contracts

- `PianoSynth` (placeholder, `audio/piano_synth.gd`): `sample_rate=44100`, constants
  `MAX_VOICES=24`, `BASE_GAIN=0.15`, `ATTACK_SECONDS=0.004`, `RELEASE_RATE_PER_SECOND=18`;
  methods `note_on(midi, velocity=80)` (velocity 0 = note_off), `note_off(midi)`,
  `sustain(pressed)`, `all_notes_off()`, `mix_block(frames) -> PackedFloat32Array` (mono,
  clamped [−1,1]), `render_stereo(frames) -> PackedVector2Array`, `is_active()`,
  `get_voice_count()`, `get_active_notes()`, `is_sustain_down()`,
  `decay_rate_for_note(midi)`, `get_table_sample(phase)`, `set_sample_rate`.
  Sustain: key-up while pedal down holds voice; pedal up releases voices whose keys are up
  only. Polyphony cap steals quietest releasing voice, else oldest.
- **`AudioEngine`** (`src/core/audio/audio_engine.gd`, ADR-0008/ADR-0015) — implemented
  output policy/mixer over three placeholder `PianoSynth` instances:
  - Fields: `piano_synth`, `accompaniment_synth`, `click_synth`; gains `piano_gain=1.0`,
    `accompaniment_gain=0.8`, `click_gain=0.7`, `master_gain=1.0`; constants
    `CLICK_ACCENT_MIDI=110`, `CLICK_NORMAL_MIDI=109`, `CLICK_ACCENT_VELOCITY=118`,
    `CLICK_NORMAL_VELOCITY=82`, `DEFAULT_ACCOMPANIMENT_VELOCITY=72`.
  - Mode/mix API: `get_mode()`, `set_mode(mode) -> bool` (VIRTUAL/PHYSICAL/HYBRID; invalid
    → false; leaving VIRTUAL cancels piano voices; leaving HYBRID stops accompaniment),
    `is_piano_muted()`, `set_piano_muted(muted)`, `is_accompaniment_muted()`,
    `set_accompaniment_muted(muted)` (muting cancels that output's sounding voices).
  - Player events: `handle_detection(det)` (NOTE_ON: UNCERTAIN/INVALID ignored; ESTIMATED/
    CONFIRMED trigger in VIRTUAL only; velocity 0 → default; NOTE_OFF forwards;
    FINGER_ASSIGNED ignored), `handle_note_on(midi, velocity)`, `handle_note_off(midi)`.
  - Hybrid accompaniment: `set_accompaniment_timeline(timeline)`,
    `get_accompaniment_timeline()`, `handle_clock_restart(song_time_us)` (silences all
    outputs; in HYBRID begins schedule, skipping notes starting before `song_time_us`,
    including a note starting exactly at it), `sync_accompaniment(song_time_us)` (releases
    notes with end ≤ time, triggers notes with start ≤ time; re-anchors if time goes
    backwards; advances cursor silently while muted), `get_accompaniment_active() ->
    Array[int]`.
  - Cues/rendering: `play_metronome_click(accent)` (audible in all modes regardless of
    piano/accompaniment mutes), `panic()`, `is_active()` (audible voices under current
    gates), `render_stereo(frames) -> PackedVector2Array` (mix gated synths × gains ×
    master, clamped to [−1, 1]).
  - **Still future (ADR-0008):** production SoundFont/sampler backend behind the same
    output policy; optional `AudioInputEngine` for recognition, never coupled to output
    mute; per-track hybrid controls beyond piano/accompaniment.

## 11. Platform and spatial contracts

- `PlatformProvider`: `get_provider_id()`, `get_capabilities() -> PlatformCapabilities`,
  `get_reference_space() -> String` ("STAGE" default), `is_native() -> bool` (false for
  descriptors). `PlatformCapabilities` fields: `provider_id`, `display_name`, `device_model`,
  `openxr_status`, `hand_tracking_status`, `hand_tracking_extension`, `hand_tracking_notes`,
  `camera_api`, `camera_status`, `camera_notes`, `passthrough_status`,
  `environment_depth_status`, `spatial_anchors_status`, `spatial_anchors_notes`,
  `usb_host_status`, `usb_midi_status`, `ble_midi_status`, `microphone_status`,
  `audio_output_status`, `app_verified_on_device` (always false until device test recorded),
  `describe()`, `to_dict()`. Status strings use the matrix vocabulary.
- `GenericOpenXRProvider`, `MetaXRProvider`, `PicoXRProvider` (`.pico4()`,
  `.pico4_ultra()`, constructor `PicoXRProvider.new(model)`).
- `PianoWorldAnchor` (`spatial/piano_world_anchor.gd`): `reference_space_mode`,
  `set_reference_space_mode(mode)`, `get_reference_space_mode()`, `is_world_locked()`,
  `attach_piano_root(root)`, `get_piano_root()`, `apply_profile(profile)` (only transform
  mutation path, emits `calibration_applied(profile_id)`), `get_profile()`,
  `get_calibration_count()`, `piano_to_world(local)`, `world_to_piano(world)`; rejects
  camera ancestors.
- `PianoKeyboardView`: `build(profile, layout)`, `get_key_count()`, `get_key_node(midi)`,
  `get_key_geometry(midi)`, `set_highlight(midi, color=default)`, `clear_highlight(midi)`,
  `clear_highlights()`, `apply_highlights(dict)`, `is_highlighted(midi)`,
  `get_highlighted_notes()`, `COLOR_ACTIVE_BY_HAND` {0 teal, 1 blue-left, 2 orange-right}.
- `FallingNotesView`: `set_timeline(timeline, layout)`, `update_time(now_us)`,
  `get_entry_count()`, `get_skipped_note_count()`, `get_note_node(note_id)`,
  `bottom_y_for_entry(entry, now_us)`, `get_visible_note_count(now_us)`; tunables
  `approach_time_us=2500000`, `fall_height_m=0.55`, `hit_line_y=0.035`,
  `note_depth_m=0.012`, `note_width_ratio=0.84`, `black_note_width_ratio=0.96`,
  `min/max_note_length_m`, `post_release_grace_us=120000`, `spawn_prepare_us=50000`.

## 12. Event ordering & versioning

- Events produced in one `evaluate()`/`ingest()` call share the frame timestamp; order is
  deterministic (hands in frame order, fingers 1..5; MIDI packets in receipt order).
- `SensorFusionEngine` output `event_id`s strictly increase; `reset()` restarts ids at 1
  (sequence numbers are scoped to a session/reset, not global identifiers).
- `PianoProfile.schema_version` and `.opvr-piano.json` are v1; future changes require
  migration or rejection via validation. `.opvr` score package versioning is reserved for
  Phase 5 (ADR-0009).
- Contract changes: update this file, ADR if architectural, and tests in the same change.
