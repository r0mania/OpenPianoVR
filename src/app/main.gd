extends Node3D
## OpenPianoVR vertical-slice prototype (desktop preview + XR entry point).
##
## Scene hierarchy (created procedurally in _ready):
##   Main (world/reference-space origin)
##   ├── PianoWorldAnchor            (world-locked; never under a camera)
##   │   └── PianoRoot               (fixed calibrated keyboard transform)
##   │       ├── KeyboardGeometry    (3D keys from PianoCalibrationEngine)
##   │       ├── FallingNotes        (world-locked note cascade)
##   │       ├── HitZone             (marker at the strike line)
##   │       ├── HandVisualizations  (placeholder for tracked hands)
##   │       └── ScoreIndicators     (placeholder for hit feedback)
##   ├── XROrigin/XRCamera3D  OR  DesktopPreviewCamera
##   ├── UtilityHUD (CanvasLayer, or head-relative Label3D in XR)
##   └── SynthPlayer (AudioStreamGenerator fed by PianoSynth)
##
## Data flow: QWERTY -> synthetic MIDI bytes -> MidiParser/MidiInputEngine ─┐
##             QWERTY -> simulated hand trajectory -> ContactRecognition ──┤-> SensorFusion
##             (optional) MIDI backend packets ---------------------------┘      |
##                                             GameplayEngine / PianoSynth / Keyboard / HUD
##
## NOTE: hardware paths (OpenXR hand provider, Android MIDI backend, calibration
## wizard, passthrough) are NOT implemented in this increment; this scene is verified
## only on desktop/headless. See docs/testing/hardware-test-log.md.

const INPUT_MODE_MIDI := "midi_sim"
const INPUT_MODE_HAND := "hand_sim"

const LEAD_IN_TEXT := "Notes begin 4 s after start. Press F5 to restart."

## Computer keyboard -> piano note (C3..E5), classic two-row virtual piano layout.
## Uses physical keycodes so the mapping follows key position on any layout.
##   Low octave  (C3..B3): Z S X D C V G B H N J M
##   High octave (C4..E5): Q 2 W 3 E R 5 T 6 Y 7 U I 9 O 0 P
const KEY_TO_MIDI := {
	KEY_Z: 48,
	KEY_S: 49,
	KEY_X: 50,
	KEY_D: 51,
	KEY_C: 52,
	KEY_V: 53,
	KEY_G: 54,
	KEY_B: 55,
	KEY_H: 56,
	KEY_N: 57,
	KEY_J: 58,
	KEY_M: 59,
	KEY_Q: 60,
	KEY_2: 61,
	KEY_W: 62,
	KEY_3: 63,
	KEY_E: 64,
	KEY_R: 65,
	KEY_5: 66,
	KEY_T: 67,
	KEY_6: 68,
	KEY_Y: 69,
	KEY_7: 70,
	KEY_U: 71,
	KEY_I: 72,
	KEY_9: 73,
	KEY_O: 74,
	KEY_0: 75,
	KEY_P: 76,
}

## Simulated hand-contact mode: midi -> [hand_id, finger_id].
## (2 = RIGHT, 1 = LEFT; fingers 1..5 = thumb..little.)
const SIM_FINGER_BY_MIDI := {
	48: [1, 5],
	49: [1, 5],
	50: [1, 4],
	51: [1, 4],
	52: [1, 3],
	53: [1, 4],
	54: [1, 3],
	55: [1, 1],
	56: [1, 2],
	57: [1, 2],
	58: [1, 3],
	59: [1, 3],
	60: [2, 1],
	61: [2, 1],
	62: [2, 2],
	63: [2, 2],
	64: [2, 3],
	65: [2, 4],
	66: [2, 4],
	67: [2, 5],
	68: [2, 4],
	69: [2, 1],
	70: [2, 2],
	71: [2, 3],
	72: [2, 1],
	73: [2, 1],
	74: [2, 2],
	75: [2, 3],
	76: [2, 4],
}

const SIM_DESCENT_US := 40000
const SIM_LIFT_US := 40000
const SIM_HOVER_HEIGHT_M := 0.050
const SIM_CONTACT_CLEARANCE_M := 0.002

## Demo practice settings: 120 BPM matches the 0.5 s demo beat; loop A/B covers bars 1-2.
const DEMO_BPM := 120.0
const DEMO_LOOP_START_US := 4000000
const DEMO_LOOP_END_US := 8000000
const SPEED_STEPS: Array[float] = [1.0, 0.75, 0.5, 0.25]
const PRACTICE_HAND_STEPS: Array[int] = [0, OPVRTypes.HandId.LEFT, OPVRTypes.HandId.RIGHT]
const SOUND_MODE_CYCLE: Array[int] = [
	OPVRTypes.SoundMode.VIRTUAL_PIANO,
	OPVRTypes.SoundMode.PHYSICAL_PIANO,
	OPVRTypes.SoundMode.HYBRID,
]

## Scripted end-to-end self-test (run: godot --headless --xr-mode off --path . -- --selftest).
## Times are song-relative microseconds. It plays the opening notes through the
## synthetic MIDI path, then through simulated hand contact, then in muted mode.
const SELFTEST_STEPS: Array[Dictionary] = [
	{"at": 4000000, "action": "press", "keys": [KEY_Z, KEY_E]},  # C3 + E4
	{"at": 4250000, "action": "release", "keys": [KEY_Z, KEY_E]},
	{"at": 4500000, "action": "press", "keys": [KEY_E]},  # E4
	{"at": 4650000, "action": "release", "keys": [KEY_E]},
	{"at": 5000000, "action": "press", "keys": [KEY_R, KEY_B]},  # F4 + G3
	{"at": 5250000, "action": "release", "keys": [KEY_R, KEY_B]},
	{"at": 5500000, "action": "press", "keys": [KEY_T]},  # G4
	{"at": 5650000, "action": "release", "keys": [KEY_T]},
	{"at": 5800000, "action": "check_midi"},
	{"at": 5800000, "action": "toggle_input"},  # -> hand-contact simulation
	{"at": 6000000, "action": "press", "keys": [KEY_Z, KEY_T]},  # C3 + G4 via hand contact
	{"at": 6250000, "action": "release", "keys": [KEY_Z, KEY_T]},
	{"at": 6500000, "action": "press", "keys": [KEY_R]},  # F4 via hand contact
	{"at": 6750000, "action": "release", "keys": [KEY_R]},
	{"at": 6900000, "action": "check_hand"},
	{"at": 6900000, "action": "toggle_sound"},  # -> physical piano (muted)
	{"at": 7000000, "action": "press", "keys": [KEY_E, KEY_B]},  # E4 + G3, recognition only
	{"at": 7150000, "action": "check_silent"},
	{"at": 7250000, "action": "release", "keys": [KEY_E, KEY_B]},
	{"at": 7350000, "action": "finish"},
]

