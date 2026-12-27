extends TestCase
## Tests for AudioEngine: Virtual / Physical-muted / Hybrid sound modes, independent
## accompaniment scheduling, mutes/gains, metronome click independence and mixing.


func _tl(entries: Array) -> MusicalTimeline:
	var list: Array = []
	for entry in entries:
		var item: Array = entry
		(
			list
			. append(
				{
					"midi_note": int(item[0]),
					"start_us": int(item[1]),
					"duration_us": int(item[2]),
					"velocity": int(item[3]) if item.size() > 3 else 0,
				}
			)
		)
	return MusicalTimeline.from_note_list(list, "audio-test")


func _det(
	midi: int,
	event_type: int,
	status: int = OPVRTypes.DetectionStatus.CONFIRMED,
	velocity: int = 100
) -> NoteDetection:
	var det := NoteDetection.new()
	det.midi_note = midi
	det.event_type = event_type
	det.status = status
	det.velocity = velocity
	det.source = OPVRTypes.DetectionSource.MIDI
	return det


func _rms(stereo: PackedVector2Array) -> float:
	if stereo.is_empty():
		return 0.0
	var sum: float = 0.0
	for frame in stereo:
		sum += frame.x * frame.x
	return sqrt(sum / float(stereo.size()))


func _max_abs(stereo: PackedVector2Array) -> float:
	var peak: float = 0.0
	for frame in stereo:
		peak = maxf(peak, absf(frame.x))
	return peak


func _drain(synth: PianoSynth, total_frames: int, block: int = 2048) -> void:
	var rendered: int = 0
	while rendered < total_frames:
		synth.mix_block(mini(block, total_frames - rendered))
		rendered += block


func test_virtual_mode_player_notes_and_status_filtering() -> void:
	var engine := AudioEngine.new()
	assert_eq(engine.get_mode(), OPVRTypes.SoundMode.VIRTUAL_PIANO)
	assert_false(engine.is_active())
	assert_eq(engine.render_stereo(0).size(), 0)
	var silent: PackedVector2Array = engine.render_stereo(256)
	assert_eq(silent.size(), 256)
	assert_almost_eq(_max_abs(silent), 0.0, 0.000001)
	# Confirmed player note -> piano synth only.
	engine.handle_detection(
		_det(60, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.CONFIRMED, 100)
	)
	assert_true(engine.piano_synth.is_active())
	assert_eq(engine.piano_synth.get_voice_count(), 1)
	assert_false(engine.accompaniment_synth.is_active())
	assert_true(engine.is_active())
	var block: PackedVector2Array = engine.render_stereo(2048)
	assert_gt(_rms(block), 0.005)
	assert_lte(_max_abs(block), 1.0)
	assert_almost_eq(block[100].x, block[100].y, 0.0000001, "stereo mirrors mono")
	# Release.
	engine.handle_detection(
		_det(60, OPVRTypes.NoteEventType.NOTE_OFF, OPVRTypes.DetectionStatus.CONFIRMED, 0)
	)
	_drain(engine.piano_synth, 88200)
	assert_false(engine.piano_synth.is_active())
	assert_false(engine.is_active())
	# UNCERTAIN and INVALID onsets never sound.
	engine.handle_detection(
		_det(64, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.UNCERTAIN, 100)
	)
	engine.handle_detection(
		_det(65, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.INVALID, 100)
	)
	assert_false(engine.piano_synth.is_active())
	# ESTIMATED onsets do sound (virtual piano hand contact), with default velocity on 0.
	engine.handle_detection(
		_det(67, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.ESTIMATED, 0)
	)
	assert_true(engine.piano_synth.is_active())
	assert_eq(engine.piano_synth.get_voice_count(), 1)
	# Safety: null, out-of-range notes and FINGER_ASSIGNED are ignored.
	engine.handle_detection(null)
	engine.handle_detection(_det(200, OPVRTypes.NoteEventType.NOTE_ON))
	engine.handle_detection(_det(-1, OPVRTypes.NoteEventType.NOTE_ON))
	var finger_event := _det(67, OPVRTypes.NoteEventType.FINGER_ASSIGNED)
	engine.handle_detection(finger_event)
	assert_eq(engine.piano_synth.get_voice_count(), 1)


