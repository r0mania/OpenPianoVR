extends TestCase
## Tests for practice features: Metronome, timeline hand filter/slice and PracticeSession
## (loop A/B, speed scaling, pause/resume, hand-specific practice, pass statistics).

const L: int = OPVRTypes.HandId.LEFT
const R: int = OPVRTypes.HandId.RIGHT
const F1: int = OPVRTypes.FingerId.THUMB
const F2: int = OPVRTypes.FingerId.INDEX
const FREE: int = OPVRTypes.FingeringMode.FREE
const GUIDANCE: int = OPVRTypes.FingeringMode.GUIDANCE


func _entry(
	midi: int, start_us: int, hand: int = 0, finger: int = 0, dur_us: int = 400000
) -> Dictionary:
	return {
		"midi_note": midi,
		"start_us": start_us,
		"duration_us": dur_us,
		"hand_id": hand,
		"finger_id": finger,
	}


## Nine-note demo-like timeline spanning 4.0 s .. 9.4 s.
func _timeline() -> MusicalTimeline:
	return (
		MusicalTimeline
		. from_note_list(
			[
				_entry(64, 4000000, R, 3),
				_entry(48, 4000000, L, 5, 850000),
				_entry(65, 4500000, R, 4),
				_entry(67, 5000000, R, 5),
				_entry(55, 5000000, L, 1, 850000),
				_entry(65, 5500000, R, 4),
				_entry(64, 6000000, R, 3),
				_entry(48, 6000000, L, 5, 850000),
				_entry(60, 9000000, R, 1),
			],
			"practice-base"
		)
	)


func _det(midi: int, ts: int, event_id: int = 0, hand: int = 0, finger: int = 0) -> NoteDetection:
	var det := NoteDetection.new()
	det.event_type = OPVRTypes.NoteEventType.NOTE_ON
	det.timestamp_us = ts
	det.midi_note = midi
	det.velocity = 90
	det.source = OPVRTypes.DetectionSource.MIDI
	det.status = OPVRTypes.DetectionStatus.CONFIRMED
	det.confidence = 1.0
	det.event_id = event_id
	det.hand_id = hand
	det.finger_id = finger
	return det


# ---------------------------------------------------------------------------
# Metronome
# ---------------------------------------------------------------------------


func test_metronome_beats_accents_and_ranges() -> void:
	var m := Metronome.new(120.0, 4, 0)
	assert_almost_eq(m.beat_interval_us(), 500000.0, 0.001)
	var beats: Array[Dictionary] = m.beats_between(-1, 2000000)
	assert_eq(beats.size(), 5)
	var expected_times: Array[int] = [0, 500000, 1000000, 1500000, 2000000]
	for i in range(beats.size()):
		assert_eq(beats[i]["index"], i)
		assert_eq(beats[i]["time_us"], expected_times[i])
		assert_eq(beats[i]["beat_in_bar"], i % 4)
		assert_eq(beats[i]["bar_index"], int(i / 4))
		assert_eq(beats[i]["accent"], i == 0 or i == 4)
	# Half-open/exclusive lower bound, inclusive upper bound.
	var mid: Array[Dictionary] = m.beats_between(500000, 1500000)
	assert_eq(mid.size(), 2)
	assert_eq(mid[0]["index"], 2)
	assert_eq(mid[0]["time_us"], 1000000)
	assert_eq(mid[1]["index"], 3)
	assert_eq(mid[1]["time_us"], 1500000)
	assert_eq(m.beats_between(1000000, 1000000).size(), 0)
	assert_eq(m.beats_between(2000000, 1000000).size(), 0)
	# Disabled metronome is silent.
	m.enabled = false
	assert_eq(m.beats_between(-1, 2000000).size(), 0)
	m.enabled = true
	# Different tempo and 3/4 accents.
	m.set_bpm(100.0)
	assert_almost_eq(m.beat_interval_us(), 600000.0, 0.001)
	m.beats_per_bar = 3
	var beats_100: Array[Dictionary] = m.beats_between(-1, 1800000)
	assert_eq(beats_100.size(), 4)
	assert_eq(beats_100[3]["time_us"], 1800000)
	assert_true(beats_100[0]["accent"])
	assert_true(beats_100[3]["accent"], "bar downbeat every 3 beats")
	assert_false(beats_100[1]["accent"])
	assert_false(beats_100[2]["accent"])
	# BPM clamping and invalid values ignored.
	m.set_bpm(999.0)
	assert_almost_eq(m.bpm, 320.0, 0.0001)
	m.set_bpm(1.0)
	assert_almost_eq(m.bpm, 20.0, 0.0001)
	m.set_bpm(96.0)
	m.set_bpm(NAN)
	assert_almost_eq(m.bpm, 96.0, 0.0001)
	# Grid origin shifts beat 0.
	var shifted := Metronome.new(120.0, 4, 4000000)
	var origin_beats: Array[Dictionary] = shifted.beats_between(3999999, 5000000)
	assert_eq(origin_beats.size(), 3)
	assert_eq(origin_beats[0]["index"], 0)
	assert_eq(origin_beats[0]["time_us"], 4000000)
	assert_eq(origin_beats[1]["time_us"], 4500000)
	assert_eq(origin_beats[2]["time_us"], 5000000)
	assert_eq(shifted.beats_between(-1, 3999999).size(), 0)


