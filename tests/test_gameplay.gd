extends TestCase
## Tests for GameplayEngine: timing grades, misses, extra notes, fingering modes,
## provisional->confirmed upgrades, finger attachment, scoring/accuracy/combo.

const MIDI := OPVRTypes.DetectionSource.MIDI
const HAND := OPVRTypes.DetectionSource.HAND_CONTACT
const L := OPVRTypes.HandId.LEFT
const R := OPVRTypes.HandId.RIGHT
const F1 := OPVRTypes.FingerId.THUMB
const F2 := OPVRTypes.FingerId.INDEX
const F3 := OPVRTypes.FingerId.MIDDLE
const F5 := OPVRTypes.FingerId.LITTLE
const P := OPVRTypes.JudgementGrade.PERFECT
const G := OPVRTypes.JudgementGrade.GREAT
const GD := OPVRTypes.JudgementGrade.GOOD
const MS := OPVRTypes.JudgementGrade.MISS

var engine: GameplayEngine


func before_each() -> void:
	engine = GameplayEngine.new()


func _entry(
	midi: int,
	start_us: int,
	duration_us: int = 200000,
	hand: int = OPVRTypes.HandId.UNKNOWN,
	finger: int = OPVRTypes.FingerId.UNKNOWN
) -> Dictionary:
	return {
		"midi_note": midi,
		"start_us": start_us,
		"duration_us": duration_us,
		"hand_id": hand,
		"finger_id": finger
	}


func _det(
	midi: int,
	ts: int,
	status: int = OPVRTypes.DetectionStatus.CONFIRMED,
	source: int = MIDI,
	hand: int = OPVRTypes.HandId.UNKNOWN,
	finger: int = OPVRTypes.FingerId.UNKNOWN,
	finger_conf: float = 0.0,
	event_id: int = 0,
	correlates: int = 0,
	velocity: int = 80,
	event_type: int = OPVRTypes.NoteEventType.NOTE_ON
) -> NoteDetection:
	var det := NoteDetection.new()
	det.event_type = event_type
	det.timestamp_us = ts
	det.midi_note = midi
	det.velocity = velocity
	det.source = source
	det.status = status
	det.confidence = 1.0 if status == OPVRTypes.DetectionStatus.CONFIRMED else 0.8
	det.hand_id = hand
	det.finger_id = finger
	det.finger_confidence = finger_conf
	det.event_id = event_id
	det.correlates_with_id = correlates
	return det


func _setup_single(
	midi: int = 60,
	start_us: int = 1000000,
	hand: int = OPVRTypes.HandId.UNKNOWN,
	finger: int = OPVRTypes.FingerId.UNKNOWN,
	mode: int = OPVRTypes.FingeringMode.FREE
) -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(midi, start_us, 200000, hand, finger)], "single"),
		mode
	)


func test_timing_grade_boundaries() -> void:
	var cases: Array = [
		[0, P],
		[45000, P],
		[-45000, P],
		[45001, G],
		[-45001, G],
		[90000, G],
		[-90000, G],
		[90001, GD],
		[-90001, GD],
		[140000, GD],
		[-140000, GD],
	]
	for item in cases:
		_setup_single(60, 1000000)
		var ts: int = 1000000 + int(item[0])
		var out: Array[JudgementRecord] = engine.process_detection(
			_det(
				60,
				ts,
				OPVRTypes.DetectionStatus.CONFIRMED,
				MIDI,
				OPVRTypes.HandId.UNKNOWN,
				OPVRTypes.FingerId.UNKNOWN,
				0.0,
				1
			)
		)
		assert_eq(out.size(), 1, "error %d us must be judged" % int(item[0]))
		assert_eq(out[0].grade, item[1], "error %d us" % int(item[0]))
		assert_eq(out[0].timing_error_us, int(item[0]))
		assert_true(out[0].confirmed)
		assert_false(out[0].provisional)
		assert_true(out[0].is_hit())
	# Just outside the Good window: not judged, becomes an extra note and later a miss.
	_setup_single(60, 1000000)
	var late_error: int = 140001
	var out_late: Array[JudgementRecord] = engine.process_detection(_det(60, 1000000 + late_error))
	assert_eq(out_late.size(), 0)
	var stats: Dictionary = engine.get_stats()
	assert_eq(stats["extra_note_count"], 1)
	var missed: Array[JudgementRecord] = engine.advance_to(1000000 + late_error + 1)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].grade, MS)