var _profile: PianoProfile = null
var _layout: Array[KeyGeometry] = []
var _timeline: MusicalTimeline = null

var _anchor: PianoWorldAnchor = null
var _piano_root: Node3D = null
var _keyboard_view: PianoKeyboardView = null
var _falling_notes: FallingNotesView = null

var _midi_engine: MidiInputEngine = null
var _hand_tracking: PianoHandTrackingEngine = null
var _contact_engine: PianoContactRecognitionEngine = null
var _fusion: SensorFusionEngine = null
var _practice: PracticeSession = null
var _gameplay: GameplayEngine = null
var _audio_engine: AudioEngine = null
## Alias to the placeholder piano synth inside _audio_engine (kept for accessors/tests).
var _synth: PianoSynth = null

var _audio_player: AudioStreamPlayer = null
var _audio_playback: AudioStreamGeneratorPlayback = null
var _hud_layer: CanvasLayer = null
var _hud_label: Label = null
var _xr_hud: Label3D = null
var _preview_camera: Camera3D = null
var _xr_origin: XROrigin3D = null
var _xr_camera: XRCamera3D = null
var _xr_active: bool = false

var _input_mode: String = INPUT_MODE_MIDI
var _practice_hand: int = 0
var _loop_enabled: bool = false
var _speed_index: int = 0
var _metronome_enabled: bool = false
var _last_beat_text: String = ""
var _finished: bool = false
var _last_judgement_text: String = "-"
var _qwerty_down: Dictionary = {}
var _sim_presses: Dictionary = {}
var _active_highlights: Dictionary = {}
var _highlights_dirty: bool = false
var _selftest: bool = false
var _selftest_step: int = 0
var _selftest_failures: Array[String] = []


func _ready() -> void:
	_setup_xr()
	_setup_environment()
	_load_profile_and_layout()
	_setup_world_anchor()
	_setup_timeline_and_engines()
	_setup_audio()
	_setup_hud()
	_selftest = OS.get_cmdline_user_args().has("--selftest")
	# Selftest starts at song time 3.7 s so the first note (4.0 s) is 0.3 s away.
	_start_song(3700000 if _selftest else -1)
	if _selftest:
		print("[SELFTEST] start (song t = 3.7 s)")


func _exit_tree() -> void:
	_shutdown_audio()


func _shutdown_audio() -> void:
	_audio_playback = null
	if _audio_player != null:
		_audio_player.stop()
		_audio_player.stream = null
		_audio_player.queue_free()
		_audio_player = null


func _quit_game(code: int) -> void:
	_shutdown_audio()
	get_tree().quit(code)


# ---------------------------------------------------------------------------
# Scene construction
# ---------------------------------------------------------------------------


func _setup_xr() -> void:
	var xr_interface: XRInterface = XRServer.find_interface("OpenXR")
	if xr_interface != null and xr_interface.is_initialized():
		_xr_active = true
		get_viewport().use_xr = true
		_xr_origin = XROrigin3D.new()
		_xr_origin.name = "XROrigin"
		add_child(_xr_origin)
		_xr_camera = XRCamera3D.new()
		_xr_camera.name = "XRCamera"
		_xr_camera.current = true
		_xr_origin.add_child(_xr_camera)
		print("[OpenPianoVR] OpenXR active: XROrigin + XRCamera created; piano stays world-locked.")
	else:
		_xr_active = false
		_preview_camera = Camera3D.new()
		_preview_camera.name = "DesktopPreviewCamera"
		_preview_camera.fov = 68.0
		# Near plane 3 cm: close key inspection without clipping; far/near ratio < 2000
		# keeps depth precision acceptable (see docs/SPATIAL_DESIGN.md).
		_preview_camera.near = 0.03
		_preview_camera.far = 50.0
		add_child(_preview_camera)
		_preview_camera.look_at_from_position(
			Vector3(0.0, 1.48, 0.24), Vector3(0.0, 0.80, -0.60), Vector3.UP
		)
		_preview_camera.current = true
		print("[OpenPianoVR] No XR runtime - desktop preview mode.")


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.65)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.name = "StudioEnvironment"
	world_env.environment = env
	add_child(world_env)
	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight"
	key_light.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	key_light.light_energy = 1.1
	key_light.shadow_enabled = false
	add_child(key_light)
	var fill := OmniLight3D.new()
	fill.name = "KeyboardFillLight"
	fill.position = Vector3(0.0, 1.65, 0.1)
	fill.omni_range = 3.5
	fill.light_energy = 1.1
	fill.light_color = Color(1.0, 0.93, 0.85)
	add_child(fill)


func _load_profile_and_layout() -> void:
	var store := ProfileStore.new()
	var loaded: PianoProfile = store.load_profile("default-88")
	if loaded != null and PianoCalibrationEngine.is_valid(loaded):
		_profile = loaded
	else:
		_profile = PianoProfile.new()
		_profile.id = "default-88"
		_profile.display_name = "Standard 88-key piano"
		store.save_profile(_profile)
	_layout = PianoCalibrationEngine.build_layout(_profile)