# ---------------------------------------------------------------------------
# Timeline filter / slice
# ---------------------------------------------------------------------------


func test_timeline_filter_by_hand() -> void:
	var base := _timeline()
	assert_eq(base.note_count(), 9)
	assert_eq(base.first_start_us(), 4000000)
	var base_snapshot: Dictionary = base.to_dict()
	var lh: MusicalTimeline = base.filter_by_hand(L)
	assert_eq(lh.note_count(), 3)
	assert_eq(lh.title, "practice-base")
	var lh_midis: Array[int] = []
	for i in range(lh.note_count()):
		assert_eq(lh.notes[i].hand_id, L)
		assert_eq(lh.notes[i].id, i + 1, "filtered notes are renumbered from 1")
		lh_midis.append(lh.notes[i].midi_note)
	assert_eq(lh_midis, [48, 55, 48])
	var rh: MusicalTimeline = base.filter_by_hand(R)
	assert_eq(rh.note_count(), 6)
	var rh_midis: Array[int] = []
	for i in range(rh.note_count()):
		assert_eq(rh.notes[i].hand_id, R)
		assert_eq(rh.notes[i].id, i + 1)
		rh_midis.append(rh.notes[i].midi_note)
	assert_eq(rh_midis, [64, 65, 67, 65, 64, 60])
	# Both hands returns an independent copy with identical pitch order.
	var both: MusicalTimeline = base.filter_by_hand(0)
	assert_eq(both.note_count(), 9)
	for i in range(9):
		assert_eq(both.notes[i].midi_note, base.notes[i].midi_note)
		assert_eq(both.notes[i].start_us, base.notes[i].start_us)
	both.notes[0].midi_note = 1
	both.notes[0].start_us = 0
	assert_eq(base.to_dict(), base_snapshot, "source timeline must never be mutated")
	# Unknown hand yields an empty timeline.
	assert_eq(base.filter_by_hand(3).note_count(), 0)