func test_miss_generation_at_window_boundary_and_once_only() -> void:
	engine.setup(
		MusicalTimeline.from_note_list(
			[_entry(60, 1000000), _entry(64, 2000000), _entry(67, 3000000)]
		),
		OPVRTypes.FingeringMode.FREE
	)
	# Exactly at the late boundary: still pending.
	var none: Array[JudgementRecord] = engine.advance_to(1140000)
	assert_eq(none.size(), 0)
	var first_miss: Array[JudgementRecord] = engine.advance_to(1140001)
	assert_eq(first_miss.size(), 1)
	assert_eq(first_miss[0].midi_note, 60)
	assert_eq(first_miss[0].grade, MS)
	assert_eq(first_miss[0].finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)
	assert_eq(first_miss[0].timing_weight, 0.0)
	assert_eq(first_miss[0].weight, 0.0)
	assert_false(first_miss[0].is_hit())
	assert_eq(engine.get_pending_note_ids(), [2, 3])
	var stats: Dictionary = engine.get_stats()
	assert_eq(stats["miss_count"], 1)
	assert_eq(stats["judged_count"], 1)
	assert_eq(stats["pending_count"], 2)
	assert_almost_eq(stats["accuracy"], 0.0, 0.0001)
	assert_eq(stats["combo"], 0)
	# Calling advance at the same time again does not duplicate the miss.
	assert_eq(engine.advance_to(1140001).size(), 0)
	# Jump ahead: both remaining notes miss, in timeline order.
	var rest: Array[JudgementRecord] = engine.advance_to(10000000)
	assert_eq(rest.size(), 2)
	assert_eq(rest[0].midi_note, 64)
	assert_eq(rest[1].midi_note, 67)
	assert_eq(engine.get_stats()["miss_count"], 3)
	assert_eq(engine.get_stats()["judged_count"], 3)
	assert_eq(engine.advance_to(20000000).size(), 0)


func test_extra_notes_and_nearest_pending_selection() -> void:
	var extra_notes: Array = []
	engine.extra_note.connect(func(midi: int, ts: int) -> void: extra_notes.append([midi, ts]))
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000), _entry(60, 2000000)]),
		OPVRTypes.FingeringMode.FREE
	)
	var hit1: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1030000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			1
		)
	)
	assert_eq(hit1.size(), 1)
	assert_eq(hit1[0].grade, P)
	assert_eq(hit1[0].timing_error_us, 30000)
	var hit2: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			2130000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			2
		)
	)
	assert_eq(hit2.size(), 1)
	assert_eq(hit2[0].grade, GD)
	assert_eq(hit2[0].timing_error_us, 130000)
	# Stray notes count as extras and never score.
	var stray: Array[JudgementRecord] = engine.process_detection(
		_det(
			65,
			1500000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			3
		)
	)
	assert_eq(stray.size(), 0)
	assert_eq(engine.process_detection(_det(60, 5000000)).size(), 0)
	var stats: Dictionary = engine.get_stats()
	assert_eq(stats["extra_note_count"], 2)
	assert_eq(stats["judged_count"], 2)
	assert_almost_eq(stats["accuracy"], 0.7, 0.0001)
	assert_eq(extra_notes, [[65, 1500000], [60, 5000000]])
	# Nearest pending note wins: notes at 1.000 s and 1.080 s, hit at 1.070 s.
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000), _entry(60, 1080000)]),
		OPVRTypes.FingeringMode.FREE
	)
	var near: Array[JudgementRecord] = engine.process_detection(_det(60, 1070000))
	assert_eq(near.size(), 1)
	assert_eq(near[0].note_id, 2, "the 1.080 s note is 10 ms away, the 1.000 s note is 70 ms away")
	assert_eq(near[0].timing_error_us, -10000)
	assert_eq(engine.get_pending_note_ids(), [1])


