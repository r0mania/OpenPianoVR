extends TestCase
## Tests for PianoContactRecognitionEngine (Source A - hand-contact estimation).
## All hand coordinates are synthesised directly in piano-local space.

const LOW_MIDI := 48  # C3
const HIGH_MIDI := 72  # C6

var profile: PianoProfile
var layout: Array[KeyGeometry]
var engine: PianoContactRecognitionEngine


func before_each() -> void:
	profile = PianoProfile.for_range("contact-test-25", LOW_MIDI, HIGH_MIDI)
	layout = PianoCalibrationEngine.build_layout(profile)
	engine = PianoContactRecognitionEngine.new()
	engine.configure(profile, layout)


func _key(midi_note: int) -> KeyGeometry:
	return PianoCalibrationEngine.find_key_by_midi(layout, midi_note)


## White-key front play point (z = -0.04, safely in front of black keys).
func _white_point(midi_note: int, y: float) -> Vector3:
	var key: KeyGeometry = _key(midi_note)
	return Vector3(key.center_x(), y, -0.04)


## Black-key play point (middle of the black key footprint).
func _black_point(midi_note: int, clearance: float) -> Vector3:
	var key: KeyGeometry = _key(midi_note)
	return Vector3(key.center_x(), key.top_y + clearance, key.center_z())


func _make_hand(
	hand_id: int, tips: Dictionary, ts: int, confidence: float = -1.0, tracked: bool = true
) -> NormalizedHand:
	var hand := NormalizedHand.new(hand_id, ts)
	hand.tracked = tracked
	if confidence >= 0.0:
		hand.confidence_available = true
		hand.confidence = confidence
	for finger_id in tips.keys():
		hand.set_fingertip(int(finger_id), tips[finger_id])
	return hand


func _step(hands: Array, ts: int) -> Array[NoteDetection]:
	var frame := HandFrame.new()
	frame.timestamp_us = ts
	for hand in hands:
		frame.set_hand(hand)
	return engine.evaluate(frame, ts)


func _empty_step(ts: int) -> Array[NoteDetection]:
	var frame := HandFrame.new()
	frame.timestamp_us = ts
	return engine.evaluate(frame, ts)


func _press_right_index_c4(start_us: int) -> Array[NoteDetection]:
	# far -> mid -> contact (fast downward motion)
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.08)}, start_us)], start_us)
	)
	events.append_array(
		_step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.02)}, start_us + 10000)],
			start_us + 10000
		)
	)
	events.append_array(
		_step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.006)}, start_us + 20000)],
			start_us + 20000
		)
	)
	return events


func test_hover_and_proximity_never_trigger() -> void:
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.20)}, 0)], 0)
	)
	assert_eq(events.size(), 0)
	assert_eq(
		int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2).get("state", -1)),
		PianoContactRecognitionEngine.ContactState.IDLE
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.030)}, 10000)], 10000)
	)
	assert_eq(events.size(), 0)
	assert_eq(
		int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["state"]),
		PianoContactRecognitionEngine.ContactState.APPROACHING
	)
	# Hovering 12 mm above the key for 200 ms stays outside the 10 mm contact zone.
	for i in range(1, 21):
		var ts: int = 10000 + i * 10000
		events.append_array(
			_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.012)}, ts)], ts)
		)
	assert_eq(events.size(), 0, "proximity alone must not produce a note")
	assert_eq(engine.get_active_press_count(), 0)
	# Just outside the contact zone (10.5 mm) also never triggers.
	for i in range(1, 15):
		var ts: int = 220000 + i * 10000
		events.append_array(
			_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.0105)}, ts)], ts)
		)
	assert_eq(events.size(), 0)
	assert_eq(engine.get_active_press_count(), 0)


