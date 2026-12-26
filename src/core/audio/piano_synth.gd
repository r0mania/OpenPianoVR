class_name PianoSynth
extends RefCounted
## Lightweight polyphonic placeholder synthesizer for the vertical-slice prototype.
##
## This is NOT the production piano engine: the production audio path will use
## audited SoundFonts/samples (see docs/AUDIO_RESEARCH.md). This wavetable synth
## exists so the prototype can play notes with zero external assets and zero
## licensing questions, and so audio generation can be unit-tested headlessly.
##
## Features: wavetable with 8 harmonics, per-note exponential decay, linear attack,
## sustain pedal (CC64 semantics), key re-strike, polyphony cap with voice stealing.

const TABLE_SIZE := 2048
const MAX_VOICES := 24
const BASE_GAIN := 0.15
const ATTACK_SECONDS := 0.004
const RELEASE_RATE_PER_SECOND := 18.0
const SILENCE_THRESHOLD := 0.0004
const HARMONIC_AMPLITUDES: Array[float] = [1.0, 0.55, 0.32, 0.2, 0.12, 0.085, 0.055, 0.035]


class Voice:
	var midi_note: int = 60
	var phase: float = 0.0
	var phase_increment: float = 0.0
	var level: float = 0.0
	var peak: float = 0.0
	var age_samples: int = 0
	var attack_increment: float = 0.0
	var decay_multiplier: float = 1.0
	var release_multiplier: float = 1.0
	var key_down: bool = true
	var releasing: bool = false


var sample_rate: float = 44100.0
var _table: PackedFloat32Array = PackedFloat32Array()
var _voices: Array[Voice] = []
var _sustain: bool = false
## Cached per-instance constants derived from sample_rate (refreshed by set_sample_rate).
var _release_multiplier: float = 1.0
var _attack_increment: float = 1.0


func _init(p_sample_rate: float = 44100.0) -> void:
	sample_rate = p_sample_rate
	_build_table()
	compute_constants()
	_release_multiplier = exp(-RELEASE_RATE_PER_SECOND / sample_rate)
	_attack_increment = 1.0 / maxf(1.0, ATTACK_SECONDS * sample_rate)


func _build_table() -> void:
	_table.resize(TABLE_SIZE)
	var peak: float = 0.0
	for i in range(TABLE_SIZE):
		var phase: float = float(i) / float(TABLE_SIZE)
		var value: float = 0.0
		for h in range(HARMONIC_AMPLITUDES.size()):
			value += HARMONIC_AMPLITUDES[h] * sin(TAU * float(h + 1) * phase)
		_table[i] = value
		peak = maxf(peak, absf(value))
	if peak > 0.0:
		for i in range(TABLE_SIZE):
			_table[i] /= peak


func compute_constants() -> void:
	if sample_rate <= 0.0:
		sample_rate = 44100.0
	_release_multiplier = exp(-RELEASE_RATE_PER_SECOND / sample_rate)
	_attack_increment = 1.0 / maxf(1.0, ATTACK_SECONDS * sample_rate)


func set_sample_rate(p_sample_rate: float) -> void:
	sample_rate = p_sample_rate
	compute_constants()


## Exponential decay rate for a note: low notes ring longer than high notes.
static func decay_rate_for_note(midi_note: int) -> float:
	return 0.6 + float(maxi(0, midi_note - 21)) * 0.035


func get_table_sample(phase: float) -> float:
	var idx_float: float = fposmod(phase, 1.0) * float(TABLE_SIZE)
	var idx0: int = int(idx_float) % TABLE_SIZE
	var idx1: int = (idx0 + 1) % TABLE_SIZE
	var frac: float = idx_float - floorf(idx_float)
	return lerpf(_table[idx0], _table[idx1], frac)


func get_voice_count() -> int:
	return _voices.size()


func get_active_notes() -> Array[int]:
	var notes: Array[int] = []
	for voice in _voices:
		if not notes.has(voice.midi_note):
			notes.append(voice.midi_note)
	return notes


func is_active() -> bool:
	return not _voices.is_empty()


func is_sustain_down() -> bool:
	return _sustain


# ---------------------------------------------------------------------------
# Note lifecycle
# ---------------------------------------------------------------------------