func test_free_fingering_ignores_required_finger() -> void:
	_setup_single(60, 1000000, R, F2, OPVRTypes.FingeringMode.FREE)
	var out: Array[JudgementRecord] = engine.process_detection(
		_det(60, 1000000, OPVRTypes.DetectionStatus.CONFIRMED, HAND, L, F1, 0.9, 1)
	)
	assert_eq(out.size(), 1)
	var rec: JudgementRecord = out[0]
	assert_eq(rec.grade, P)
	assert_eq(
		rec.finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED, "free mode never penalises fingering"
	)
	assert_eq(rec.hand_id, L, "actual finger is still recorded")
	assert_eq(rec.finger_id, F1)
	assert_eq(rec.required_hand_id, R)
	assert_eq(rec.required_finger_id, F2)
	assert_almost_eq(rec.weight, 1.0, 0.0001)
	var stats: Dictionary = engine.get_stats()
	assert_almost_eq(stats["accuracy"], 1.0, 0.0001)
	assert_eq(stats["combo"], 1)
	assert_eq(stats["wrong_finger_count"], 0)
	# MIDI-only (no finger data) is also fine in free mode.
	_setup_single(60, 1000000, R, F2, OPVRTypes.FingeringMode.FREE)
	var midi_only: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1000000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			1
		)
	)
	assert_eq(midi_only[0].finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)


func test_guidance_fingering_correct_wrong_and_unknown() -> void:
	(
		engine
		. setup(
			(
				MusicalTimeline
				. from_note_list(
					[
						_entry(60, 1000000, 200000, R, F2),
						_entry(64, 2000000, 200000, R, F3),
						_entry(67, 3000000, 200000, L, F1),
						_entry(72, 4000000, 200000, R, F5),
					]
				)
			),
			OPVRTypes.FingeringMode.GUIDANCE
		)
	)
	# 1) Correct finger.
	var r1: Array[JudgementRecord] = engine.process_detection(
		_det(60, 1000000, OPVRTypes.DetectionStatus.CONFIRMED, HAND, R, F2, 0.9, 1)
	)
	assert_eq(r1[0].finger_match, OPVRTypes.FingerMatch.CORRECT)
	assert_almost_eq(r1[0].weight, 1.0, 0.0001)
	assert_eq(engine.get_stats()["combo"], 1)
	# 2) Wrong finger: timing credit halved, combo broken.
	var r2: Array[JudgementRecord] = engine.process_detection(
		_det(64, 2000000, OPVRTypes.DetectionStatus.CONFIRMED, HAND, R, F1, 0.9, 2)
	)
	assert_eq(r2[0].grade, P)
	assert_eq(r2[0].finger_match, OPVRTypes.FingerMatch.WRONG)
	assert_almost_eq(r2[0].timing_weight, 1.0, 0.0001)
	assert_almost_eq(r2[0].finger_weight, 0.5, 0.0001)
	assert_almost_eq(r2[0].weight, 0.5, 0.0001)
	var s2: Dictionary = engine.get_stats()
	assert_eq(s2["combo"], 0)
	assert_eq(s2["max_combo"], 1)
	assert_eq(s2["wrong_finger_count"], 1)
	assert_almost_eq(s2["accuracy"], 0.75, 0.0001)
	assert_eq(s2["total_score"], 150)
	# 3) Unknown finger (MIDI only): full timing credit, combo continues, finger unknown.
	var r3: Array[JudgementRecord] = engine.process_detection(
		_det(
			67,
			3000000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			3
		)
	)
	assert_eq(r3[0].finger_match, OPVRTypes.FingerMatch.UNKNOWN)
	assert_almost_eq(r3[0].weight, 1.0, 0.0001)
	var s3: Dictionary = engine.get_stats()
	assert_eq(s3["combo"], 1)
	assert_almost_eq(s3["accuracy"], 2.5 / 3.0, 0.0001)
	# 4) Miss breaks combo and adds a zero-weight judgement.
	var miss: Array[JudgementRecord] = engine.advance_to(4140001)
	assert_eq(miss.size(), 1)
	assert_eq(miss[0].grade, MS)
	assert_eq(miss[0].finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)
	var s4: Dictionary = engine.get_stats()
	assert_eq(s4["judged_count"], 4)
	assert_eq(s4["miss_count"], 1)
	assert_eq(s4["combo"], 0)
	assert_eq(s4["max_combo"], 1)
	assert_almost_eq(s4["accuracy"], 2.5 / 4.0, 0.0001)
	# 5) Late finger attachment for note 3 resolves its finger_match.
	var attach: Array[JudgementRecord] = engine.process_detection(
		_det(
			67,
			3050000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			HAND,
			L,
			F1,
			0.85,
			4,
			3,
			0,
			OPVRTypes.NoteEventType.FINGER_ASSIGNED
		)
	)
	assert_eq(attach.size(), 1)
	assert_eq(attach[0].note_id, 3)
	assert_eq(attach[0].finger_match, OPVRTypes.FingerMatch.CORRECT)
	assert_eq(attach[0].hand_id, L)
	assert_eq(attach[0].finger_id, F1)
	assert_eq(attach[0].revision, 2)
	assert_eq(attach[0].detection_status, OPVRTypes.DetectionStatus.CONFIRMED)
	# Revising note 1 to a wrong finger lowers accuracy and clears the max combo run.
	var revise: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1060000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			HAND,
			R,
			F5,
			0.85,
			5,
			1,
			0,
			OPVRTypes.NoteEventType.FINGER_ASSIGNED
		)
	)
	assert_eq(revise.size(), 1)
	assert_eq(revise[0].finger_match, OPVRTypes.FingerMatch.WRONG)
	assert_almost_eq(revise[0].weight, 0.5, 0.0001)
	var s5: Dictionary = engine.get_stats()
	assert_almost_eq(s5["accuracy"], 2.0 / 4.0, 0.0001)
	assert_eq(s5["wrong_finger_count"], 2)
	assert_eq(s5["combo"], 0)
	assert_eq(
		s5["max_combo"], 1, "note 1 wrong breaks the run; note 2 wrong, note 3 hit, note 4 miss"
	)