func test_press_hold_and_release() -> void:
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.08)}, 0)], 0)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.02)}, 10000)], 10000)
	)
	assert_eq(events.size(), 0, "approach phase produces no note")
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.006)}, 20000)], 20000)
	)
	assert_eq(events.size(), 1)
	var on: NoteDetection = events[0]
	assert_eq(on.event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(on.midi_note, 60)
	assert_eq(on.source, OPVRTypes.DetectionSource.HAND_CONTACT)
	assert_eq(
		on.status, OPVRTypes.DetectionStatus.ESTIMATED, "hand contact alone must never be CONFIRMED"
	)
	assert_eq(on.hand_id, OPVRTypes.HandId.RIGHT)
	assert_eq(on.finger_id, OPVRTypes.FingerId.INDEX)
	assert_eq(on.key_index, PianoCalibrationEngine.key_index_by_midi(layout, 60))
	assert_eq(on.timestamp_us, 20000)
	assert_gte(on.confidence, 0.05)
	assert_lte(on.confidence, engine.max_confidence)
	assert_almost_eq(on.finger_confidence, on.confidence, 0.0001)
	assert_eq(engine.get_active_press_count(), 1)
	# Holding deeper or staying inside the hysteresis band emits nothing new.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.002)}, 30000)], 30000)
	assert_eq(events.size(), 0)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.008)}, 40000)], 40000)
	assert_eq(events.size(), 0)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.021)}, 45000)], 45000)
	assert_eq(events.size(), 0, "inside release hysteresis")
	# Lift above exit threshold.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.025)}, 50000)], 50000)
	assert_eq(events.size(), 1)
	var off: NoteDetection = events[0]
	assert_eq(off.event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(off.midi_note, 60)
	assert_eq(off.hand_id, OPVRTypes.HandId.RIGHT)
	assert_eq(off.finger_id, OPVRTypes.FingerId.INDEX)
	assert_eq(off.status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_eq(off.reason, "lifted")
	assert_eq(off.timestamp_us, 50000)
	assert_eq(engine.get_active_press_count(), 0)
	# Subsequent lifted frames are silent.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.05)}, 60000)], 60000)
	assert_eq(events.size(), 0)


func test_slow_deliberate_press_registers_via_dwell() -> void:
	# Descend 0.2 mm per 10 ms (0.02 m/s, below the 0.04 m/s fast-press threshold).
	var y_values: Array[float] = [0.0105, 0.0102, 0.0099, 0.0097, 0.0095, 0.0093]
	var events_total: Array[NoteDetection] = []
	for i in range(y_values.size()):
		var ts: int = i * 10000
		var events: Array[NoteDetection] = _step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, y_values[i])}, ts)], ts
		)
		if i < 5:
			assert_eq(events.size(), 0, "no press before 25 ms dwell (frame %d)" % i)
		else:
			assert_eq(events.size(), 1, "press must register once dwell reaches 25 ms")
			assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
			assert_eq(events[0].midi_note, 60)
			assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
		events_total.append_array(events)
	assert_eq(events_total.size(), 1)


func test_black_key_and_white_front_zone_selection() -> void:
	# C#4 is a black key with top at +12 mm.
	var cs4: KeyGeometry = _key(61)
	assert_almost_eq(cs4.top_y, 0.012, 0.000001)
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_point(61, 0.05)}, 0)], 0)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_point(61, 0.02)}, 10000)], 10000)
	)
	assert_eq(events.size(), 0)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_point(61, 0.003)}, 20000)], 20000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].midi_note, 61)
	assert_eq(events[0].key_index, PianoCalibrationEngine.key_index_by_midi(layout, 61))
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	events = _step(
		[
			_make_hand(
				OPVRTypes.HandId.RIGHT,
				{2: Vector3(cs4.center_x(), 0.012 + 0.03, cs4.center_z())},
				30000
			)
		],
		30000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].midi_note, 61)
	# Same X in the exposed front zone plays the white key below (C4).
	engine.reset()
	var x: float = cs4.center_x()
	events = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: Vector3(x, 0.06, -0.04)}, 40000)], 40000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: Vector3(x, 0.02, -0.04)}, 50000)], 50000)
	)
	assert_eq(events.size(), 0)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: Vector3(x, 0.003, -0.04)}, 60000)], 60000
	)
	assert_eq(events.size(), 1)
	assert_eq(
		events[0].midi_note, 60, "C# offset places the front zone under this X on white key C4"
	)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)


