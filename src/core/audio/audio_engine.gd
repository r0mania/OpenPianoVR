class_name AudioEngine
extends RefCounted
## Sound-mode and output-mix coordinator for OpenPianoVR.
##
## Sound modes (OPVRTypes.SoundMode):
## - VIRTUAL_PIANO: player notes are synthesized by the headset piano synth.
## - PHYSICAL_PIANO: the physical piano supplies the sound; player notes are never
##   synthesized by the headset (no accidental duplication). Switching into this mode
##   cancels any sounding headset piano voices.
## - HYBRID: the physical piano plays the main part (player notes are not synthesized);
##   the headset plays a scheduled accompaniment timeline (accompaniment_synth).
##
## Output components (piano_synth, accompaniment_synth, click_synth) are independent
## PianoSynth instances with separate gain and mute controls. Recognition/input engines
## never go through AudioEngine, so muting output cannot affect note recognition.
## The metronome click is a practice cue independent of the sound mode and piano/accompaniment
## mutes. This is still the placeholder wavetable synth; the AudioEngine contract isolates
## it from future SoundFont/sampler engines (ADR-0008).

const CLICK_ACCENT_MIDI := 110
const CLICK_NORMAL_MIDI := 109
const CLICK_ACCENT_VELOCITY := 118
const CLICK_NORMAL_VELOCITY := 82
const DEFAULT_ACCOMPANIMENT_VELOCITY := 72

var piano_synth: PianoSynth
var accompaniment_synth: PianoSynth
var click_synth: PianoSynth

var piano_gain: float = 1.0
var accompaniment_gain: float = 0.8
var click_gain: float = 0.7
var master_gain: float = 1.0

var _mode: int = OPVRTypes.SoundMode.VIRTUAL_PIANO
var _piano_muted: bool = false
var _accompaniment_muted: bool = false
var _accompaniment_timeline: MusicalTimeline = null
var _accompaniment_cursor: int = 0
var _accompaniment_active: Array[Dictionary] = []
var _accompaniment_started: bool = false
var _accompaniment_last_us: int = -1


func _init(p_sample_rate: float = 44100.0) -> void:
	piano_synth = PianoSynth.new(p_sample_rate)
	accompaniment_synth = PianoSynth.new(p_sample_rate)
	click_synth = PianoSynth.new(p_sample_rate)


# ---------------------------------------------------------------------------
# Mode and mix controls
# ---------------------------------------------------------------------------


func get_mode() -> int:
	return _mode


func set_mode(mode: int) -> bool:
	if (
		mode != OPVRTypes.SoundMode.VIRTUAL_PIANO
		and mode != OPVRTypes.SoundMode.PHYSICAL_PIANO
		and mode != OPVRTypes.SoundMode.HYBRID
	):
		return false
	if mode == _mode:
		return true
	var previous: int = _mode
	_mode = mode
	if previous == OPVRTypes.SoundMode.VIRTUAL_PIANO:
		# Leaving virtual mode: never leave synthesized player notes ringing.
		piano_synth.all_notes_off()
	if previous == OPVRTypes.SoundMode.HYBRID or mode != OPVRTypes.SoundMode.HYBRID:
		_stop_accompaniment()
	return true


func is_piano_muted() -> bool:
	return _piano_muted


func set_piano_muted(muted: bool) -> void:
	if muted and not _piano_muted:
		piano_synth.all_notes_off()
	_piano_muted = muted


func is_accompaniment_muted() -> bool:
	return _accompaniment_muted


func set_accompaniment_muted(muted: bool) -> void:
	if muted and not _accompaniment_muted:
		accompaniment_synth.all_notes_off()
		_accompaniment_active.clear()
	_accompaniment_muted = muted


# ---------------------------------------------------------------------------
# Player note events (from the fused recognition stream)
# ---------------------------------------------------------------------------


## Routes a fused detection to the piano output according to the current sound mode.
## Estimated notes may sound when they arrive; UNCERTAIN/INVALID onsets are ignored.
## Note releases are always forwarded (harmless if nothing is sounding).
func handle_detection(det: NoteDetection) -> void:
	if det == null:
		return
	if det.midi_note < 0 or det.midi_note > 127:
		return
	match det.event_type:
		OPVRTypes.NoteEventType.NOTE_ON:
			if (
				det.status == OPVRTypes.DetectionStatus.UNCERTAIN
				or det.status == OPVRTypes.DetectionStatus.INVALID
			):
				return
			var velocity: int = det.velocity if det.velocity > 0 else OPVRTypes.DEFAULT_VELOCITY
			handle_note_on(det.midi_note, velocity)
		OPVRTypes.NoteEventType.NOTE_OFF:
			handle_note_off(det.midi_note)
		_:
			pass


## Player presses a note: synthesized only in VIRTUAL_PIANO mode when not muted.
func handle_note_on(midi_note: int, velocity: int = OPVRTypes.DEFAULT_VELOCITY) -> void:
	if _mode != OPVRTypes.SoundMode.VIRTUAL_PIANO or _piano_muted:
		return
	piano_synth.note_on(midi_note, velocity)


func handle_note_off(midi_note: int) -> void:
	if _mode != OPVRTypes.SoundMode.VIRTUAL_PIANO or _piano_muted:
		return
	piano_synth.note_off(midi_note)


# ---------------------------------------------------------------------------
# Hybrid accompaniment scheduling
# ---------------------------------------------------------------------------


## Sets the absolute-time timeline played by the headset in HYBRID mode (e.g. the
## section's left-hand accompaniment). Scheduler state and voices are reset.
func set_accompaniment_timeline(timeline: MusicalTimeline) -> void:
	_stop_accompaniment()
	_accompaniment_timeline = timeline


func get_accompaniment_timeline() -> MusicalTimeline:
	return _accompaniment_timeline