func test_provisional_estimate_upgraded_in_place_by_confirmation() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000), _entry(64, 2000000)]),
		OPVRTypes.FingeringMode.FREE
	)
	# Estimated hand contact onset arrives first and is judged provisionally.
	var est: Array[JudgementRecord] = engine.process_detection(
		_det(60, 1010000, OPVRTypes.DetectionStatus.ESTIMATED, HAND, R, F2, 0.8, 5)
	)
	assert_eq(est.size(), 1)
	var rec: JudgementRecord = est[0]
	assert_eq(rec.grade, P)
	assert_eq(rec.detection_status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_true(rec.provisional)
	assert_false(rec.confirmed)
	assert_eq(rec.hand_id, R)
	assert_eq(rec.finger_id, F2)
	assert_eq(rec.revision, 1)
	var s1: Dictionary = engine.get_stats()
	assert_eq(s1["judged_count"], 1)
	assert_eq(s1["provisional_count"], 1)
	assert_eq(s1["confirmed_hit_count"], 0)
	assert_almost_eq(s1["accuracy"], 1.0, 0.0001)
	# MIDI confirmation correlates with the provisional event: same record, no double score.
	var conf: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1025000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			6,
			5,
			100
		)
	)
	assert_eq(conf.size(), 1)
	assert_eq(conf[0], rec, "same record object is revised in place")
	assert_eq(rec.timing_error_us, 25000)
	assert_eq(rec.grade, P)
	assert_eq(rec.detection_status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_true(rec.confirmed)
	assert_false(rec.provisional)
	assert_eq(rec.detection_source, MIDI)
	assert_eq(rec.velocity, 100)
	assert_eq(rec.hand_id, R, "finger from the estimate is kept when MIDI has none")
	assert_eq(rec.finger_id, F2)
	assert_eq(rec.revision, 2)
	var s2: Dictionary = engine.get_stats()
	assert_eq(s2["judged_count"], 1, "confirmation must not double score")
	assert_eq(s2["provisional_count"], 0)
	assert_eq(s2["confirmed_hit_count"], 1)
	assert_almost_eq(s2["accuracy"], 1.0, 0.0001)
	# Confirmation far outside the Good window keeps the provisional timing/grade.
	var est2: Array[JudgementRecord] = engine.process_detection(
		_det(64, 2130000, OPVRTypes.DetectionStatus.ESTIMATED, HAND, L, F3, 0.8, 7)
	)
	assert_eq(est2[0].grade, GD)
	var conf2: Array[JudgementRecord] = engine.process_detection(
		_det(
			64,
			2300000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			8,
			7,
			70
		)
	)
	assert_eq(conf2.size(), 1)
	assert_eq(conf2[0].grade, GD, "late confirmation keeps onset timing grade")
	assert_eq(conf2[0].timing_error_us, 130000)
	assert_true(conf2[0].confirmed)
	assert_eq(engine.get_stats()["judged_count"], 2)
	assert_almost_eq(engine.get_stats()["accuracy"], 0.7, 0.0001)


func test_estimated_onset_ignored_when_disabled_and_uncertain_never_scores() -> void:
	engine.accept_estimated = false
	_setup_single(60, 1000000)
	var ignored_est: Array[JudgementRecord] = engine.process_detection(
		_det(60, 1000000, OPVRTypes.DetectionStatus.ESTIMATED, HAND, R, F2, 0.8, 1)
	)
	assert_eq(ignored_est.size(), 0)
	assert_eq(engine.get_stats()["ignored_estimated_count"], 1)
	assert_eq(engine.get_pending_note_ids(), [1])
	# A confirmed onset afterwards is judged normally.
	var conf: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1020000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			2
		)
	)
	assert_eq(conf.size(), 1)
	assert_eq(conf[0].grade, P)
	assert_eq(conf[0].timing_error_us, 20000)
	# Uncertain onsets never score, even when estimates are accepted.
	engine.accept_estimated = true
	_setup_single(64, 2000000)
	var uncertain: Array[JudgementRecord] = engine.process_detection(
		_det(64, 2000000, OPVRTypes.DetectionStatus.UNCERTAIN, HAND, R, F2, 0.2, 3)
	)
	assert_eq(uncertain.size(), 0)
	assert_eq(engine.get_stats()["ignored_uncertain_count"], 1)
	assert_eq(engine.get_pending_note_ids(), [1])
	# Invalid detections are rejected outright.
	var invalid := _det(64, 2000000, OPVRTypes.DetectionStatus.INVALID, HAND, R, F2, 0.2, 4)
	assert_eq(engine.process_detection(invalid).size(), 0)