func test_chords_multiple_fingers_and_both_hands() -> void:
	# Right hand: thumb on C4 (60), index on E4 (64).
	var ts0: int = 0
	var ts1: int = 10000
	var ts2: int = 20000
	var events: Array[NoteDetection] = []
	events.append_array(
		_step(
			[
				_make_hand(
					OPVRTypes.HandId.RIGHT,
					{1: _white_point(60, 0.07), 2: _white_point(64, 0.07)},
					ts0
				)
			],
			ts0
		)
	)
	events.append_array(
		_step(
			[
				_make_hand(
					OPVRTypes.HandId.RIGHT,
					{1: _white_point(60, 0.025), 2: _white_point(64, 0.025)},
					ts1
				)
			],
			ts1
		)
	)
	assert_eq(events.size(), 0)
	events = _step(
		[
			_make_hand(
				OPVRTypes.HandId.RIGHT,
				{1: _white_point(60, 0.005), 2: _white_point(64, 0.005)},
				ts2
			)
		],
		ts2
	)
	assert_eq(events.size(), 2, "simultaneous chord must emit both notes in one frame")
	assert_eq(events[0].midi_note, 60)
	assert_eq(events[0].finger_id, OPVRTypes.FingerId.THUMB)
	assert_eq(events[1].midi_note, 64)
	assert_eq(events[1].finger_id, OPVRTypes.FingerId.INDEX)
	assert_eq(events[0].hand_id, OPVRTypes.HandId.RIGHT)
	assert_eq(events[1].hand_id, OPVRTypes.HandId.RIGHT)
	assert_eq(engine.get_active_press_count(), 2)
	# Release both.
	events = _step(
		[
			_make_hand(
				OPVRTypes.HandId.RIGHT,
				{1: _white_point(60, 0.06), 2: _white_point(64, 0.06)},
				30000
			)
		],
		30000
	)
	assert_eq(events.size(), 2)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[1].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(engine.get_active_press_count(), 0)
	# Left hand and right hand simultaneously.
	engine.reset()
	var left_hand: NormalizedHand = _make_hand(
		OPVRTypes.HandId.LEFT, {3: _white_point(48, 0.07)}, 100000
	)
	var right_hand: NormalizedHand = _make_hand(
		OPVRTypes.HandId.RIGHT, {3: _white_point(60, 0.07)}, 100000
	)
	events = _step([left_hand, right_hand], 100000)
	assert_eq(events.size(), 0)
	left_hand = _make_hand(OPVRTypes.HandId.LEFT, {3: _white_point(48, 0.004)}, 120000)
	right_hand = _make_hand(OPVRTypes.HandId.RIGHT, {3: _white_point(60, 0.004)}, 120000)
	events = _step([left_hand, right_hand], 120000)
	assert_eq(events.size(), 2)
	assert_eq(events[0].midi_note, 48)
	assert_eq(events[0].hand_id, OPVRTypes.HandId.LEFT)
	assert_eq(events[1].midi_note, 60)
	assert_eq(events[1].hand_id, OPVRTypes.HandId.RIGHT)


func test_occlusion_holds_press_then_resumes_or_releases() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	# Hand disappears at 30 ms: press is held, not released.
	events = _empty_step(30000)
	assert_eq(events.size(), 0)
	assert_eq(
		int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["state"]),
		PianoContactRecognitionEngine.ContactState.OCCLUDED
	)
	assert_eq(
		engine.get_active_press_count(), 1, "press stays active during occlusion grace window"
	)
	events = _empty_step(60000)
	assert_eq(events.size(), 0)
	# Hand reappears still pressing the same key at 80 ms: resumes silently.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.006)}, 80000)], 80000)
	assert_eq(events.size(), 0, "recovery on the same key must not retrigger")
	assert_eq(
		int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["state"]),
		PianoContactRecognitionEngine.ContactState.PRESSED
	)
	# Then lifts normally.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.03)}, 90000)], 90000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_eq(events[0].reason, "lifted")
	assert_eq(engine.get_active_press_count(), 0)