## Midis currently scheduled/held by the accompaniment track (scheduler view).
func get_accompaniment_active() -> Array[int]:
	var result: Array[int] = []
	for entry in _accompaniment_active:
		result.append(int(entry["midi_note"]))
	return result


## Called on song start, loop wrap or seek: silences all outputs and (in HYBRID mode)
## re-anchors the accompaniment schedule at `song_time_us` (notes starting earlier in
## the timeline are skipped; a note starting exactly at `song_time_us` still triggers).
func handle_clock_restart(song_time_us: int) -> void:
	piano_synth.all_notes_off()
	_stop_accompaniment()
	if _mode == OPVRTypes.SoundMode.HYBRID:
		_begin_accompaniment(song_time_us)


func _begin_accompaniment(song_time_us: int) -> void:
	if _mode != OPVRTypes.SoundMode.HYBRID or _accompaniment_timeline == null:
		_accompaniment_started = false
		return
	_accompaniment_cursor = 0
	var notes: Array[ScoreNote] = _accompaniment_timeline.notes
	while (
		_accompaniment_cursor < notes.size()
		and notes[_accompaniment_cursor].start_us < song_time_us
	):
		_accompaniment_cursor += 1
	_accompaniment_active.clear()
	_accompaniment_started = true
	_accompaniment_last_us = song_time_us - 1


func _stop_accompaniment() -> void:
	accompaniment_synth.all_notes_off()
	_accompaniment_active.clear()
	_accompaniment_cursor = 0
	_accompaniment_started = false
	_accompaniment_last_us = -1


## Advances the HYBRID accompaniment to `song_time_us`: releases finished notes and
## triggers notes whose start time has been reached. No-op in other modes. While the
## accompaniment is muted the schedule still advances (no burst of old notes on unmute).
func sync_accompaniment(song_time_us: int) -> void:
	if _mode != OPVRTypes.SoundMode.HYBRID or _accompaniment_timeline == null:
		return
	if not _accompaniment_started or song_time_us < _accompaniment_last_us:
		_begin_accompaniment(song_time_us)
	# Releases first.
	for i in range(_accompaniment_active.size() - 1, -1, -1):
		var active: Dictionary = _accompaniment_active[i]
		if int(active["off_us"]) <= song_time_us:
			accompaniment_synth.note_off(int(active["midi_note"]))
			_accompaniment_active.remove_at(i)
	# Onsets.
	var notes: Array[ScoreNote] = _accompaniment_timeline.notes
	while (
		_accompaniment_cursor < notes.size()
		and notes[_accompaniment_cursor].start_us <= song_time_us
	):
		var note: ScoreNote = notes[_accompaniment_cursor]
		_accompaniment_cursor += 1
		if _accompaniment_muted:
			continue
		var velocity: int = note.velocity if note.velocity > 0 else DEFAULT_ACCOMPANIMENT_VELOCITY
		accompaniment_synth.note_on(note.midi_note, velocity)
		if note.end_us() <= song_time_us:
			accompaniment_synth.note_off(note.midi_note)
		else:
			_accompaniment_active.append({"midi_note": note.midi_note, "off_us": note.end_us()})
	_accompaniment_last_us = song_time_us


## Metronome practice cue: short click independent of the sound mode and mutes.
func play_metronome_click(accent: bool) -> void:
	var midi_note: int = CLICK_ACCENT_MIDI if accent else CLICK_NORMAL_MIDI
	var velocity: int = CLICK_ACCENT_VELOCITY if accent else CLICK_NORMAL_VELOCITY
	click_synth.note_on(midi_note, velocity)
	click_synth.note_off(midi_note)


## Immediately silences all outputs and clears accompaniment schedule state.
func panic() -> void:
	piano_synth.all_notes_off()
	_stop_accompaniment()
	click_synth.all_notes_off()


# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------


## True when any audible synth has active voices under the current mode/mute state.
func is_active() -> bool:
	if _mode == OPVRTypes.SoundMode.VIRTUAL_PIANO and not _piano_muted and piano_synth.is_active():
		return true
	if (
		_mode == OPVRTypes.SoundMode.HYBRID
		and not _accompaniment_muted
		and accompaniment_synth.is_active()
	):
		return true
	return click_synth.is_active()


## Renders a stereo block mixing the gated piano, accompaniment and click synths with
## their gains and master_gain, clamped to [-1, 1].
func render_stereo(frames: int) -> PackedVector2Array:
	var stereo := PackedVector2Array()
	if frames <= 0:
		return stereo
	var mix := PackedFloat32Array()
	mix.resize(frames)
	mix.fill(0.0)
	var piano_scale: float = 0.0
	if _mode == OPVRTypes.SoundMode.VIRTUAL_PIANO and not _piano_muted:
		piano_scale = piano_gain * master_gain
		_mix_synth(mix, piano_synth, piano_scale)
	var accompaniment_scale: float = 0.0
	if _mode == OPVRTypes.SoundMode.HYBRID and not _accompaniment_muted:
		accompaniment_scale = accompaniment_gain * master_gain
		_mix_synth(mix, accompaniment_synth, accompaniment_scale)
	if click_gain > 0.0 and master_gain > 0.0:
		_mix_synth(mix, click_synth, click_gain * master_gain)
	stereo.resize(frames)
	for i in range(frames):
		var sample: float = clampf(mix[i], -1.0, 1.0)
		stereo[i] = Vector2(sample, sample)
	return stereo


func _mix_synth(mix: PackedFloat32Array, synth: PianoSynth, scale: float) -> void:
	if scale <= 0.0 or not synth.is_active():
		return
	var block: PackedFloat32Array = synth.mix_block(mix.size())
	for i in range(mix.size()):
		mix[i] += block[i] * scale