func _setup_world_anchor() -> void:
	_anchor = PianoWorldAnchor.new()
	_anchor.name = "PianoWorldAnchor"
	_anchor.set_reference_space_mode("LOCAL_FLOOR")
	add_child(_anchor)
	_piano_root = Node3D.new()
	_piano_root.name = "PianoRoot"
	_anchor.attach_piano_root(_piano_root)
	_anchor.apply_profile(_profile)

	_keyboard_view = PianoKeyboardView.new()
	_keyboard_view.name = "KeyboardGeometry"
	_piano_root.add_child(_keyboard_view)
	_keyboard_view.build(_profile, _layout)

	_falling_notes = FallingNotesView.new()
	_falling_notes.name = "FallingNotes"
	_piano_root.add_child(_falling_notes)

	var hit_zone := Node3D.new()
	hit_zone.name = "HitZone"
	hit_zone.position = Vector3(0.0, _falling_notes.hit_line_y, FallingNotesView.WHITE_NOTE_Z)
	_piano_root.add_child(hit_zone)
	var hand_vis := Node3D.new()
	hand_vis.name = "HandVisualizations"
	_piano_root.add_child(hand_vis)
	var score_ind := Node3D.new()
	score_ind.name = "ScoreIndicators"
	_piano_root.add_child(score_ind)


func _setup_timeline_and_engines() -> void:
	_timeline = DemoScore.build_timeline()

	_midi_engine = MidiInputEngine.new()
	_midi_engine.note_on.connect(_on_midi_note_on)
	_midi_engine.note_off.connect(_on_midi_note_off)

	# Native OpenXR provider is not implemented yet; the desktop simulator feeds
	# HandFrames directly into this engine (same contract as a live provider).
	_hand_tracking = PianoHandTrackingEngine.new(NullHandTrackingProvider.new())
	_contact_engine = PianoContactRecognitionEngine.new()
	_contact_engine.configure(_profile, _layout)

	_fusion = SensorFusionEngine.new()
	_audio_engine = AudioEngine.new(44100.0)
	_synth = _audio_engine.piano_synth
	_practice = PracticeSession.new()
	_gameplay = _practice.gameplay
	_configure_practice()


## In HYBRID sound mode the physical piano plays the right-hand main part while the
## headset plays the left-hand accompaniment, so the judged section is right-hand only.
func _effective_practice_hand() -> int:
	if _audio_engine != null and _audio_engine.get_mode() == OPVRTypes.SoundMode.HYBRID:
		return OPVRTypes.HandId.RIGHT
	return _practice_hand


func _practice_options() -> Dictionary:
	return {
		"fingering_mode": _gameplay.fingering_mode,
		"practice_hand": _effective_practice_hand(),
		"loop_enabled": _loop_enabled,
		"loop_start_us": DEMO_LOOP_START_US,
		"loop_end_us": DEMO_LOOP_END_US,
		"speed": float(SPEED_STEPS[_speed_index]),
		"metronome_enabled": _metronome_enabled,
		"bpm": DEMO_BPM,
		"beats_per_bar": 4,
	}


## Left-hand accompaniment for HYBRID mode (loop-sliced when looping).
func _build_accompaniment_timeline() -> MusicalTimeline:
	if _timeline == null:
		return null
	var left_hand: MusicalTimeline = _timeline.filter_by_hand(OPVRTypes.HandId.LEFT)
	if _loop_enabled:
		return left_hand.slice(DEMO_LOOP_START_US, DEMO_LOOP_END_US)
	return left_hand


## Rebuilds the session section timeline (hand filter + loop slice), updates the
## falling-note cascade to show exactly the judged notes and refreshes accompaniment.
func _configure_practice() -> void:
	var errors: PackedStringArray = _practice.configure(_timeline, _practice_options())
	if not errors.is_empty():
		push_error("Practice configuration failed: %s" % "; ".join(errors))
		return
	_falling_notes.set_timeline(_practice.section_timeline, _layout)
	if _audio_engine != null:
		_audio_engine.set_accompaniment_timeline(_build_accompaniment_timeline())


func _setup_audio() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "SynthPlayer"
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 44100.0
	generator.buffer_length = 0.2
	_audio_player.stream = generator
	add_child(_audio_player)
	_audio_player.play()
	_audio_playback = _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _setup_hud() -> void:
	if _xr_active:
		# Utility interface: small head-relative panel for quick controls. It never
		# owns or modifies the piano transform.
		_xr_hud = Label3D.new()
		_xr_hud.name = "UtilityHUD"
		_xr_hud.pixel_size = 0.0013
		_xr_hud.font_size = 28
		_xr_hud.width = 900.0
		_xr_hud.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_xr_hud.no_depth_test = true
		_xr_hud.outline_size = 8
		_xr_hud.position = Vector3(0.0, -0.26, -0.9)
		_xr_hud.modulate = Color(1.0, 0.97, 0.9, 0.95)
		if _xr_camera != null:
			_xr_camera.add_child(_xr_hud)
	else:
		_hud_layer = CanvasLayer.new()
		_hud_layer.name = "UtilityHUD"
		add_child(_hud_layer)
		var panel := PanelContainer.new()
		panel.name = "HudPanel"
		panel.position = Vector2(16.0, 16.0)
		panel.custom_minimum_size = Vector2(920.0, 0.0)
		_hud_layer.add_child(panel)
		_hud_label = Label.new()
		_hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hud_label.custom_minimum_size = Vector2(884.0, 0.0)
		_hud_label.add_theme_font_size_override("font_size", 16)
		panel.add_child(_hud_label)


# ---------------------------------------------------------------------------
# Song lifecycle
# ---------------------------------------------------------------------------


func _start_song(start_song_us: int = -1) -> void:
	_audio_playback = (
		_audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
		if _audio_player != null
		else null
	)
	_midi_engine.bind_backend(null)
	_fusion.reset()
	_hand_tracking.reset()
	_contact_engine.reset()
	_qwerty_down.clear()
	_sim_presses.clear()
	_active_highlights.clear()
	_highlights_dirty = true
	_finished = false
	_last_judgement_text = "-"
	_last_beat_text = ""
	var raw_us: int = Time.get_ticks_usec()
	if not _practice.start(raw_us, start_song_us):
		push_error("PracticeSession could not start (not configured).")
	var song_now: int = _practice.get_current_song_time(raw_us)
	_audio_engine.handle_clock_restart(song_now)
	_falling_notes.update_time(song_now)
	_update_hud(raw_us, song_now)


