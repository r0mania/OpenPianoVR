class_name PracticeSession
extends RefCounted
## Coordinates a practice run: section selection (hand filter, A/B loop), playback
## speed, pause/resume, metronome cues, loop restarts and the gameplay judge.
##
## Time domains:
## - raw time: monotonic host microseconds passed in by the caller (Time.get_ticks_usec()).
## - song time: microseconds on the musical timeline (absolute note times, e.g. 4.0 s).
##   song(t) = anchor_song + floor((t - anchor_raw) * speed).
## When looping, song time is confined to [loop_start_us, loop_end_us): reaching
## loop_end wraps to loop_start, resets gameplay for the next pass and appends the
## finished pass statistics to `pass_stats`.
##
## GameplayEngine keeps judging on absolute song timestamps; the session only remaps
## time and resets per pass. Hand filtering and slicing produce a new section timeline
## with notes copied and ids renumbered (the source timeline is never mutated).

signal loop_restarted(pass_index: int, previous_stats: Dictionary)
signal beat(beat_index: int, accent: bool, song_time_us: int)
signal finished

const MIN_SPEED := 0.25
const MAX_SPEED := 2.0
const DEFAULT_FINISH_TAIL_US := 2500000
const HAND_BOTH := 0

var source_timeline: MusicalTimeline = null
var section_timeline: MusicalTimeline = null
var gameplay: GameplayEngine = GameplayEngine.new()
var metronome: Metronome = Metronome.new()
## Statistics snapshots of completed loop passes (most recent last).
var pass_stats: Array[Dictionary] = []

var fingering_mode: int = OPVRTypes.FingeringMode.FREE
## 0 = both hands, otherwise OPVRTypes.HandId.LEFT / RIGHT.
var practice_hand: int = HAND_BOTH
var loop_enabled: bool = false
var loop_start_us: int = 0
var loop_end_us: int = 0
var speed: float = 1.0
var finish_tail_us: int = DEFAULT_FINISH_TAIL_US

var _configured: bool = false
var _playing: bool = false
var _paused: bool = false
var _finished: bool = false
var _pass_index: int = 0
var _anchor_raw_us: int = 0
var _anchor_song_us: int = 0
var _last_song_us: int = -1

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------


## Configures the session from a source timeline and an options dictionary.
## Supported keys: fingering_mode, practice_hand, loop_enabled, loop_start_us,
## loop_end_us, speed, metronome_enabled, bpm, beats_per_bar, finish_tail_us.
## Returns validation errors; on error the session is left unconfigured.
func configure(source: MusicalTimeline, options: Dictionary = {}) -> PackedStringArray:
	var errors := PackedStringArray()
	if source == null:
		errors.append("Source timeline is required.")
	var p_fingering: int = int(options.get("fingering_mode", OPVRTypes.FingeringMode.FREE))
	if (
		p_fingering != OPVRTypes.FingeringMode.FREE
		and p_fingering != OPVRTypes.FingeringMode.GUIDANCE
	):
		errors.append("fingering_mode must be FREE (1) or GUIDANCE (2).")
	var p_hand: int = int(options.get("practice_hand", HAND_BOTH))
	if p_hand != HAND_BOTH and p_hand != OPVRTypes.HandId.LEFT and p_hand != OPVRTypes.HandId.RIGHT:
		errors.append("practice_hand must be 0 (both), LEFT (1) or RIGHT (2).")
	var p_speed: float = float(options.get("speed", 1.0))
	if is_nan(p_speed) or is_inf(p_speed) or p_speed < MIN_SPEED or p_speed > MAX_SPEED:
		errors.append("speed must be within %.2f..%.2f." % [MIN_SPEED, MAX_SPEED])
	var p_loop_enabled: bool = bool(options.get("loop_enabled", false))
	var p_loop_start: int = int(options.get("loop_start_us", 0))
	var p_loop_end: int = int(options.get("loop_end_us", 0))
	if p_loop_enabled:
		if p_loop_start < 0:
			errors.append("loop_start_us must not be negative.")
		if p_loop_end <= p_loop_start:
			errors.append("loop_end_us must be greater than loop_start_us.")
	var p_metronome_enabled: bool = bool(options.get("metronome_enabled", false))
	var p_bpm: float = float(options.get("bpm", 120.0))
	if is_nan(p_bpm) or is_inf(p_bpm) or p_bpm < Metronome.MIN_BPM or p_bpm > Metronome.MAX_BPM:
		errors.append("bpm must be within %.0f..%.0f." % [Metronome.MIN_BPM, Metronome.MAX_BPM])
	var p_beats_per_bar: int = int(options.get("beats_per_bar", 4))
	if p_beats_per_bar < 1 or p_beats_per_bar > 32:
		errors.append("beats_per_bar must be within 1..32.")
	var p_tail: int = int(options.get("finish_tail_us", DEFAULT_FINISH_TAIL_US))
	if p_tail < 0:
		errors.append("finish_tail_us must not be negative.")
	if not errors.is_empty():
		_configured = false
		source_timeline = null
		section_timeline = null
		_reset_clock()
		return errors

	source_timeline = source
	fingering_mode = p_fingering
	practice_hand = p_hand
	loop_enabled = p_loop_enabled
	loop_start_us = p_loop_start
	loop_end_us = p_loop_end
	speed = clampf(p_speed, MIN_SPEED, MAX_SPEED)
	finish_tail_us = p_tail
	metronome.set_bpm(p_bpm)
	metronome.beats_per_bar = clampi(p_beats_per_bar, 1, 32)
	metronome.enabled = p_metronome_enabled
	metronome.grid_origin_us = p_loop_start if p_loop_enabled else 0
	var filtered: MusicalTimeline = source.filter_by_hand(practice_hand)
	section_timeline = filtered.slice(p_loop_start, p_loop_end) if p_loop_enabled else filtered
	_configured = true
	_reset_clock()
	gameplay.setup(section_timeline, fingering_mode)
	return errors


