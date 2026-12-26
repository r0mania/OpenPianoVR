extends TestCase
## Tests for the placeholder wavetable PianoSynth (pure DSP, headless).

func _rms(samples: PackedFloat32Array) -> float:
	if samples.is_empty():
		return 0.0
	var sum: float = 0.0
	for value in samples:
		sum += value * value
	return sqrt(sum / float(samples.size()))

func _max_abs(samples: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for value in samples:
		peak = maxf(peak, absf(value))
	return peak

func _autocorrelation(samples: PackedFloat32Array, start: int, lag: int, window: int) -> float:
	var num: float = 0.0
	var den_a: float = 0.0
	var den_b: float = 0.0
	for i in range(window):
		var a: float = samples[start + i]
		var b: float = samples[start + i + lag]
		num += a * b
		den_a += a * a
		den_b += b * b
	if den_a <= 0.0 or den_b <= 0.0:
		return 0.0
	return num / sqrt(den_a * den_b)

func test_silence_before_any_note() -> void:
	var synth := PianoSynth.new()
	assert_false(synth.is_active())
	var block: PackedFloat32Array = synth.mix_block(512)
	assert_eq(block.size(), 512)
	assert_almost_eq(_max_abs(block), 0.0, 0.000001)
	assert_eq(synth.get_voice_count(), 0)
	assert_eq(synth.mix_block(0).size(), 0)

func test_note_on_produces_bounded_audio_and_voice() -> void:
	var synth := PianoSynth.new()
	synth.note_on(60, 100)
	assert_true(synth.is_active())
	assert_eq(synth.get_voice_count(), 1)
	var block: PackedFloat32Array = synth.mix_block(2048)
	assert_gt(_rms(block), 0.005, "note must produce audible signal")
	assert_lte(_max_abs(block), 1.0, "output must stay within [-1, 1]")
	assert_almost_eq(block[0], 0.0, 0.0001, "attack starts from silence (no click)")
	assert_gt(absf(block[64]), 0.0)
	# Stereo wrapper mirrors mono into both channels.
	var stereo: PackedVector2Array = synth.render_stereo(128)
	assert_eq(stereo.size(), 128)
	for i in range(128):
		assert_almost_eq(stereo[i].x, stereo[i].y, 0.0000001)

func test_pitch_is_correct_for_a4() -> void:
	var synth := PianoSynth.new()
	synth.note_on(69, 110)  # A4 = 440 Hz -> period 100.227 samples at 44.1 kHz
	var block: PackedFloat32Array = synth.mix_block(8192)
	assert_almost_eq(OPVRTypes.midi_to_hz(69.0), 440.0, 0.0001)
	var corr_100: float = _autocorrelation(block, 1024, 100, 2048)
	var corr_101: float = _autocorrelation(block, 1024, 101, 2048)
	var corr_50: float = _autocorrelation(block, 1024, 50, 2048)
	var corr_75: float = _autocorrelation(block, 1024, 75, 2048)
	assert_gt(corr_100, 0.9, "period-length lag must correlate strongly")
	assert_gt(corr_101, 0.9)
	assert_lt(corr_50, 0.5, "half-period lag must not correlate like a full period")
	assert_lt(corr_75, 0.5)
	assert_gt(corr_100, corr_50 + 0.3)
	# An octave up (A5 = 880 Hz) has half the period.
	var synth_high := PianoSynth.new()
	synth_high.note_on(81, 110)
	var block_high: PackedFloat32Array = synth_high.mix_block(4096)
	var corr_high_50: float = _autocorrelation(block_high, 512, 50, 1024)   # one period
	var corr_high_25: float = _autocorrelation(block_high, 512, 25, 1024)   # half period
	assert_gt(corr_high_50, 0.9)
	assert_lt(corr_high_25, 0.2, "half-period lag of A5 must not correlate like a full period")
	assert_gt(corr_high_50, corr_high_25 + 0.3)

func test_natural_decay_reduces_amplitude() -> void:
	var synth := PianoSynth.new()
	synth.note_on(60, 120)
	var early: PackedFloat32Array = synth.mix_block(2205)  # 50 ms
	synth.mix_block(22050)                                 # + 0.5 s
	synth.mix_block(22050)                                 # + 0.5 s
	var late: PackedFloat32Array = synth.mix_block(4410)   # 1.55 s total
	var rms_early: float = _rms(early)
	var rms_late: float = _rms(late)
	assert_gt(rms_early, 0.005)
	assert_lt(rms_late, rms_early * 0.25, "piano notes must decay naturally")
	assert_gt(rms_late, 0.0)
	assert_eq(synth.get_voice_count(), 1, "note still sounds 1.5 s after onset")
	# High notes decay faster than low notes.
	assert_gt(PianoSynth.decay_rate_for_note(96), PianoSynth.decay_rate_for_note(36))

func test_note_off_releases_and_frees_voice() -> void:
	var synth := PianoSynth.new()
	synth.note_on(60, 110)
	synth.mix_block(4410)  # 100 ms
	synth.note_off(60)
	var tail: PackedFloat32Array = synth.mix_block(4410)
	assert_gt(_rms(tail), 0.0, "release is a short tail, not an instant cut")
	synth.mix_block(44100)  # 1 s
	assert_false(synth.is_active(), "voice must be freed once the release tail is inaudible")
	assert_almost_eq(_max_abs(synth.mix_block(256)), 0.0, 0.000001)
	# Releasing an inactive note is harmless.
	synth.note_off(60)
	assert_false(synth.is_active())

func test_sustain_pedal_holds_released_notes() -> void:
	var held := PianoSynth.new()
	var normal := PianoSynth.new()
	held.sustain(true)
	held.note_on(60, 120)
	normal.note_on(60, 120)
	held.mix_block(2205)
	normal.mix_block(2205)
	held.note_off(60)    # key released while pedal down
	normal.note_off(60)
	held.mix_block(8820)    # 200 ms later
	normal.mix_block(8820)
	var held_late: PackedFloat32Array = held.mix_block(2205)
	var normal_late: PackedFloat32Array = normal.mix_block(2205)
	assert_true(held.is_active())
	assert_gt(_rms(held_late), _rms(normal_late) * 5.0, "sustain pedal keeps the note ringing")
	# Lifting the pedal damps the held note.
	held.sustain(false)
	held.mix_block(44100)  # 1 s
	assert_false(held.is_active(), "note is damped after the pedal is lifted")
	# Notes whose keys are still down are NOT damped when the pedal lifts.
	var pedal := PianoSynth.new()
	pedal.sustain(true)
	pedal.note_on(48, 100)
	pedal.note_on(60, 100)
	pedal.note_off(60)
	pedal.mix_block(4410)
	pedal.sustain(false)
	pedal.mix_block(30000)  # 0.68 s
	assert_has(pedal.get_active_notes(), 48, "key still held must keep sounding")
	assert_not_has(pedal.get_active_notes(), 60, "released key must be damped")
	pedal.all_notes_off()
	assert_false(pedal.is_active())
	assert_false(pedal.is_sustain_down())

func test_velocity_zero_and_invalid_notes() -> void:
	var synth := PianoSynth.new()
	synth.note_on(60, 100)
	synth.mix_block(2205)
	assert_eq(synth.get_voice_count(), 1)
	synth.note_on(60, 0)  # velocity 0 = note off
	synth.mix_block(44100)
	assert_false(synth.is_active())
	var before: int = synth.get_voice_count()
	synth.note_on(-1, 100)
	synth.note_on(128, 100)
	assert_eq(synth.get_voice_count(), before)
	# Higher velocity is louder.
	var quiet := PianoSynth.new()
	var loud := PianoSynth.new()
	quiet.note_on(64, 30)
	loud.note_on(64, 120)
	var quiet_block: PackedFloat32Array = quiet.mix_block(2048)
	var loud_block: PackedFloat32Array = loud.mix_block(2048)
	assert_gt(_rms(loud_block), _rms(quiet_block) * 2.0)

func test_polyphony_cap_and_no_clipping() -> void:
	var synth := PianoSynth.new()
	for midi_note in range(40, 70):
		synth.note_on(midi_note, 127)
	assert_lte(float(synth.get_voice_count()), float(PianoSynth.MAX_VOICES))
	assert_eq(synth.get_voice_count(), PianoSynth.MAX_VOICES)
	var block: PackedFloat32Array = synth.mix_block(4096)
	assert_lte(_max_abs(block), 1.0, "output must never exceed [-1, 1]")
	# A dense chord stays bounded and non-silent.
	var chord := PianoSynth.new()
	for midi_note in [48, 52, 55, 60, 64, 67, 72]:
		chord.note_on(midi_note, 110)
	var chord_block: PackedFloat32Array = chord.mix_block(4096)
	assert_gt(_rms(chord_block), 0.01)
	assert_lte(_max_abs(chord_block), 1.0)
	# Wavetable lookup handles phase wrap-around safely.
	assert_almost_eq(synth.get_table_sample(0.0), synth.get_table_sample(1.0), 0.02)
	assert_true(is_finite(synth.get_table_sample(-0.25)))
	assert_true(is_finite(synth.get_table_sample(12.75)))