func _process(_delta: float) -> void:
	var ticks_us: int = Time.get_ticks_usec()
	var tick: Dictionary = _practice.tick(ticks_us)
	var song_us: int = int(tick["song_time_us"])
	if bool(tick["wrapped"]):
		_handle_loop_wrap(int(tick["pass_index"]), song_us)
	_audio_engine.sync_accompaniment(song_us)
	var beats: Array = tick["beats"]
	if not beats.is_empty():
		_on_metronome_beats(beats)
	if _selftest:
		_selftest_tick(song_us)
	if not _sim_presses.is_empty():
		_step_hand_simulation(song_us)
	_finished = bool(tick["finished"])
	if not _finished:
		var missed: Array[JudgementRecord] = _gameplay.advance_to(song_us)
		if not missed.is_empty():
			_apply_records(missed)
	_falling_notes.update_time(song_us)
	if _highlights_dirty:
		_keyboard_view.apply_highlights(_active_highlights)
		_highlights_dirty = false
	_pump_audio()
	_update_hud(ticks_us, song_us)


func _handle_loop_wrap(pass_index: int, song_us: int) -> void:
	# The session has already reset gameplay for the new pass. Release inputs and
	# recognition/audio state so a held note cannot leak across the loop boundary.
	_release_all_inputs()
	_fusion.reset()
	_audio_engine.handle_clock_restart(song_us)
	_qwerty_down.clear()
	_sim_presses.clear()
	_active_highlights.clear()
	_highlights_dirty = true
	_last_judgement_text = "Loop pass %d started" % (pass_index + 1)


func _on_metronome_beats(beats: Array) -> void:
	for entry in beats:
		if not (entry is Dictionary):
			continue
		var accent: bool = bool(entry["accent"])
		_audio_engine.play_metronome_click(accent)
		_last_beat_text = (
			"beat %d%s" % [int(entry["beat_in_bar"]) + 1, " (accent)" if accent else ""]
		)


# ---------------------------------------------------------------------------
# Input: QWERTY (desktop simulation of MIDI and of hand-contact tracking)
# ---------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	var code: int = (
		key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	)
	if key_event.pressed and not key_event.echo:
		_on_key_pressed(code)
	elif not key_event.pressed:
		_on_key_released(code)


func _song_time_now() -> int:
	if _practice == null:
		return 0
	return _practice.get_current_song_time(Time.get_ticks_usec())


func _on_key_pressed(code: int) -> void:
	match code:
		KEY_TAB:
			_toggle_input_mode()
			return
		KEY_F1:
			_toggle_sound_mode()
			return
		KEY_F2:
			_toggle_fingering_mode()
			return
		KEY_F3:
			_cycle_practice_hand()
			return
		KEY_F4:
			_toggle_loop()
			return
		KEY_F5:
			_start_song()
			return
		KEY_F6:
			_cycle_speed()
			return
		KEY_F7:
			_toggle_metronome()
			return
		KEY_F8:
			_toggle_piano_mute()
			return
		KEY_F9:
			_toggle_accompaniment_mute()
			return
		KEY_ESCAPE:
			_quit_game(0)
			return
	if not KEY_TO_MIDI.has(code) or _qwerty_down.has(code):
		return
	var midi_note: int = int(KEY_TO_MIDI[code])
	_qwerty_down[code] = midi_note
	var song_us: int = _song_time_now()
	if _input_mode == INPUT_MODE_MIDI:
		_midi_engine.ingest_raw_bytes(PackedByteArray([0x90, midi_note, 96]), song_us)
	else:
		var mapping: Array = (
			SIM_FINGER_BY_MIDI.get(midi_note, [OPVRTypes.HandId.RIGHT, OPVRTypes.FingerId.INDEX])
			as Array
		)
		_sim_presses[midi_note] = {
			"hand": int(mapping[0]),
			"finger": int(mapping[1]),
			"press_us": song_us,
			"release_us": -1,
		}


func _on_key_released(code: int) -> void:
	if not _qwerty_down.has(code):
		return
	var midi_note: int = int(_qwerty_down[code])
	_qwerty_down.erase(code)
	var song_us: int = _song_time_now()
	if _input_mode == INPUT_MODE_MIDI:
		_midi_engine.ingest_raw_bytes(PackedByteArray([0x80, midi_note, 0]), song_us)
	else:
		var entry: Variant = _sim_presses.get(midi_note, null)
		if entry is Dictionary and int((entry as Dictionary)["release_us"]) < 0:
			(entry as Dictionary)["release_us"] = song_us


func _release_all_inputs() -> void:
	var song_us: int = _song_time_now()
	for code in _qwerty_down.keys():
		var midi_note: int = int(_qwerty_down[code])
		if _input_mode == INPUT_MODE_MIDI:
			_midi_engine.ingest_raw_bytes(PackedByteArray([0x80, midi_note, 0]), song_us)
	for midi_note in _sim_presses.keys():
		var entry: Dictionary = _sim_presses[midi_note]
		if int(entry["release_us"]) < 0:
			entry["release_us"] = song_us
	_qwerty_down.clear()


func _toggle_input_mode() -> void:
	_release_all_inputs()
	if _input_mode == INPUT_MODE_MIDI:
		_input_mode = INPUT_MODE_HAND
	else:
		_input_mode = INPUT_MODE_MIDI
	_update_hud(Time.get_ticks_usec(), _song_time_now())


func _next_sound_mode(mode: int) -> int:
	var index: int = SOUND_MODE_CYCLE.find(mode)
	if index < 0:
		return OPVRTypes.SoundMode.VIRTUAL_PIANO
	return SOUND_MODE_CYCLE[(index + 1) % SOUND_MODE_CYCLE.size()]


## Applies a sound mode. Switching into or out of HYBRID changes the judged section
## (right-hand main part vs selected hands) and accompaniment schedule, so it restarts
## the section; VIRTUAL <-> PHYSICAL only affects audio output and does not restart.
func _set_sound_mode(mode: int) -> void:
	if _audio_engine == null:
		return
	var was_hybrid: bool = _audio_engine.get_mode() == OPVRTypes.SoundMode.HYBRID
	if not _audio_engine.set_mode(mode):
		return
	var is_hybrid: bool = mode == OPVRTypes.SoundMode.HYBRID
	if was_hybrid != is_hybrid:
		_configure_practice()
		_start_song()
	else:
		_update_hud(Time.get_ticks_usec(), _song_time_now())