func test_occlusion_beyond_grace_releases_as_uncertain() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1, "press at 20 ms")
	# Re-press after the previous state was released above is not needed: press again.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.03)}, 30000)], 30000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	# Push again.
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.06)}, 40000)], 40000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.02)}, 50000)], 50000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.005)}, 60000)], 60000)
	)
	assert_eq(events.size(), 2)
	assert_eq(events[1].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(engine.get_active_press_count(), 1)
	# Hand becomes untracked at 70 ms.
	var lost_hand: NormalizedHand = _make_hand(OPVRTypes.HandId.RIGHT, {}, 70000, -1.0, false)
	events = _step([lost_hand], 70000)
	assert_eq(events.size(), 0)
	assert_eq(engine.get_active_press_count(), 1)
	# 79 ms after occlusion start: still held.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {}, 149000, -1.0, false)], 149000)
	assert_eq(events.size(), 0)
	# 80 ms after occlusion start (grace = 80 ms): uncertain release.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {}, 150000, -1.0, false)], 150000)
	assert_eq(events.size(), 1)
	var off: NoteDetection = events[0]
	assert_eq(off.event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(off.midi_note, 60)
	assert_eq(
		off.status,
		OPVRTypes.DetectionStatus.UNCERTAIN,
		"tracking-loss release must be explicit uncertainty"
	)
	assert_eq(off.reason, "tracking_lost")
	assert_almost_eq(off.confidence, 0.15, 0.0001)
	assert_eq(off.hand_id, OPVRTypes.HandId.RIGHT)
	assert_eq(off.finger_id, OPVRTypes.FingerId.INDEX)
	assert_eq(engine.get_active_press_count(), 0)
	# Reappearing far away must not fabricate a new press.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.06)}, 160000)], 160000
	)
	assert_eq(events.size(), 0)


func test_hand_returns_away_during_occlusion_releases_as_estimated() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	events = _empty_step(30000)
	assert_eq(events.size(), 0)
	# Finger reappears far above the keyboard at 50 ms (within grace).
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.12)}, 50000)], 50000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].reason, "released_after_occlusion")
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_eq(engine.get_active_press_count(), 0)


func test_long_tracking_gap_is_treated_as_occlusion() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	# Next observation arrives 480 ms later, far above the keys.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.05)}, 500000)], 500000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.UNCERTAIN)
	assert_eq(events[0].reason, "tracking_lost")
	assert_eq(events[0].timestamp_us, 500000)
	assert_eq(engine.get_active_press_count(), 0)


func test_low_confidence_tracking_is_not_trusted() -> void:
	# Very low reported confidence: no press may be emitted even at deep contact.
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.06)}, 0, 0.10)], 0)
	)
	events.append_array(
		_step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.002)}, 10000, 0.10)], 10000
		)
	)
	events.append_array(
		_step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.001)}, 20000, 0.10)], 20000
		)
	)
	assert_eq(events.size(), 0)
	assert_eq(engine.get_active_press_count(), 0)
	# Reliable confidence: press succeeds and confidence reflects tracking quality.
	engine.reset()
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.06)}, 30000, 0.9)], 30000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.02)}, 40000, 0.9)], 40000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.004)}, 50000, 0.9)], 50000)
	)
	assert_eq(events.size(), 1)
	var high_conf_press: float = events[0].confidence
	assert_gt(high_conf_press, 0.70)
	# Confidence collapses while pressed -> occlusion handling, not instant release.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.004)}, 60000, 0.05)], 60000
	)
	assert_eq(events.size(), 0)
	assert_eq(
		int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["state"]),
		PianoContactRecognitionEngine.ContactState.OCCLUDED
	)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.004)}, 140000, 0.05)], 140000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.UNCERTAIN)
	assert_eq(events[0].reason, "tracking_lost")