func test_physical_mode_mutes_player_notes_and_cancels_voices() -> void:
	var engine := AudioEngine.new()
	engine.handle_note_on(60, 110)
	engine.render_stereo(512)
	assert_eq(engine.piano_synth.get_voice_count(), 1)
	# Entering physical mode cancels sounding headset piano voices immediately.
	assert_true(engine.set_mode(OPVRTypes.SoundMode.PHYSICAL_PIANO))
	assert_false(engine.piano_synth.is_active())
	assert_eq(engine.piano_synth.get_voice_count(), 0)
	assert_false(engine.is_active())
	assert_almost_eq(_max_abs(engine.render_stereo(1024)), 0.0, 0.000001)
	# Player notes (direct or fused) are never synthesized in physical mode.
	engine.handle_note_on(64, 100)
	engine.handle_detection(
		_det(67, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.CONFIRMED, 110)
	)
	assert_false(engine.piano_synth.is_active())
	assert_almost_eq(_max_abs(engine.render_stereo(1024)), 0.0, 0.000001)
	engine.handle_note_off(64)
	engine.handle_detection(_det(67, OPVRTypes.NoteEventType.NOTE_OFF))
	assert_false(engine.is_active())
	# Returning to virtual mode resumes synthesis for new notes.
	assert_true(engine.set_mode(OPVRTypes.SoundMode.VIRTUAL_PIANO))
	engine.handle_note_on(64, 100)
	assert_true(engine.piano_synth.is_active())
	assert_gt(_rms(engine.render_stereo(2048)), 0.005)
	# Invalid modes are rejected without changing state.
	assert_false(engine.set_mode(99))
	assert_eq(engine.get_mode(), OPVRTypes.SoundMode.VIRTUAL_PIANO)
	assert_true(engine.set_mode(OPVRTypes.SoundMode.VIRTUAL_PIANO), "same mode is a no-op success")