func _toggle_sound_mode() -> void:
	_release_all_inputs()
	_set_sound_mode(_next_sound_mode(_audio_engine.get_mode()))


func _toggle_piano_mute() -> void:
	_audio_engine.set_piano_muted(not _audio_engine.is_piano_muted())
	_update_hud(Time.get_ticks_usec(), _song_time_now())


func _toggle_accompaniment_mute() -> void:
	_audio_engine.set_accompaniment_muted(not _audio_engine.is_accompaniment_muted())
	_update_hud(Time.get_ticks_usec(), _song_time_now())


func _toggle_fingering_mode() -> void:
	if _gameplay.fingering_mode == OPVRTypes.FingeringMode.FREE:
		_practice.set_fingering_mode(OPVRTypes.FingeringMode.GUIDANCE)
	else:
		_practice.set_fingering_mode(OPVRTypes.FingeringMode.FREE)
	_update_hud(Time.get_ticks_usec(), _song_time_now())


func _cycle_practice_hand() -> void:
	if _audio_engine.get_mode() == OPVRTypes.SoundMode.HYBRID:
		# HYBRID fixes the judged main part to the right hand so the left hand can be
		# played as headset accompaniment; leave HYBRID to choose other hand filters.
		_update_hud(Time.get_ticks_usec(), _song_time_now())
		return
	_release_all_inputs()
	var index: int = PRACTICE_HAND_STEPS.find(_practice_hand)
	_practice_hand = PRACTICE_HAND_STEPS[(index + 1) % PRACTICE_HAND_STEPS.size()]
	_apply_practice_change()


func _toggle_loop() -> void:
	_release_all_inputs()
	_loop_enabled = not _loop_enabled
	_apply_practice_change()


func _cycle_speed() -> void:
	_speed_index = (_speed_index + 1) % SPEED_STEPS.size()
	_practice.set_speed(float(SPEED_STEPS[_speed_index]), Time.get_ticks_usec())


func _toggle_metronome() -> void:
	_metronome_enabled = not _metronome_enabled
	_last_beat_text = ""
	_practice.set_metronome_enabled(_metronome_enabled)


## Rebuilds the practice section and restarts the song (hand/loop changes alter the
## judged section, so they restart; speed and metronome toggles apply live).
func _apply_practice_change() -> void:
	_configure_practice()
	_start_song()


# ---------------------------------------------------------------------------
# Contact simulation (desktop stand-in for an OpenXR hand tracking provider)
# ---------------------------------------------------------------------------


func _step_hand_simulation(song_us: int) -> void:
	var tips_by_hand: Dictionary = {}
	var done: Array[int] = []
	for midi_key in _sim_presses.keys():
		var midi_note: int = int(midi_key)
		var entry: Dictionary = _sim_presses[midi_key]
		var key: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(_layout, midi_note)
		if key == null:
			done.append(midi_note)
			continue
		var press_age_us: int = song_us - int(entry["press_us"])
		var descent: float = clampf(float(press_age_us) / float(SIM_DESCENT_US), 0.0, 1.0)
		var clearance: float = lerpf(SIM_HOVER_HEIGHT_M, SIM_CONTACT_CLEARANCE_M, descent)
		if int(entry["release_us"]) >= 0:
			var release_age_us: int = song_us - int(entry["release_us"])
			var lift: float = clampf(float(release_age_us) / float(SIM_LIFT_US), 0.0, 1.0)
			clearance = lerpf(SIM_CONTACT_CLEARANCE_M, SIM_HOVER_HEIGHT_M + 0.01, lift)
			if lift >= 1.0:
				done.append(midi_note)
		var z: float = key.center_z() if key.is_black else -0.04
		var tip := Vector3(key.center_x(), key.top_y + clearance, z)
		var hand_id: int = int(entry["hand"])
		var finger_id: int = int(entry["finger"])
		if not tips_by_hand.has(hand_id):
			tips_by_hand[hand_id] = {}
		(tips_by_hand[hand_id] as Dictionary)[finger_id] = tip

	var frame := HandFrame.new()
	frame.timestamp_us = song_us
	for hand_key in tips_by_hand.keys():
		var hand_id: int = int(hand_key)
		var hand := NormalizedHand.new(hand_id, song_us)
		hand.tracked = true
		var tips: Dictionary = tips_by_hand[hand_key]
		for finger_key in tips.keys():
			hand.set_fingertip(int(finger_key), tips[finger_key] as Vector3)
		frame.set_hand(hand)
	_hand_tracking.ingest_frame(frame)
	var events: Array[NoteDetection] = _contact_engine.evaluate(frame, song_us)
	if not events.is_empty():
		_ingest_fused(_fusion.ingest_many(events))
	for midi_note in done:
		_sim_presses.erase(midi_note)


# ---------------------------------------------------------------------------
# Fusion -> gameplay / audio / visuals
# ---------------------------------------------------------------------------


func _on_midi_note_on(detection: NoteDetection) -> void:
	_ingest_fused(_fusion.ingest(detection))


func _on_midi_note_off(detection: NoteDetection) -> void:
	_ingest_fused(_fusion.ingest(detection))


func _highlight_color(hand_id: int) -> Color:
	return PianoKeyboardView.COLOR_ACTIVE_BY_HAND.get(
		hand_id, PianoKeyboardView.DEFAULT_HIGHLIGHT_COLOR
	)


func _ingest_fused(events: Array[NoteDetection]) -> void:
	for det in events:
		match det.event_type:
			OPVRTypes.NoteEventType.NOTE_ON:
				_active_highlights[det.midi_note] = _highlight_color(det.hand_id)
				_highlights_dirty = true
				_audio_engine.handle_detection(det)
			OPVRTypes.NoteEventType.NOTE_OFF:
				_active_highlights.erase(det.midi_note)
				_highlights_dirty = true
				_audio_engine.handle_detection(det)
			OPVRTypes.NoteEventType.FINGER_ASSIGNED:
				if det.has_finger() and _active_highlights.has(det.midi_note):
					_active_highlights[det.midi_note] = _highlight_color(det.hand_id)
					_highlights_dirty = true
			_:
				pass
		var records: Array[JudgementRecord] = _gameplay.process_detection(det)
		if not records.is_empty():
			_apply_records(records)