func test_finger_assigned_for_midi_confirmed_note() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000, 200000, R, F2)]),
		OPVRTypes.FingeringMode.GUIDANCE
	)
	var on: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1000000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			11,
			0,
			90
		)
	)
	assert_eq(on.size(), 1)
	assert_eq(on[0].finger_match, OPVRTypes.FingerMatch.UNKNOWN)
	assert_almost_eq(on[0].weight, 1.0, 0.0001)
	assert_eq(engine.get_stats()["combo"], 1)
	# Wrong finger attached.
	var wrong: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1020000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			HAND,
			R,
			F1,
			0.8,
			12,
			11,
			0,
			OPVRTypes.NoteEventType.FINGER_ASSIGNED
		)
	)
	assert_eq(wrong.size(), 1)
	assert_eq(wrong[0].finger_match, OPVRTypes.FingerMatch.WRONG)
	assert_almost_eq(wrong[0].weight, 0.5, 0.0001)
	assert_almost_eq(engine.get_stats()["accuracy"], 0.5, 0.0001)
	assert_eq(engine.get_stats()["combo"], 0)
	# Correct finger attached later revises the same record.
	var right: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1040000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			HAND,
			R,
			F2,
			0.9,
			13,
			11,
			0,
			OPVRTypes.NoteEventType.FINGER_ASSIGNED
		)
	)
	assert_eq(right.size(), 1)
	assert_eq(right[0].finger_match, OPVRTypes.FingerMatch.CORRECT)
	assert_almost_eq(right[0].weight, 1.0, 0.0001)
	assert_eq(right[0].revision, 3)
	assert_almost_eq(engine.get_stats()["accuracy"], 1.0, 0.0001)
	assert_eq(engine.get_stats()["combo"], 1)
	# Unknown correlation id is ignored.
	assert_eq(
		(
			engine
			. process_detection(
				_det(
					60,
					1050000,
					OPVRTypes.DetectionStatus.CONFIRMED,
					HAND,
					L,
					F1,
					0.9,
					14,
					999,
					0,
					OPVRTypes.NoteEventType.FINGER_ASSIGNED
				)
			)
			. size()
		),
		0
	)