func is_configured() -> bool:
	return _configured


func _reset_clock() -> void:
	_playing = false
	_paused = false
	_finished = false
	_pass_index = 0
	_anchor_raw_us = 0
	_anchor_song_us = 0
	_last_song_us = -1
	pass_stats.clear()


func loop_length_us() -> int:
	if loop_end_us > loop_start_us:
		return loop_end_us - loop_start_us
	return 0


func section_end_us() -> int:
	if section_timeline == null:
		return 0
	return section_timeline.duration_us()


# ---------------------------------------------------------------------------
# Lifecycle and runtime controls
# ---------------------------------------------------------------------------


## Starts (or restarts) playback. When looping, playback begins at loop_start_us.
## Otherwise `start_song_us` selects the starting song position (default 0).
## Returns false if the session is not configured.
func start(raw_now_us: int, start_song_us: int = -1) -> bool:
	if not _configured:
		return false
	gameplay.setup(section_timeline, fingering_mode)
	pass_stats.clear()
	_pass_index = 0
	_finished = false
	_paused = false
	_playing = true
	var start_us: int = start_song_us if start_song_us >= 0 else 0
	if loop_enabled and loop_length_us() > 0:
		start_us = loop_start_us
		metronome.grid_origin_us = loop_start_us
	else:
		metronome.grid_origin_us = 0
	_anchor_raw_us = raw_now_us
	_anchor_song_us = start_us
	_last_song_us = start_us - 1
	return true


func restart(raw_now_us: int) -> bool:
	return start(raw_now_us)


## Advances playback and returns:
## { song_time_us, wrapped, wraps, beats, finished, playing, paused, pass_index }
## `beats` holds click events for the elapsed interval (see Metronome.beats_between).
func tick(raw_now_us: int) -> Dictionary:
	var result: Dictionary = {
		"song_time_us": _anchor_song_us,
		"wrapped": false,
		"wraps": 0,
		"beats": [],
		"finished": _finished,
		"playing": _playing,
		"paused": _paused,
		"pass_index": _pass_index,
	}
	if not _configured or not _playing:
		return result
	if _paused:
		return result
	var elapsed_us: int = maxi(0, raw_now_us - _anchor_raw_us)
	var raw_song_us: int = _anchor_song_us + int(floor(float(elapsed_us) * speed))

	if loop_enabled and loop_length_us() > 0 and raw_song_us >= loop_end_us:
		return _handle_loop_wrap(raw_now_us, raw_song_us, result)

	var beats: Array = metronome.beats_between(_last_song_us, raw_song_us)
	_last_song_us = raw_song_us
	result["song_time_us"] = raw_song_us
	result["beats"] = beats
	_emit_beats(beats)
	if not loop_enabled and _is_finished_at(raw_song_us):
		_finished = true
		_playing = false
		_anchor_song_us = raw_song_us
		_anchor_raw_us = raw_now_us
		result["finished"] = true
		result["playing"] = false
		finished.emit()
	return result