func test_slide_to_adjacent_key_requires_fresh_press() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	# Slide laterally to E4 (64) at the same height (6 mm clearance) at 30 ms.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(64, 0.006)}, 30000)], 30000)
	assert_eq(events.size(), 1, "old key releases, new key requires fresh criterion")
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].midi_note, 60)
	assert_eq(events[0].reason, "slid_to_other_key")
	assert_eq(engine.get_active_press_count(), 0)
	# 10 ms later: dwell 10 ms, no press.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(64, 0.006)}, 40000)], 40000)
	assert_eq(events.size(), 0)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(64, 0.006)}, 50000)], 50000)
	assert_eq(events.size(), 0)
	# 30 ms after arriving: dwell threshold reached.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(64, 0.006)}, 60000)], 60000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 64)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)


func test_hysteresis_prevents_chatter_within_band() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	# Oscillate inside the press-exit band (<= 22 mm): no release, no retrigger.
	var heights: Array[float] = [0.004, 0.018, 0.006, 0.020, 0.005, 0.019]
	for i in range(heights.size()):
		var ts: int = 30000 + i * 10000
		events = _step(
			[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, heights[i])}, ts)], ts
		)
		assert_eq(events.size(), 0, "no chatter at frame %d" % i)
		assert_eq(engine.get_active_press_count(), 1)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.030)}, 100000)], 100000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(engine.get_active_press_count(), 0)


func test_unconfigured_untracked_and_outside_inputs() -> void:
	var fresh := PianoContactRecognitionEngine.new()
	var frame := HandFrame.new()
	assert_eq(fresh.evaluate(frame, 0).size(), 0, "unconfigured engine emits nothing")
	# Untracked hand with a deep tip must never trigger.
	var untracked: NormalizedHand = _make_hand(
		OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.0)}, 0, -1.0, false
	)
	assert_eq(_step([untracked], 0).size(), 0)
	# Tracked hand without valid fingertips.
	var no_tips: NormalizedHand = _make_hand(OPVRTypes.HandId.RIGHT, {}, 10000)
	assert_eq(_step([no_tips], 10000).size(), 0)
	# Unknown hand id ignored.
	var unknown_hand: NormalizedHand = _make_hand(
		OPVRTypes.HandId.UNKNOWN, {2: _white_point(60, 0.001)}, 20000
	)
	assert_eq(_step([unknown_hand], 20000).size(), 0)
	# Tip far to the right of the keyboard (beyond C6) never triggers.
	var outside: NormalizedHand = _make_hand(
		OPVRTypes.HandId.RIGHT, {2: Vector3(5.0, 0.001, -0.04)}, 30000
	)
	assert_eq(_step([outside], 30000).size(), 0)
	# Reset clears active presses.
	var events: Array[NoteDetection] = _press_right_index_c4(40000)
	assert_eq(events.size(), 1)
	assert_eq(engine.get_active_press_count(), 1)
	engine.reset()
	assert_eq(engine.get_active_press_count(), 0)
	assert_eq(engine.get_all_states().size(), 0)


func test_tracking_lost_does_not_re_press_until_finger_lifts() -> void:
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1, "press at 20 ms")
	# Hand disappears at 30 ms; grace expires at 110 ms -> UNCERTAIN tracking_lost.
	assert_eq(_empty_step(30000).size(), 0)
	assert_eq(_empty_step(109000).size(), 0)
	events = _empty_step(110000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.UNCERTAIN)
	assert_eq(events[0].reason, "tracking_lost")
	assert_eq(engine.get_active_press_count(), 0)
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["suppress_midi"]), 60)
	# Finger reappears still deep on the same key: must NOT retrigger while it stays
	# in contact with that key (depth alone, dwell or downward velocity are ignored).
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.002)}, 120000)], 120000
	)
	assert_eq(events.size(), 0, "no fresh onset while resting on the lost key")
	for ts in [130000, 140000, 150000, 160000]:
		events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.003)}, ts)], ts)
		assert_eq(events.size(), 0, "guard must hold across dwell frames")
		assert_eq(engine.get_active_press_count(), 0)
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["suppress_midi"]), 60)
	# Lifting above the exit threshold re-arms the finger without emitting anything.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.030)}, 170000)], 170000
	)
	assert_eq(events.size(), 0)
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["suppress_midi"]), -1)
	# A genuine new press after the lift is detected normally.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.005)}, 180000)], 180000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 60)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)