func test_combo_follows_judgement_order() -> void:
	engine.setup(
		MusicalTimeline.from_note_list(
			[_entry(60, 1000000), _entry(64, 1040000), _entry(67, 1080000), _entry(72, 1120000)]
		),
		OPVRTypes.FingeringMode.FREE
	)
	var h1: Array[JudgementRecord] = engine.process_detection(_det(67, 1080000))  # on time: PERFECT
	var h2: Array[JudgementRecord] = engine.process_detection(_det(60, 1090000))  # +90 ms: GREAT
	var h3: Array[JudgementRecord] = engine.process_detection(_det(64, 1100000))  # +60 ms: GREAT
	assert_eq(h1[0].grade, P)
	assert_eq(h2[0].grade, G)
	assert_eq(h3[0].grade, G)
	var miss: Array[JudgementRecord] = engine.advance_to(1300000)
	assert_eq(miss.size(), 1)
	assert_eq(miss[0].midi_note, 72)
	var stats: Dictionary = engine.get_stats()
	assert_eq(stats["judged_count"], 4)
	assert_eq(stats["combo"], 0, "last judgement is a miss")
	assert_eq(stats["max_combo"], 3)
	assert_almost_eq(stats["accuracy"], (1.0 + 0.7 + 0.7 + 0.0) / 4.0, 0.0001)
	assert_eq(stats["total_score"], 240)


func test_a_miss_cannot_be_revived_by_late_events() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000)]), OPVRTypes.FingeringMode.FREE
	)
	var missed: Array[JudgementRecord] = engine.advance_to(1140001)
	assert_eq(missed.size(), 1)
	assert_eq(missed[0].grade, MS)
	# Late confirmed note is an extra note, the miss stays.
	var late: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			2000000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			3
		)
	)
	assert_eq(late.size(), 0)
	assert_eq(engine.get_stats()["extra_note_count"], 1)
	assert_eq(engine.get_record(1).grade, MS)


func test_finger_assigned_cannot_add_finger_to_miss() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000, 200000, R, F2)]),
		OPVRTypes.FingeringMode.GUIDANCE
	)
	var miss: Array[JudgementRecord] = engine.advance_to(1200000)
	assert_eq(miss.size(), 1)
	var out: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1250000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			HAND,
			R,
			F2,
			0.9,
			21,
			0,
			0,
			OPVRTypes.NoteEventType.FINGER_ASSIGNED
		)
	)
	assert_eq(out.size(), 0)
	assert_eq(engine.get_record(1).finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)


func test_switch_fingering_mode_recomputes_existing_records() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(60, 1000000, 200000, R, F2)]),
		OPVRTypes.FingeringMode.FREE
	)
	var out: Array[JudgementRecord] = engine.process_detection(
		_det(60, 1000000, OPVRTypes.DetectionStatus.CONFIRMED, HAND, R, F1, 0.9, 1)
	)
	assert_eq(out[0].finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)
	assert_almost_eq(engine.get_stats()["accuracy"], 1.0, 0.0001)
	assert_eq(engine.get_stats()["combo"], 1)
	# Switching to guidance with the same engine instance (new detection) re-evaluates.
	engine.fingering_mode = OPVRTypes.FingeringMode.GUIDANCE
	# Public API recomputes on next processed detection or advance; force via a missed future check:
	# no pending notes, so emulate the UI change path by calling reset-free setup via process of extra note.
	engine.process_detection(_det(70, 1500000))
	assert_eq(engine.get_record(1).finger_match, OPVRTypes.FingerMatch.WRONG)
	assert_almost_eq(engine.get_stats()["accuracy"], 0.5, 0.0001)
	assert_eq(engine.get_stats()["combo"], 0)
	engine.fingering_mode = OPVRTypes.FingeringMode.FREE
	engine.process_detection(_det(71, 1600000))
	assert_eq(engine.get_record(1).finger_match, OPVRTypes.FingerMatch.NOT_REQUIRED)
	assert_almost_eq(engine.get_stats()["accuracy"], 1.0, 0.0001)