func _apply_records(records: Array[JudgementRecord]) -> void:
	# Note ids belong to the active practice section timeline (renumbered by hand
	# filtering / loop slicing), not necessarily the source timeline.
	var active_timeline: MusicalTimeline = _gameplay.get_timeline()
	for rec in records:
		var note: ScoreNote = (
			active_timeline.get_note(rec.note_id) if active_timeline != null else null
		)
		var required_text: String = ""
		if note != null and note.has_required_fingering():
			required_text = " req " + OPVRTypes.finger_label(note.hand_id, note.finger_id)
		var status_text: String = OPVRTypes.status_name(rec.detection_status)
		if rec.provisional:
			status_text += " (provisional)"
		_last_judgement_text = (
			"%s  midi %d  err %+.0f ms  %s  %s%s  [%s]"
			% [
				OPVRTypes.grade_name(rec.grade),
				rec.midi_note,
				float(rec.timing_error_us) / 1000.0,
				OPVRTypes.finger_label(rec.hand_id, rec.finger_id),
				OPVRTypes.finger_match_name(rec.finger_match),
				required_text,
				status_text,
			]
		)


# ---------------------------------------------------------------------------
# Audio pump & HUD
# ---------------------------------------------------------------------------


func _pump_audio() -> void:
	if _audio_playback == null:
		return
	var guard: int = 0
	while guard < 16:
		var frames_available: int = _audio_playback.get_frames_available()
		if frames_available <= 0:
			break
		var chunk: int = mini(frames_available, 512)
		var stereo: PackedVector2Array = _audio_engine.render_stereo(chunk)
		if not _audio_playback.push_buffer(stereo):
			break
		guard += 1


func _update_hud(_ticks_us: int, song_us: int) -> void:
	if _hud_label == null and _xr_hud == null:
		return
	var stats: Dictionary = _gameplay.get_stats()
	var input_text: String = (
		"MIDI simulation (QWERTY -> raw MIDI bytes)"
		if _input_mode == INPUT_MODE_MIDI
		else "Hand contact simulation (estimated)"
	)
	var sound_mode: int = _audio_engine.get_mode()
	var sound_text: String = "Virtual piano synth"
	if sound_mode == OPVRTypes.SoundMode.PHYSICAL_PIANO:
		sound_text = "Physical piano (headset piano muted)"
	elif sound_mode == OPVRTypes.SoundMode.HYBRID:
		sound_text = "Hybrid (RH main on physical piano + LH accompaniment in headset)"
	var mute_tags: Array[String] = []
	if _audio_engine.is_piano_muted():
		mute_tags.append("piano output MUTED")
	if _audio_engine.is_accompaniment_muted():
		mute_tags.append("accompaniment MUTED")
	if not mute_tags.is_empty():
		sound_text += " [" + ", ".join(mute_tags) + "]"
	var fingering_text: String = (
		"Free fingering"
		if _gameplay.fingering_mode == OPVRTypes.FingeringMode.FREE
		else "Finger guidance"
	)
	var hand_text: String = "both hands"
	if sound_mode == OPVRTypes.SoundMode.HYBRID:
		hand_text = "right hand (hybrid main; left hand = headset accompaniment)"
	elif _practice_hand == OPVRTypes.HandId.LEFT:
		hand_text = "left hand only"
	elif _practice_hand == OPVRTypes.HandId.RIGHT:
		hand_text = "right hand only"
	var loop_text: String = "off"
	if _loop_enabled:
		loop_text = (
			"%.1f-%.1f s (pass %d)"
			% [
				float(DEMO_LOOP_START_US) / 1000000.0,
				float(DEMO_LOOP_END_US) / 1000000.0,
				_practice.get_pass_index() + 1
			]
		)
	var metronome_text: String = "off"
	if _metronome_enabled:
		metronome_text = "ON %d BPM" % int(DEMO_BPM)
		if not _last_beat_text.is_empty():
			metronome_text += "  " + _last_beat_text
	var practice_line: String = (
		"Practice: %s  |  Loop A/B: %s  |  Speed: %.2fx  |  Metronome: %s"
		% [hand_text, loop_text, _practice.speed, metronome_text]
	)
	var status_line: String = (
		"Finished - press F5 to restart"
		if _finished
		else "Playing (song t = %+.1f s)" % (float(song_us) / 1000000.0)
	)
	var summary: String = (
		"Score %.1f%%  Total %d  Combo %d (max %d)  P/G/Good/Miss %d/%d/%d/%d  Judged %d/%d"
		% [
			float(stats.get("accuracy", 0.0)) * 100.0,
			int(stats.get("total_score", 0)),
			int(stats.get("combo", 0)),
			int(stats.get("max_combo", 0)),
			int(stats.get("perfect_count", 0)),
			int(stats.get("great_count", 0)),
			int(stats.get("good_count", 0)),
			int(stats.get("miss_count", 0)),
			int(stats.get("judged_count", 0)),
			int(stats.get("total_notes", 0)),
		]
	)
	if _xr_active:
		if _xr_hud != null:
			_xr_hud.text = (
				"OpenPianoVR prototype (%s)\nInput: %s  |  Sound: %s  |  %s\n%s\n%s\nLast: %s\n%s"
				% [
					"XR" if _xr_active else "Desktop",
					input_text,
					sound_text,
					fingering_text,
					practice_line,
					summary,
					_last_judgement_text,
					status_line,
				]
			)
		return
	if _hud_label != null:
		var range_text: String = (
			"%s (%s-%s, %d keys)"
			% [
				_profile.display_name,
				_midi_name(_profile.low_midi),
				_midi_name(_profile.high_midi),
				_profile.key_count()
			]
		)
		_hud_label.text = (
			"\n"
			. join(
				[
					(
						"OpenPianoVR - vertical slice prototype  |  %s"
						% ("OpenXR active" if _xr_active else "Desktop preview (no XR runtime)")
					),
					(
						"Piano: %s  |  World-locked anchor: %s (%s)"
						% [
							range_text,
							_anchor.get_reference_space_mode(),
							"world-locked" if _anchor.is_world_locked() else "NOT locked"
						]
					),
					"Input: %s  |  Sound: %s  |  %s" % [input_text, sound_text, fingering_text],
					practice_line,
					summary,
					"Last: %s" % _last_judgement_text,
					status_line,
					"QWERTY notes: Z S X D C V G B H N J M (C3-B3)  /  Q 2 W 3 E R 5 T 6 Y 7 U I 9 O 0 P (C4-E5)",
					"Tab: input | F1: sound (virtual/physical-muted/hybrid) | F2: fingering | F3: practice hand",
					"F4: loop A/B | F5: restart | F6: speed | F7: metronome | F8: mute piano | F9: mute accomp.",
					"Esc: quit | F3 is ignored in HYBRID mode (main part fixed to right hand)",
					LEAD_IN_TEXT,
				]
			)
		)