func test_timeline_slice_boundaries() -> void:
	var base := _timeline()
	var base_snapshot: Dictionary = base.to_dict()
	var first_bar: MusicalTimeline = base.slice(4000000, 6000000)
	assert_eq(first_bar.note_count(), 6, "notes starting in [4.0 s, 6.0 s)")
	var starts: Array[int] = []
	for i in range(first_bar.note_count()):
		assert_eq(first_bar.notes[i].id, i + 1)
		starts.append(first_bar.notes[i].start_us)
		assert_true(
			first_bar.notes[i].start_us >= 4000000 and first_bar.notes[i].start_us < 6000000
		)
	assert_eq(starts, [4000000, 4000000, 4500000, 5000000, 5000000, 5500000])
	# Note starting exactly at loop end is excluded; note at loop start is included.
	var second: MusicalTimeline = base.slice(6000000, 9000000)
	assert_eq(second.note_count(), 2)
	assert_eq(second.notes[0].midi_note, 48)
	assert_eq(second.notes[1].midi_note, 64)
	assert_eq(second.notes[0].start_us, 6000000)
	var last: MusicalTimeline = base.slice(9000000, 10000000)
	assert_eq(last.note_count(), 1)
	assert_eq(last.notes[0].midi_note, 60)
	assert_eq(base.slice(10000000, 12000000).note_count(), 0)
	assert_eq(base.slice(6000000, 6000000).note_count(), 0)
	assert_eq(base.slice(8000000, 6000000).note_count(), 0)
	# Combined hand filter + slice.
	var rh_bar: MusicalTimeline = base.filter_by_hand(R).slice(4000000, 6000000)
	assert_eq(rh_bar.note_count(), 4)
	assert_eq(rh_bar.get_midi_range(), Vector2i(64, 67))
	assert_eq(rh_bar.duration_us(), 5500000 + 400000)
	assert_eq(rh_bar.first_start_us(), 4000000)
	# Original untouched.
	assert_eq(base.to_dict(), base_snapshot)


# ---------------------------------------------------------------------------
# PracticeSession
# ---------------------------------------------------------------------------


func test_session_configuration_validation() -> void:
	var session := PracticeSession.new()
	var base := _timeline()
	assert_false(session.is_configured())
	assert_eq(session.start(0), false)
	var errors: PackedStringArray = session.configure(null)
	assert_gt(float(errors.size()), 0.0)
	assert_true("; ".join(errors).contains("Source timeline"))
	assert_false(session.is_configured())
	var invalid_cases: Array = [
		[{"fingering_mode": 99}, "fingering_mode"],
		[{"practice_hand": 3}, "practice_hand"],
		[{"speed": 0.1}, "speed"],
		[{"speed": 2.5}, "speed"],
		[{"loop_enabled": true, "loop_start_us": 5000000, "loop_end_us": 5000000}, "loop_end_us"],
		[{"loop_enabled": true, "loop_start_us": 6000000, "loop_end_us": 5000000}, "loop_end_us"],
		[{"loop_enabled": true, "loop_start_us": -1, "loop_end_us": 1000000}, "loop_start_us"],
		[{"bpm": 10.0}, "bpm"],
		[{"bpm": 400.0}, "bpm"],
		[{"beats_per_bar": 0}, "beats_per_bar"],
		[{"beats_per_bar": 64}, "beats_per_bar"],
		[{"finish_tail_us": -1}, "finish_tail_us"],
	]
	for item in invalid_cases:
		errors = session.configure(base, item[0])
		assert_gt(float(errors.size()), 0.0, "options %s should fail" % str(item[0]))
		assert_true("; ".join(errors).contains(item[1]), "error should mention %s" % item[1])
		assert_false(session.is_configured())
	# Defaults.
	errors = session.configure(base)
	assert_eq(errors.size(), 0)
	assert_true(session.is_configured())
	assert_eq(session.section_timeline.note_count(), 9)
	assert_eq(session.gameplay.get_timeline(), session.section_timeline)
	assert_eq(session.gameplay.fingering_mode, FREE)
	assert_eq(session.practice_hand, 0)
	assert_eq(session.speed, 1.0)
	assert_false(session.loop_enabled)
	assert_false(session.metronome.enabled)
	assert_almost_eq(session.metronome.bpm, 120.0, 0.0001)
	assert_eq(session.metronome.beats_per_bar, 4)
	assert_eq(session.metronome.grid_origin_us, 0)
	# Full options: LEFT hand, loop 4.0-7.0 s, 0.5x, 96 BPM in 3/4, guidance.
	errors = (
		session
		. configure(
			base,
			{
				"fingering_mode": GUIDANCE,
				"practice_hand": L,
				"loop_enabled": true,
				"loop_start_us": 4000000,
				"loop_end_us": 7000000,
				"speed": 0.5,
				"metronome_enabled": true,
				"bpm": 96.0,
				"beats_per_bar": 3,
				"finish_tail_us": 1000000,
			}
		)
	)
	assert_eq(errors.size(), 0)
	assert_eq(session.gameplay.fingering_mode, GUIDANCE)
	assert_eq(session.section_timeline.note_count(), 3, "only left-hand notes inside the loop")
	for i in range(session.section_timeline.note_count()):
		assert_eq(session.section_timeline.notes[i].hand_id, L)
	assert_eq(session.loop_length_us(), 3000000)
	assert_eq(session.section_end_us(), 6850000)
	assert_almost_eq(session.speed, 0.5, 0.0001)
	assert_true(session.metronome.enabled)
	assert_almost_eq(session.metronome.bpm, 96.0, 0.0001)
	assert_eq(session.metronome.beats_per_bar, 3)
	assert_eq(session.metronome.grid_origin_us, 4000000)
	assert_eq(session.finish_tail_us, 1000000)