func _handle_loop_wrap(raw_now_us: int, raw_song_us: int, result: Dictionary) -> Dictionary:
	var length_us: int = loop_length_us()
	var overflow_us: int = raw_song_us - loop_start_us
	var wrapped_us: int = loop_start_us + (overflow_us % length_us)
	var wraps: int = 1 + int(float(raw_song_us - loop_end_us) / float(length_us))
	var previous_stats: Dictionary = gameplay.get_stats()
	pass_stats.append(previous_stats)
	_pass_index += wraps

	var beats: Array[Dictionary] = []
	# Beats before the wrap belong to the ending pass; a beat exactly at loop_end is
	# replaced by the restarted grid (beat 0 at loop_start when the loop is bar-aligned).
	if loop_end_us - 1 > _last_song_us:
		beats.append_array(metronome.beats_between(_last_song_us, loop_end_us - 1))
	# The new pass starts now at wrapped_us; include beat 0 at loop_start when reached.
	beats.append_array(metronome.beats_between(loop_start_us - 1, wrapped_us))

	_anchor_raw_us = raw_now_us
	_anchor_song_us = wrapped_us
	_last_song_us = wrapped_us
	gameplay.reset()

	result["song_time_us"] = wrapped_us
	result["wrapped"] = true
	result["wraps"] = wraps
	result["pass_index"] = _pass_index
	result["beats"] = beats
	_emit_beats(beats)
	loop_restarted.emit(_pass_index, previous_stats)
	return result


func _emit_beats(beats: Array) -> void:
	for entry in beats:
		if entry is Dictionary:
			beat.emit(int(entry["index"]), bool(entry["accent"]), int(entry["time_us"]))


func _is_finished_at(song_us: int) -> bool:
	if song_us <= section_end_us() + finish_tail_us:
		return false
	return gameplay.get_pending_note_ids().is_empty()


func pause(raw_now_us: int) -> void:
	if not _configured or not _playing or _paused:
		return
	var current: Dictionary = tick(raw_now_us)
	if not _playing:
		return
	_anchor_song_us = int(current["song_time_us"])
	_anchor_raw_us = raw_now_us
	_paused = true


func resume(raw_now_us: int) -> void:
	if not _configured or not _playing or not _paused:
		return
	_anchor_raw_us = raw_now_us
	_paused = false


## Changes playback speed while preserving the current song position.
## Returns the effective (clamped) speed.
func set_speed(new_speed: float, raw_now_us: int) -> float:
	if is_nan(new_speed) or is_inf(new_speed):
		return speed
	var clamped: float = clampf(new_speed, MIN_SPEED, MAX_SPEED)
	if _configured and _playing and not _paused and not _finished:
		var current: Dictionary = tick(raw_now_us)
		if _playing and not _paused:
			_anchor_song_us = int(current["song_time_us"])
			_anchor_raw_us = raw_now_us
			_last_song_us = _anchor_song_us
	speed = clamped
	return speed


## Updates the fingering mode for future judging and recomputes existing records.
func set_fingering_mode(mode: int) -> void:
	if mode != OPVRTypes.FingeringMode.FREE and mode != OPVRTypes.FingeringMode.GUIDANCE:
		return
	fingering_mode = mode
	gameplay.set_fingering_mode(mode)


func set_metronome_enabled(enabled: bool) -> void:
	metronome.enabled = enabled


## Side-effect-free current song position (wrapped into the loop when looping).
func get_current_song_time(raw_now_us: int) -> int:
	if not _configured or not _playing or _paused:
		return _anchor_song_us
	var elapsed_us: int = maxi(0, raw_now_us - _anchor_raw_us)
	var song_us: int = _anchor_song_us + int(floor(float(elapsed_us) * speed))
	if loop_enabled and loop_length_us() > 0 and song_us >= loop_end_us:
		song_us = loop_start_us + ((song_us - loop_start_us) % loop_length_us())
	return song_us


func process_detection(detection: NoteDetection) -> Array[JudgementRecord]:
	return gameplay.process_detection(detection)


func is_playing() -> bool:
	return _playing


func is_paused() -> bool:
	return _paused


func is_finished() -> bool:
	return _finished


func get_pass_index() -> int:
	return _pass_index


func get_pass_stats() -> Array[Dictionary]:
	return pass_stats.duplicate(true)