func test_hybrid_mode_schedules_accompaniment_and_skips_player_notes() -> void:
	var engine := AudioEngine.new()
	var timeline: MusicalTimeline = _tl(
		[
			[48, 4000000, 500000, 70],
			[55, 4500000, 400000, 70],
			[48, 5000000, 400000, 70],
		]
	)
	assert_true(engine.set_mode(OPVRTypes.SoundMode.HYBRID))
	engine.set_accompaniment_timeline(timeline)
	engine.handle_clock_restart(4000000)
	assert_false(engine.accompaniment_synth.is_active())
	# Player notes are NOT synthesized in hybrid mode (physical piano is the main part).
	engine.handle_note_on(72, 110)
	engine.handle_detection(
		_det(74, OPVRTypes.NoteEventType.NOTE_ON, OPVRTypes.DetectionStatus.CONFIRMED, 110)
	)
	assert_false(engine.piano_synth.is_active())
	assert_false(engine.is_active())
	# Accompaniment notes trigger on schedule and release at their end time.
	engine.sync_accompaniment(4000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	assert_true(engine.accompaniment_synth.is_active())
	assert_true(engine.is_active())
	assert_gt(_rms(engine.render_stereo(2048)), 0.005)
	engine.sync_accompaniment(4250000)
	assert_eq(engine.get_accompaniment_active(), [48])
	engine.sync_accompaniment(4500000)  # 48 ends at 4.5 s, 55 starts at 4.5 s
	assert_eq(engine.get_accompaniment_active(), [55])
	engine.sync_accompaniment(4900000)  # 55 ends at 4.9 s
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(5000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	# Loop wrap: clock restart clears voices and re-arms the schedule from 4.0 s.
	engine.handle_clock_restart(4000000)
	assert_false(engine.accompaniment_synth.is_active())
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(4000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	assert_true(engine.accompaniment_synth.is_active())
	# Leaving hybrid mode stops accompaniment and scheduling; virtual mode works again.
	assert_true(engine.set_mode(OPVRTypes.SoundMode.VIRTUAL_PIANO))
	assert_false(engine.accompaniment_synth.is_active())
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(5000000)
	assert_eq(engine.get_accompaniment_active(), [])
	assert_false(engine.accompaniment_synth.is_active())
	engine.handle_note_on(60, 100)
	assert_true(engine.piano_synth.is_active())
	# Physical mode stops scheduling too.
	engine.set_mode(OPVRTypes.SoundMode.PHYSICAL_PIANO)
	engine.set_mode(OPVRTypes.SoundMode.HYBRID)
	engine.sync_accompaniment(5000000)
	assert_eq(engine.get_accompaniment_active(), [48])


func test_accompaniment_restart_skips_past_notes_and_handles_backwards_time() -> void:
	var engine := AudioEngine.new()
	var timeline: MusicalTimeline = _tl(
		[[48, 4000000, 400000], [55, 4500000, 400000], [48, 5000000, 400000]]
	)
	engine.set_mode(OPVRTypes.SoundMode.HYBRID)
	engine.set_accompaniment_timeline(timeline)
	# Starting at 4.6 s skips notes that started earlier (4.0 and 4.5 s).
	engine.handle_clock_restart(4600000)
	engine.sync_accompaniment(4600000)
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(4900000)
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(5000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	# Song time moving backwards without an explicit restart re-anchors at that time.
	engine.sync_accompaniment(3500000)
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(4000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	# Explicit restart at 4.0 s replays notes at/after 4.0 s.
	engine.handle_clock_restart(4000000)
	engine.sync_accompaniment(4000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	# A note that starts exactly at restart time triggers; before the first note nothing does.
	engine.handle_clock_restart(3999999)
	engine.sync_accompaniment(3999999)
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(4000000)
	assert_eq(engine.get_accompaniment_active(), [48])
	# Null / empty timelines are safe.
	var empty_engine := AudioEngine.new()
	empty_engine.set_mode(OPVRTypes.SoundMode.HYBRID)
	empty_engine.handle_clock_restart(0)
	empty_engine.sync_accompaniment(1000000)
	assert_eq(empty_engine.get_accompaniment_active(), [])
	empty_engine.set_accompaniment_timeline(MusicalTimeline.new())
	empty_engine.handle_clock_restart(0)
	empty_engine.sync_accompaniment(5000000)
	assert_eq(empty_engine.get_accompaniment_active(), [])


func test_accompaniment_mute_advances_schedule_without_burst() -> void:
	var engine := AudioEngine.new()
	var timeline: MusicalTimeline = _tl(
		[[48, 4000000, 300000], [52, 4500000, 300000], [55, 5000000, 300000]]
	)
	engine.set_mode(OPVRTypes.SoundMode.HYBRID)
	engine.set_accompaniment_timeline(timeline)
	engine.set_accompaniment_muted(true)
	assert_true(engine.is_accompaniment_muted())
	engine.handle_clock_restart(4000000)
	engine.sync_accompaniment(4000000)
	engine.sync_accompaniment(4500000)
	assert_eq(engine.get_accompaniment_active(), [])
	assert_false(engine.accompaniment_synth.is_active())
	# Unmuting after skipped notes must not burst old notes; the schedule just continues.
	engine.set_accompaniment_muted(false)
	engine.sync_accompaniment(4600000)
	assert_eq(engine.get_accompaniment_active(), [])
	assert_false(engine.accompaniment_synth.is_active())
	engine.sync_accompaniment(5000000)
	assert_eq(engine.get_accompaniment_active(), [55])
	assert_true(engine.accompaniment_synth.is_active())
	assert_gt(_rms(engine.render_stereo(1024)), 0.001)
	# Muting mid-note silences the accompaniment immediately, and unmuting stays silent
	# until the next scheduled note.
	engine.set_accompaniment_muted(true)
	assert_false(engine.accompaniment_synth.is_active())
	assert_eq(engine.get_accompaniment_active(), [])
	engine.sync_accompaniment(5300000)
	assert_eq(engine.get_accompaniment_active(), [])
	engine.set_accompaniment_muted(false)
	engine.sync_accompaniment(5400000)
	assert_eq(engine.get_accompaniment_active(), [])
	assert_false(engine.accompaniment_synth.is_active())


func test_independent_gains_master_gain_and_piano_mute() -> void:
	# Piano gain scales the rendered output linearly (deterministic synth).
	var full := AudioEngine.new()
	full.handle_note_on(64, 120)
	var rms_full: float = _rms(full.render_stereo(4096))
	var quarter := AudioEngine.new()
	quarter.piano_gain = 0.25
	quarter.handle_note_on(64, 120)
	var rms_quarter: float = _rms(quarter.render_stereo(4096))
	assert_gt(rms_full, 0.005)
	assert_almost_eq(rms_quarter / rms_full, 0.25, 0.02, "piano_gain scales output")
	var master := AudioEngine.new()
	master.piano_gain = 0.25
	master.master_gain = 0.5
	master.handle_note_on(64, 120)
	var rms_master: float = _rms(master.render_stereo(4096))
	assert_almost_eq(rms_master / rms_full, 0.125, 0.015, "master_gain scales output too")
	# Piano mute cancels voices and silences further notes until unmuted.
	var muted := AudioEngine.new()
	muted.handle_note_on(64, 120)
	muted.render_stereo(512)
	muted.set_piano_muted(true)
	assert_true(muted.is_piano_muted())
	assert_false(muted.piano_synth.is_active())
	assert_false(muted.is_active())
	muted.handle_note_on(67, 120)
	assert_almost_eq(_max_abs(muted.render_stereo(1024)), 0.0, 0.000001)
	muted.set_piano_muted(false)
	muted.handle_note_on(67, 120)
	assert_true(muted.piano_synth.is_active())
	assert_gt(_rms(muted.render_stereo(2048)), 0.005)
	# Accompaniment gain is independent from piano gain.
	var timeline: MusicalTimeline = _tl([[48, 4000000, 1000000, 100]])
	var acc_full := AudioEngine.new()
	acc_full.set_mode(OPVRTypes.SoundMode.HYBRID)
	acc_full.set_accompaniment_timeline(timeline)
	acc_full.accompaniment_gain = 1.0
	acc_full.handle_clock_restart(4000000)
	acc_full.sync_accompaniment(4000000)
	var acc_rms_full: float = _rms(acc_full.render_stereo(4096))
	var acc_half := AudioEngine.new()
	acc_half.set_mode(OPVRTypes.SoundMode.HYBRID)
	acc_half.set_accompaniment_timeline(timeline)
	acc_half.accompaniment_gain = 0.5
	acc_half.handle_clock_restart(4000000)
	acc_half.sync_accompaniment(4000000)
	var acc_rms_half: float = _rms(acc_half.render_stereo(4096))
	assert_gt(acc_rms_full, 0.005)
	assert_almost_eq(acc_rms_half / acc_rms_full, 0.5, 0.03, "accompaniment_gain scales output")
	assert_almost_eq(acc_full.piano_gain, 1.0, 0.0001, "piano gain unchanged")
	assert_almost_eq(acc_full.accompaniment_gain, 1.0, 0.0001)


func test_metronome_click_independent_of_mode_and_mutes() -> void:
	for mode in [
		OPVRTypes.SoundMode.VIRTUAL_PIANO,
		OPVRTypes.SoundMode.PHYSICAL_PIANO,
		OPVRTypes.SoundMode.HYBRID,
	]:
		var engine := AudioEngine.new()
		engine.set_mode(mode)
		engine.set_piano_muted(true)
		engine.set_accompaniment_muted(true)
		engine.play_metronome_click(false)
		assert_true(engine.click_synth.is_active())
		assert_false(engine.piano_synth.is_active())
		assert_false(engine.accompaniment_synth.is_active())
		assert_true(engine.is_active(), "click remains audible in mode %d with mutes" % mode)
		var block: PackedVector2Array = engine.render_stereo(1024)
		assert_gt(_rms(block), 0.001)
		_drain(engine.click_synth, 44100)
		assert_false(engine.is_active())
	# Accented click is louder than a normal click.
	var accent := AudioEngine.new()
	accent.play_metronome_click(true)
	var accent_rms: float = _rms(accent.render_stereo(1024))
	var normal := AudioEngine.new()
	normal.play_metronome_click(false)
	var normal_rms: float = _rms(normal.render_stereo(1024))
	assert_gt(accent_rms, normal_rms)
	assert_eq(accent.click_synth.get_voice_count(), 1)
	# Click output does not touch piano/accompaniment synths or recognition-facing state.
	assert_false(accent.piano_synth.is_active())
	assert_false(accent.accompaniment_synth.is_active())


func test_mode_switches_panic_and_mix_clipping() -> void:
	var engine := AudioEngine.new()
	# Dense hybrid chord with extreme gains must still clamp to [-1, 1].
	var entries: Array = []
	for midi_note in [36, 43, 48, 52, 55, 60, 64, 67]:
		entries.append([midi_note, 4000000, 1500000, 127])
	engine.set_mode(OPVRTypes.SoundMode.HYBRID)
	engine.set_accompaniment_timeline(_tl(entries))
	engine.accompaniment_gain = 2.0
	engine.master_gain = 2.0
	engine.click_gain = 2.0
	engine.handle_clock_restart(4000000)
	engine.sync_accompaniment(4000000)
	engine.play_metronome_click(true)
	for i in range(6):
		engine.play_metronome_click(false)
	var block: PackedVector2Array = engine.render_stereo(4096)
	assert_lte(_max_abs(block), 1.0, "mix must be clamped to [-1, 1]")
	assert_gt(_rms(block), 0.05)
	# Panic silences everything immediately.
	engine.panic()
	assert_false(engine.piano_synth.is_active())
	assert_false(engine.accompaniment_synth.is_active())
	assert_false(engine.click_synth.is_active())
	assert_false(engine.is_active())
	assert_eq(engine.get_accompaniment_active(), [])
	assert_almost_eq(_max_abs(engine.render_stereo(512)), 0.0, 0.000001)
	# Switching modes mid-note cancels the old output; clock restart silences virtual notes.
	engine.accompaniment_gain = 0.8
	engine.master_gain = 1.0
	engine.click_gain = 0.7
	engine.set_mode(OPVRTypes.SoundMode.VIRTUAL_PIANO)
	engine.handle_note_on(60, 100)
	engine.handle_note_on(64, 100)
	engine.render_stereo(256)
	assert_eq(engine.piano_synth.get_voice_count(), 2)
	engine.handle_clock_restart(0)
	assert_false(engine.piano_synth.is_active())
	engine.handle_note_on(60, 100)
	engine.set_mode(OPVRTypes.SoundMode.PHYSICAL_PIANO)
	assert_false(engine.piano_synth.is_active())
	# HYBRID without a timeline is safe; sync before any restart begins at that time.
	var fresh := AudioEngine.new()
	fresh.set_mode(OPVRTypes.SoundMode.HYBRID)
	fresh.sync_accompaniment(1000000)
	assert_eq(fresh.get_accompaniment_active(), [])
	fresh.handle_clock_restart(0)
	assert_eq(fresh.get_accompaniment_active(), [])