func test_session_clock_speed_and_pause() -> void:
	var session := PracticeSession.new()
	var base := MusicalTimeline.from_note_list([_entry(60, 10000000, R)], "long")
	assert_eq(session.configure(base, {"speed": 1.0, "finish_tail_us": 100000000}).size(), 0)
	assert_true(session.start(0))
	var tick: Dictionary = session.tick(0)
	assert_eq(tick["song_time_us"], 0)
	assert_true(tick["playing"])
	assert_false(tick["paused"])
	assert_false(tick["finished"])
	tick = session.tick(1000000)
	assert_eq(tick["song_time_us"], 1000000)
	# 0.5x speed preserves position at the moment of change.
	assert_almost_eq(session.set_speed(0.5, 1000000), 0.5, 0.0001)
	assert_eq(session.tick(1000000)["song_time_us"], 1000000)
	assert_eq(session.tick(2000000)["song_time_us"], 1500000)
	assert_eq(session.tick(3000000)["song_time_us"], 2000000)
	assert_eq(session.get_current_song_time(3000000), 2000000)
	# 2x speed from 2.0 s at raw 3.0 s.
	assert_almost_eq(session.set_speed(2.0, 3000000), 2.0, 0.0001)
	assert_eq(session.tick(3500000)["song_time_us"], 3000000)
	# Pause freezes song time and beats; resume continues at the new speed.
	session.pause(4000000)
	assert_true(session.is_paused())
	assert_eq(session.get_current_song_time(4000000), 4000000)
	var paused_tick: Dictionary = session.tick(9000000)
	assert_eq(paused_tick["song_time_us"], 4000000)
	assert_true(paused_tick["paused"])
	assert_eq((paused_tick["beats"] as Array).size(), 0)
	session.resume(10000000)
	assert_false(session.is_paused())
	assert_eq(session.tick(10500000)["song_time_us"], 5000000)
	# Clamping and invalid speed.
	assert_almost_eq(session.set_speed(10.0, 10500000), 2.0, 0.0001)
	assert_almost_eq(session.set_speed(0.01, 10500000), 0.25, 0.0001)
	assert_almost_eq(session.set_speed(NAN, 10500000), 0.25, 0.0001)
	# Restart with an explicit starting song position (selftest-style lead-in).
	assert_eq(session.configure(base, {"speed": 1.0, "finish_tail_us": 100000000}).size(), 0)
	assert_true(session.start(0, 3700000))
	assert_eq(session.tick(250000)["song_time_us"], 3950000)
	assert_eq(session.tick(300000)["song_time_us"], 4000000)
	assert_eq(session.get_current_song_time(400000), 4100000)
	# restart() resets to the default start (0) — not the previous offset.
	assert_true(session.restart(5000000))
	assert_eq(session.tick(5000000)["song_time_us"], 0)