func note_on(midi_note: int, velocity: int = OPVRTypes.DEFAULT_VELOCITY) -> void:
	if midi_note < 0 or midi_note > 127:
		return
	if velocity <= 0:
		note_off(midi_note)
		return
	if _voices.size() >= MAX_VOICES:
		_steal_voice()
	var freq: float = OPVRTypes.midi_to_hz(float(midi_note))
	var voice := Voice.new()
	voice.midi_note = midi_note
	voice.phase = 0.0
	voice.phase_increment = freq / sample_rate
	voice.level = 0.0
	var velocity_norm: float = pow(clampf(float(velocity) / 127.0, 0.0, 1.0), 1.4)
	voice.peak = BASE_GAIN * velocity_norm
	voice.attack_increment = _attack_increment
	voice.decay_multiplier = exp(-decay_rate_for_note(midi_note) / sample_rate)
	voice.release_multiplier = _release_multiplier
	voice.key_down = true
	voice.releasing = false
	_voices.append(voice)


## Releases the key. If the sustain pedal is down the voice keeps ringing until the
## pedal is lifted (held_by_sustain behaviour).
func note_off(midi_note: int) -> void:
	for voice in _voices:
		if voice.midi_note == midi_note and voice.key_down:
			voice.key_down = false
			if not _sustain:
				voice.releasing = true


func sustain(pressed: bool) -> void:
	_sustain = pressed
	if not pressed:
		for voice in _voices:
			if not voice.key_down:
				voice.releasing = true


## Hard-stops every voice immediately (panic).
func all_notes_off() -> void:
	_voices.clear()
	_sustain = false


func _steal_voice() -> void:
	if _voices.is_empty():
		return
	var quietest_index: int = 0
	var quietest_level: float = INF
	for i in range(_voices.size()):
		var voice: Voice = _voices[i]
		if voice.releasing and voice.level < quietest_level:
			quietest_level = voice.level
			quietest_index = i
	if quietest_level == INF:
		# No releasing voice: drop the oldest voice.
		quietest_index = 0
	_voices.remove_at(quietest_index)


# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------


## Renders `frames` mono samples into a new PackedFloat32Array. Does not allocate
## per voice; safe to call from the main thread in small blocks (e.g. 256-512 frames).
func mix_block(frames: int) -> PackedFloat32Array:
	var output := PackedFloat32Array()
	if frames <= 0:
		return output
	output.resize(frames)
	output.fill(0.0)
	if _voices.is_empty():
		return output
	for v in range(_voices.size()):
		var voice: Voice = _voices[v]
		var phase: float = voice.phase
		var increment: float = voice.phase_increment
		var level: float = voice.level
		var peak: float = voice.peak
		var attack_increment: float = voice.attack_increment
		var decay_multiplier: float = voice.decay_multiplier
		var release_multiplier: float = voice.release_multiplier
		var attacking: bool = float(voice.age_samples) < (1.0 / maxf(attack_increment, 0.0000001))
		var releasing: bool = voice.releasing
		var age: int = voice.age_samples
		for i in range(frames):
			if attacking:
				level = minf(1.0, level + attack_increment)
				age += 1
				if level >= 1.0:
					attacking = false
			else:
				level *= decay_multiplier
			if releasing:
				level *= release_multiplier
			output[i] += get_table_sample(phase) * level * peak
			phase += increment
			if phase >= 1.0:
				phase -= floorf(phase)
		voice.phase = phase
		voice.level = level
		voice.age_samples = age
		if level < SILENCE_THRESHOLD:
			voice.releasing = true
			voice.key_down = false
	# Prune finished voices.
	var keep: Array[Voice] = []
	for voice in _voices:
		if not (voice.releasing and voice.level < SILENCE_THRESHOLD):
			keep.append(voice)
	_voices = keep
	# Soft clamp to [-1, 1] (the per-voice gain keeps normal chords well below this).
	for i in range(frames):
		output[i] = clampf(output[i], -1.0, 1.0)
	return output


## Renders stereo frames for Godot's AudioStreamGenerator (identical L/R).
func render_stereo(frames: int) -> PackedVector2Array:
	var mono: PackedFloat32Array = mix_block(frames)
	var stereo := PackedVector2Array()
	stereo.resize(frames)
	for i in range(frames):
		var sample: float = mono[i]
		stereo[i] = Vector2(sample, sample)
	return stereo