func test_tracking_lost_guard_rearms_on_other_key_or_keyboard_exit() -> void:
	# Reappearing directly on a different key during the guard applies normal press rules.
	var events: Array[NoteDetection] = _press_right_index_c4(0)
	assert_eq(events.size(), 1)
	assert_eq(_empty_step(30000).size(), 0)
	events = _empty_step(110000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].reason, "tracking_lost")
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(64, 0.003)}, 120000)], 120000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 64, "different key is not blocked by the old key's guard")
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["suppress_midi"]), -1)
	# Guard also clears when valid tracking is seen outside the keyboard, and when the
	# finger reappears on the same key already lifted; the next press then works.
	engine.reset()
	events = _press_right_index_c4(200000)
	assert_eq(events.size(), 1)
	events = _empty_step(230000)
	assert_eq(events.size(), 0)
	events = _empty_step(310000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].reason, "tracking_lost")
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: Vector3(5.0, 0.02, -0.04)}, 320000)], 320000
	)
	assert_eq(events.size(), 0)
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["suppress_midi"]), -1)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.070)}, 330000)], 330000
	)
	assert_eq(events.size(), 0)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _white_point(60, 0.004)}, 340000)], 340000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 60)
	assert_eq(events[0].status, OPVRTypes.DetectionStatus.ESTIMATED)


func _black_tip(midi_note: int, clearance: float, x_offset: float = 0.0) -> Vector3:
	var point: Vector3 = _black_point(midi_note, clearance)
	point.x += x_offset
	return point


func test_sticky_key_lock_prevents_jitter_slide_across_black_key_edge() -> void:
	# F#4 (MIDI 66) is a 13.7 mm wide black key; its footprint edge is 6.85 mm from centre.
	var events: Array[NoteDetection] = []
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.050)}, 0)], 0)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.020)}, 10000)], 10000)
	)
	assert_eq(events.size(), 0)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.003)}, 20000)], 20000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 66)
	assert_eq(engine.get_active_press_count(), 1)
	# 9 mm left of centre is ~2.15 mm outside the black-key footprint (over the white F4
	# column). Within the 4 mm key-lock tolerance the press must stay locked to F#4.
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.003, -0.009)}, 30000)], 30000
	)
	assert_eq(events.size(), 0, "lateral jitter just outside the edge must not release/slide")
	assert_eq(engine.get_active_press_count(), 1)
	assert_eq(int(engine.get_finger_state(OPVRTypes.HandId.RIGHT, 2)["key_midi"]), 66)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.004, -0.009)}, 40000)], 40000
	)
	assert_eq(events.size(), 0)
	# 12 mm left of centre is ~5.15 mm outside the footprint (> 4 mm): a real slide. The
	# old key releases and the white key below is not pressed (clearance 16 mm > 10 mm).
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.004, -0.012)}, 50000)], 50000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].midi_note, 66)
	assert_eq(events[0].reason, "slid_to_other_key")
	assert_eq(engine.get_active_press_count(), 0)
	# Returning onto the black key triggers a fresh deep press on F#4.
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.003)}, 60000)], 60000)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(events[0].midi_note, 66)
	# Tolerance is a tunable: setting it to 0 restores immediate slide on edge crossing.
	engine.reset()
	engine.key_lock_tolerance_m = 0.0
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.050)}, 100000)], 100000)
	)
	events.append_array(
		_step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.020)}, 110000)], 110000)
	)
	events = _step([_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.003)}, 120000)], 120000)
	assert_eq(events.size(), 1)
	events = _step(
		[_make_hand(OPVRTypes.HandId.RIGHT, {2: _black_tip(66, 0.003, -0.009)}, 130000)], 130000
	)
	assert_eq(events.size(), 1)
	assert_eq(events[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(events[0].midi_note, 66)
	assert_eq(events[0].reason, "slid_to_other_key")