func test_session_finish_rules() -> void:
	var session := PracticeSession.new()
	var signals: Array = []
	session.finished.connect(func() -> void: signals.append("finished"))
	var base := MusicalTimeline.from_note_list([_entry(60, 1000000, R, 2, 200000)], "single")
	# finish_tail_us = 1.0 s -> section end 1.2 s + 1.0 s = 2.2 s boundary.
	assert_eq(session.configure(base, {"finish_tail_us": 1000000}).size(), 0)
	assert_true(session.start(0))
	assert_false(bool(session.tick(1000000)["finished"]))
	assert_false(bool(session.tick(2000000)["finished"]))
	# Pending note not yet advanced to a miss: even far past the tail it is not finished.
	assert_false(bool(session.tick(5000000)["finished"]))
	assert_false(session.is_finished())
	# Once the miss is recorded, the next tick sees no pending notes and song past the
	# tail (section end 1.2 s + tail 1.0 s = 2.2 s) -> finishes exactly once.
	var missed: Array[JudgementRecord] = session.gameplay.advance_to(5000000)
	assert_eq(missed.size(), 1)
	var done: Dictionary = session.tick(5000001)
	assert_true(done["finished"])
	assert_false(done["playing"])
	assert_true(session.is_finished())
	assert_false(session.is_playing())
	assert_eq(signals.size(), 1)
	# Subsequent ticks are inert and do not re-emit.
	var later: Dictionary = session.tick(9000000)
	assert_true(later["finished"])
	assert_eq(later["song_time_us"], done["song_time_us"])
	assert_eq(signals.size(), 1)
	# Empty section (hand filter removes every note) finishes after the tail boundary.
	assert_eq(session.configure(base, {"practice_hand": L, "finish_tail_us": 1000000}).size(), 0)
	assert_eq(session.section_timeline.note_count(), 0)
	assert_true(session.start(0))
	assert_false(bool(session.tick(1000000)["finished"]), "empty section ends at 0 + tail 1.0 s")
	assert_true(bool(session.tick(1000001)["finished"]))


func test_loop_wrap_metronome_and_pass_stats() -> void:
	var session := PracticeSession.new()
	var base := _timeline()
	var beat_log: Array = []
	var wrap_log: Array = []
	session.beat.connect(
		func(index: int, accent: bool, ts: int) -> void: beat_log.append([index, accent, ts])
	)
	session.loop_restarted.connect(
		func(pass_index: int, stats: Dictionary) -> void:
			wrap_log.append([pass_index, int(stats["judged_count"]), int(stats["perfect_count"])])
	)
	var options: Dictionary = {
		"loop_enabled": true,
		"loop_start_us": 4000000,
		"loop_end_us": 6000000,
		"speed": 1.0,
		"metronome_enabled": true,
		"bpm": 120.0,
		"beats_per_bar": 4,
	}
	assert_eq(session.configure(base, options).size(), 0)
	assert_eq(session.section_timeline.note_count(), 6, "notes starting in [4.0 s, 6.0 s)")
	assert_true(session.start(0))
	var tick: Dictionary = session.tick(0)
	assert_eq(tick["song_time_us"], 4000000, "looping starts at loop_start")
	assert_false(tick["wrapped"])
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 0)
	assert_true(tick["beats"][0]["accent"])
	assert_eq(beat_log, [[0, true, 4000000]])
	# Judge one note during pass 1.
	session.process_detection(_det(64, 4000000, 1))
	var stats1: Dictionary = session.gameplay.get_stats()
	assert_eq(stats1["judged_count"], 1)
	assert_eq(stats1["perfect_count"], 1)
	# Advance to 4.5, 5.0, 5.5 s listening to the beat signals.
	for raw in [500000, 1000000, 1500000]:
		tick = session.tick(raw)
		assert_false(tick["wrapped"])
		assert_eq(tick["song_time_us"], 4000000 + int(raw))
	assert_eq(
		beat_log,
		[[0, true, 4000000], [1, false, 4500000], [2, false, 5000000], [3, false, 5500000]]
	)
	tick = session.tick(1750000)
	assert_eq((tick["beats"] as Array).size(), 0)
	# Reaching loop_end at raw 2.0 s wraps to loop_start, resets gameplay, stores stats.
	tick = session.tick(2000000)
	assert_true(tick["wrapped"])
	assert_eq(tick["wraps"], 1)
	assert_eq(tick["song_time_us"], 4000000)
	assert_eq(tick["pass_index"], 1)
	var wrap_beats: Array = tick["beats"]
	assert_eq(wrap_beats.size(), 1, "beat at loop_end is replaced by restarted beat 0")
	assert_eq(wrap_beats[0]["index"], 0)
	assert_eq(wrap_beats[0]["time_us"], 4000000)
	assert_true(wrap_beats[0]["accent"])
	assert_eq(beat_log.size(), 5)
	assert_eq(beat_log[4], [0, true, 4000000])
	assert_eq(wrap_log, [[1, 1, 1]])
	var reset_stats: Dictionary = session.gameplay.get_stats()
	assert_eq(reset_stats["judged_count"], 0)
	assert_eq(reset_stats["pending_count"], 6)
	assert_eq(session.get_pass_stats().size(), 1)
	assert_eq(session.get_pass_stats()[0]["judged_count"], 1)
	assert_eq(session.get_pass_index(), 1)
	# Pass 2: the same note can be judged again; a wrap at 4.75 s? no — 5.0 s etc.
	session.process_detection(_det(64, 4000000, 2))
	assert_eq(session.gameplay.get_stats()["judged_count"], 1)
	tick = session.tick(2750000)  # anchor_raw=2.0 s, anchor_song=4.0 s -> 4.75 s
	assert_eq(tick["song_time_us"], 4750000)
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 1)
	assert_eq(tick["beats"][0]["time_us"], 4500000)
	# Multi-pass jump: raw 10.0 s is 8.0 s after the wrap anchor -> 4 passes of 2.0 s.
	tick = session.tick(10000000)
	assert_true(tick["wrapped"])
	assert_eq(tick["wraps"], 4)
	assert_eq(tick["pass_index"], 5)
	assert_eq(tick["song_time_us"], 4000000)
	assert_eq(session.get_pass_stats().size(), 2, "one snapshot per wrap event")
	assert_eq(session.get_pass_stats()[1]["judged_count"], 1)
	assert_eq(session.get_pass_index(), 5)
	assert_eq(session.gameplay.get_stats()["judged_count"], 0)
	# `wrapped`/`wraps` keys always exist on normal ticks.
	tick = session.tick(1000001)
	assert_false(tick["wrapped"])
	assert_eq(tick["wraps"], 0)