static func _midi_name(midi_note: int) -> String:
	var names: Array[String] = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
	var octave: int = int(floor(float(midi_note) / 12.0)) - 1
	return "%s%d" % [names[posmod(midi_note, 12)], octave]


# --- Accessors used by automated smoke tests / future UI ---


func get_profile() -> PianoProfile:
	return _profile


func get_timeline() -> MusicalTimeline:
	return _timeline


func get_anchor() -> PianoWorldAnchor:
	return _anchor


func get_keyboard_view() -> PianoKeyboardView:
	return _keyboard_view


func get_falling_notes_view() -> FallingNotesView:
	return _falling_notes


func get_practice_session() -> PracticeSession:
	return _practice


func get_gameplay_engine() -> GameplayEngine:
	return _gameplay


func get_hand_tracking_engine() -> PianoHandTrackingEngine:
	return _hand_tracking


func get_fusion_engine() -> SensorFusionEngine:
	return _fusion


func get_synth() -> PianoSynth:
	return _synth


func get_audio_engine() -> AudioEngine:
	return _audio_engine


func is_xr_active() -> bool:
	return _xr_active


# ---------------------------------------------------------------------------
# Scripted self-test (headless end-to-end smoke test)
# ---------------------------------------------------------------------------


func _selftest_tick(song_us: int) -> void:
	while _selftest_step < SELFTEST_STEPS.size():
		var step: Dictionary = SELFTEST_STEPS[_selftest_step]
		if song_us < int(step["at"]):
			break
		_selftest_step += 1
		_selftest_execute(step)


func _selftest_execute(step: Dictionary) -> void:
	match str(step["action"]):
		"press":
			for key in step["keys"]:
				_on_key_pressed(int(key))
		"release":
			for key in step["keys"]:
				_on_key_released(int(key))
		"toggle_input":
			_toggle_input_mode()
		"toggle_sound":
			_toggle_sound_mode()
		"check_midi":
			_selftest_check_midi()
		"check_hand":
			_selftest_check_hand()
		"check_silent":
			_selftest_check_silent()
		"finish":
			_selftest_finish()


func _selftest_expect(condition: bool, message: String) -> void:
	if not condition:
		_selftest_failures.append(message)
		print("[SELFTEST] FAIL: %s" % message)


func _selftest_count_hits(source: int, status: int) -> int:
	var count: int = 0
	for rec in _gameplay.get_records_in_order():
		if rec.is_hit() and rec.detection_source == source and rec.detection_status == status:
			count += 1
	return count


func _selftest_check_midi() -> void:
	var stats: Dictionary = _gameplay.get_stats()
	_selftest_expect(_input_mode == INPUT_MODE_MIDI, "should be in MIDI simulation mode")
	_selftest_expect(
		int(stats["judged_count"]) == 6,
		"MIDI phase: expected 6 judged notes, got %d" % int(stats["judged_count"])
	)
	_selftest_expect(
		int(stats["confirmed_hit_count"]) == 6,
		"MIDI phase: expected 6 confirmed hits, got %d" % int(stats["confirmed_hit_count"])
	)
	_selftest_expect(
		int(stats["perfect_count"]) == 6,
		"MIDI phase: expected 6 PERFECT hits, got %d" % int(stats["perfect_count"])
	)
	_selftest_expect(
		int(stats["miss_count"]) == 0,
		"MIDI phase: no misses expected, got %d" % int(stats["miss_count"])
	)
	_selftest_expect(int(stats["extra_note_count"]) == 0, "MIDI phase: no extra notes expected")
	_selftest_expect(
		int(stats["combo"]) == 6, "MIDI phase: combo should be 6, got %d" % int(stats["combo"])
	)
	_selftest_expect(
		_synth.is_active(), "MIDI phase: virtual piano synth should have active voices"
	)
	print("[SELFTEST] MIDI phase: %s" % str(stats))


func _selftest_check_hand() -> void:
	var stats: Dictionary = _gameplay.get_stats()
	var hand_hits: int = _selftest_count_hits(
		OPVRTypes.DetectionSource.HAND_CONTACT, OPVRTypes.DetectionStatus.ESTIMATED
	)
	_selftest_expect(_input_mode == INPUT_MODE_HAND, "should be in hand-contact simulation mode")
	_selftest_expect(
		hand_hits == 3, "hand phase: expected 3 estimated hand hits, got %d" % hand_hits
	)
	_selftest_expect(
		int(stats["provisional_count"]) == 3,
		"hand phase: 3 provisional notes expected, got %d" % int(stats["provisional_count"])
	)
	_selftest_expect(
		int(stats["miss_count"]) == 0,
		"hand phase: no misses expected, got %d" % int(stats["miss_count"])
	)
	print(
		(
			"[SELFTEST] hand phase: hand_hits=%d provisional=%d score=%.1f%%"
			% [hand_hits, int(stats["provisional_count"]), float(stats["accuracy"]) * 100.0]
		)
	)