func test_timing_window_configuration_clamps_order() -> void:
	engine.set_timing_windows(30000, 20000, 10000)
	assert_eq(engine.perfect_window_us, 30000)
	assert_eq(engine.great_window_us, 30000)
	assert_eq(engine.good_window_us, 30000)
	engine.set_timing_windows(50000, 100000, 160000)
	assert_eq(engine.good_window_us, 160000)
	engine.setup(
		MusicalTimeline.from_note_list(
			[_entry(60, 1000000), _entry(64, 2000000), _entry(67, 3000000)]
		),
		OPVRTypes.FingeringMode.FREE
	)
	var great: Array[JudgementRecord] = engine.process_detection(_det(60, 1080000))  # +80 ms -> GREAT (<=100 ms)
	assert_eq(great[0].grade, G)
	var good: Array[JudgementRecord] = engine.process_detection(_det(64, 2120000))  # +120 ms -> GOOD (<=160 ms)
	assert_eq(good[0].grade, GD)
	var extra: Array[JudgementRecord] = engine.process_detection(_det(67, 3160001))  # outside 160 ms
	assert_eq(extra.size(), 0)
	assert_eq(engine.get_stats()["extra_note_count"], 1)


func test_reset_and_setup_semantics() -> void:
	engine.setup(
		MusicalTimeline.from_note_list([_entry(74, 500000), _entry(60, 1000000)], "unordered"),
		OPVRTypes.FingeringMode.FREE
	)
	var timeline: MusicalTimeline = engine.get_timeline()
	assert_eq(timeline.notes[0].midi_note, 74, "timeline is sorted by start time (note at 0.5 s)")
	assert_eq(timeline.notes[1].midi_note, 60, "note at 1.0 s comes second")
	var before: Array[JudgementRecord] = engine.process_detection(
		_det(
			60,
			1000000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			1
		)
	)
	assert_eq(before.size(), 1)
	var judged_events: Array[JudgementRecord] = []
	engine.judgement_made.connect(
		func(record: JudgementRecord) -> void: judged_events.append(record)
	)
	engine.reset()
	var stats: Dictionary = engine.get_stats()
	assert_eq(stats["judged_count"], 0)
	assert_eq(stats["pending_count"], 2)
	assert_eq(stats["accuracy"], 0.0)
	assert_eq(stats["combo"], 0)
	assert_eq(engine.get_pending_note_ids(), [1, 2])
	assert_true(engine.get_records_in_order().is_empty())
	# After reset both notes can be judged again.
	var again: Array[JudgementRecord] = engine.process_detection(
		_det(
			74,
			500000,
			OPVRTypes.DetectionStatus.CONFIRMED,
			MIDI,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			2
		)
	)
	assert_eq(again.size(), 1)
	assert_eq(judged_events.size(), 1)
	assert_eq(engine.get_stats()["pending_count"], 1)
	assert_true(engine.is_note_judged(1))
	assert_false(engine.is_note_judged(2))
	# Null / out-of-range safety.
	assert_eq(engine.process_detection(null).size(), 0)
	var bad := _det(200, 0)
	assert_eq(engine.process_detection(bad).size(), 0)
	# Notes with no timeline loaded produce nothing.
	var empty_engine := GameplayEngine.new()
	assert_eq(empty_engine.process_detection(_det(60, 0)).size(), 0)
	assert_eq(empty_engine.advance_to(999999999).size(), 0)