func test_hand_specific_practice_and_fingering_mode() -> void:
	var session := PracticeSession.new()
	var base := _timeline()
	assert_eq(session.configure(base, {"practice_hand": L}).size(), 0)
	assert_eq(session.section_timeline.note_count(), 3)
	assert_eq(session.gameplay.get_stats()["total_notes"], 3)
	assert_true(session.start(0))
	# A right-hand note is not part of the left-hand section and counts as an extra note.
	var no_score: Array[JudgementRecord] = session.process_detection(_det(64, 4000000, 1))
	assert_eq(no_score.size(), 0)
	assert_eq(session.gameplay.get_stats()["extra_note_count"], 1)
	# The left-hand C3 at 4.0 s is judged; 50 ms late -> GREAT.
	var scored: Array[JudgementRecord] = session.process_detection(_det(48, 4050000, 2))
	assert_eq(scored.size(), 1)
	assert_eq(scored[0].grade, OPVRTypes.JudgementGrade.GREAT)
	assert_eq(session.gameplay.get_stats()["judged_count"], 1)
	assert_eq(session.gameplay.get_stats()["total_notes"], 3)
	# Switching to right-hand-only section via reconfigure.
	assert_eq(session.configure(base, {"practice_hand": R}).size(), 0)
	assert_eq(session.section_timeline.note_count(), 6)
	assert_true(session.start(0))
	var rh_hit: Array[JudgementRecord] = session.process_detection(_det(64, 4000000, 3))
	assert_eq(rh_hit.size(), 1)
	assert_eq(rh_hit[0].grade, OPVRTypes.JudgementGrade.PERFECT)
	# Fingering mode switching via the session updates the judge and existing records.
	var tune := MusicalTimeline.from_note_list([_entry(60, 1000000, R, F2, 200000)], "finger")
	assert_eq(session.configure(tune, {"fingering_mode": GUIDANCE}).size(), 0)
	assert_eq(session.gameplay.fingering_mode, GUIDANCE)
	assert_true(session.start(0))
	var wrong: Array[JudgementRecord] = session.process_detection(_det(60, 1000000, 4, R, F1))
	assert_eq(wrong.size(), 1)
	assert_eq(wrong[0].finger_match, OPVRTypes.FingerMatch.WRONG)
	assert_almost_eq(wrong[0].weight, 0.5, 0.0001)
	session.set_fingering_mode(FREE)
	assert_eq(session.fingering_mode, FREE)
	assert_eq(session.gameplay.fingering_mode, FREE)
	assert_eq(
		session.gameplay.get_record(wrong[0].note_id).finger_match,
		OPVRTypes.FingerMatch.NOT_REQUIRED
	)
	assert_almost_eq(session.gameplay.get_stats()["accuracy"], 1.0, 0.0001)
	# Restart keeps the updated fingering mode.
	session.set_fingering_mode(GUIDANCE)
	assert_true(session.restart(5000))
	assert_eq(session.gameplay.fingering_mode, GUIDANCE)
	assert_eq(session.gameplay.get_stats()["judged_count"], 0)
	# Invalid modes are ignored.
	session.set_fingering_mode(99)
	assert_eq(session.fingering_mode, GUIDANCE)