func _selftest_check_silent() -> void:
	var hand_hits: int = _selftest_count_hits(
		OPVRTypes.DetectionSource.HAND_CONTACT, OPVRTypes.DetectionStatus.ESTIMATED
	)
	_selftest_expect(
		_audio_engine.get_mode() == OPVRTypes.SoundMode.PHYSICAL_PIANO,
		"should be in physical (muted) sound mode"
	)
	_selftest_expect(
		hand_hits == 5, "muted phase: expected 5 estimated hand hits total, got %d" % hand_hits
	)
	_selftest_expect(not _synth.is_active(), "muted phase: piano synthesizer must stay silent")
	_selftest_expect(not _audio_engine.is_active(), "muted phase: all audio outputs stay silent")
	print(
		(
			"[SELFTEST] muted phase: hand_hits=%d synth_active=%s"
			% [hand_hits, str(_synth.is_active())]
		)
	)


func _selftest_finish() -> void:
	_selftest_expect(
		int(_gameplay.get_stats()["miss_count"]) == 0, "finish: no misses expected before 7.35 s"
	)
	_toggle_fingering_mode()
	_selftest_expect(
		_gameplay.fingering_mode == OPVRTypes.FingeringMode.GUIDANCE,
		"F2 should switch to guidance mode"
	)
	_start_song()
	_selftest_expect(
		int(_gameplay.get_stats()["judged_count"]) == 0, "restart should clear judgements"
	)
	_selftest_expect(
		_gameplay.get_pending_note_ids().size() == _timeline.note_count(),
		"restart should reset all notes to pending"
	)
	_selftest_expect(
		_gameplay.fingering_mode == OPVRTypes.FingeringMode.GUIDANCE,
		"restart should keep selected fingering mode"
	)
	# Practice controls smoke: F7 metronome, F4 loop A/B, F3 practice hand, F6 speed.
	_toggle_metronome()
	_selftest_expect(
		_metronome_enabled and _practice.metronome.enabled, "F7 should enable the metronome"
	)
	_toggle_loop()
	_selftest_expect(_loop_enabled and _practice.loop_enabled, "F4 should enable loop A/B")
	_selftest_expect(
		_practice.section_timeline.note_count() == 12,
		"loop 4.0-8.0 s should hold 12 notes, got %d" % _practice.section_timeline.note_count()
	)
	_cycle_practice_hand()
	_selftest_expect(_practice_hand == OPVRTypes.HandId.LEFT, "F3 should select left-hand practice")
	_selftest_expect(
		_practice.section_timeline.note_count() == 4,
		(
			"left hand inside the loop should hold 4 notes, got %d"
			% _practice.section_timeline.note_count()
		)
	)
	_cycle_practice_hand()
	_selftest_expect(
		_practice_hand == OPVRTypes.HandId.RIGHT, "F3 should cycle to right-hand practice"
	)
	_selftest_expect(
		_practice.section_timeline.note_count() == 8,
		(
			"right hand inside the loop should hold 8 notes, got %d"
			% _practice.section_timeline.note_count()
		)
	)
	_cycle_practice_hand()
	_selftest_expect(_practice_hand == 0, "F3 should cycle back to both hands")
	_toggle_loop()
	_selftest_expect(
		not _loop_enabled and _practice.section_timeline.note_count() == _timeline.note_count(),
		"loop off should restore all notes"
	)
	_cycle_speed()
	_selftest_expect(
		absf(_practice.speed - 0.75) < 0.0001,
		"F6 should select 0.75x speed, got %.2f" % _practice.speed
	)
	_cycle_speed()
	_cycle_speed()
	_cycle_speed()
	_selftest_expect(absf(_practice.speed - 1.0) < 0.0001, "F6 should cycle back to 1.0x speed")
	_toggle_metronome()
	_selftest_expect(not _metronome_enabled, "F7 should disable the metronome again")
	# Sound modes: HYBRID fixes the judged main part to the right hand and schedules
	# the left-hand accompaniment in the headset.
	_set_sound_mode(OPVRTypes.SoundMode.HYBRID)
	_selftest_expect(
		_audio_engine.get_mode() == OPVRTypes.SoundMode.HYBRID, "HYBRID mode should be active"
	)
	_selftest_expect(
		_practice.section_timeline.note_count() == 16,
		(
			"HYBRID should judge the 16 right-hand melody notes, got %d"
			% _practice.section_timeline.note_count()
		)
	)
	var accompaniment: MusicalTimeline = _audio_engine.get_accompaniment_timeline()
	_selftest_expect(
		accompaniment != null and accompaniment.note_count() == 8,
		"HYBRID accompaniment should hold the 8 left-hand bass notes"
	)
	_selftest_expect(not _synth.is_active(), "HYBRID must not synthesize physical-piano notes")
	# Leaving hybrid restores both hands and stops accompaniment.
	_set_sound_mode(OPVRTypes.SoundMode.VIRTUAL_PIANO)
	_selftest_expect(
		_audio_engine.get_mode() == OPVRTypes.SoundMode.VIRTUAL_PIANO,
		"VIRTUAL mode should be active"
	)
	_selftest_expect(
		_practice.section_timeline.note_count() == _timeline.note_count(),
		"leaving HYBRID should restore all 24 notes"
	)
	_selftest_expect(
		not _audio_engine.accompaniment_synth.is_active(),
		"leaving HYBRID should stop accompaniment"
	)
	# F8/F9 independent output mutes.
	_toggle_piano_mute()
	_selftest_expect(_audio_engine.is_piano_muted(), "F8 should mute piano output")
	_toggle_piano_mute()
	_selftest_expect(not _audio_engine.is_piano_muted(), "F8 should unmute piano output")
	_toggle_accompaniment_mute()
	_selftest_expect(_audio_engine.is_accompaniment_muted(), "F9 should mute accompaniment output")
	_toggle_accompaniment_mute()
	_selftest_expect(
		not _audio_engine.is_accompaniment_muted(), "F9 should unmute accompaniment output"
	)
	if _selftest_failures.is_empty():
		print(
			"[SELFTEST] PASS: MIDI, hand-contact, muted, practice and sound-mode pipelines verified end-to-end."
		)
		_quit_game(0)
	else:
		print("[SELFTEST] FAILED with %d issue(s)." % _selftest_failures.size())
		_quit_game(1)