func test_speed_loop_metronome_toggle_and_restart() -> void:
	var session := PracticeSession.new()
	var base := _timeline()
	var options: Dictionary = {
		"loop_enabled": true,
		"loop_start_us": 4000000,
		"loop_end_us": 5000000,
		"speed": 0.5,
		"metronome_enabled": true,
		"bpm": 120.0,
		"beats_per_bar": 4,
	}
	assert_eq(session.configure(base, options).size(), 0)
	assert_eq(session.section_timeline.note_count(), 3, "[4.0 s, 5.0 s) excludes the note at 5.0 s")
	assert_true(session.start(0))
	var tick: Dictionary = session.tick(0)
	assert_eq(tick["song_time_us"], 4000000)
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(session.get_current_song_time(1000000), 4500000, "0.5x speed")
	tick = session.tick(1000000)
	assert_eq(tick["song_time_us"], 4500000)
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 1)
	tick = session.tick(1500000)
	assert_eq(tick["song_time_us"], 4750000)
	assert_eq((tick["beats"] as Array).size(), 0)
	# 2.0 s real time = 1.0 s song time: wrap back to 4.0 s; beat at 5.0 s is not clicked.
	tick = session.tick(2000000)
	assert_true(tick["wrapped"])
	assert_eq(tick["song_time_us"], 4000000)
	assert_eq(tick["pass_index"], 1)
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 0)
	assert_eq(tick["beats"][0]["time_us"], 4000000)
	assert_eq(session.get_current_song_time(2500000), 4250000)
	# Disabling the metronome suppresses clicks (and keeps advancing).
	session.set_metronome_enabled(false)
	tick = session.tick(3000000)  # song 4.5 s
	assert_eq(tick["song_time_us"], 4500000)
	assert_eq((tick["beats"] as Array).size(), 0)
	tick = session.tick(3500000)  # song 4.75 s
	assert_eq(tick["song_time_us"], 4750000)
	assert_eq((tick["beats"] as Array).size(), 0)
	# Re-enabling mid-pass does not replay missed beats; the next wrap emits beat 0.
	session.set_metronome_enabled(true)
	tick = session.tick(4000000)  # song 5.0 s -> wrap
	assert_true(tick["wrapped"])
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 0)
	assert_eq(session.get_pass_stats().size(), 2, "two wraps completed")
	# Restart clears pass statistics and resets gameplay.
	assert_true(session.restart(10000000))
	assert_eq(session.get_pass_index(), 0)
	assert_eq(session.get_pass_stats().size(), 0)
	assert_eq(session.gameplay.get_stats()["judged_count"], 0)
	assert_eq(session.gameplay.get_pending_note_ids().size(), 3)
	tick = session.tick(10000000)
	assert_eq(tick["song_time_us"], 4000000)
	assert_eq((tick["beats"] as Array).size(), 1)
	assert_eq(tick["beats"][0]["index"], 0)
