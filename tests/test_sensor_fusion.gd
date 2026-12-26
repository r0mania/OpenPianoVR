extends TestCase
## Tests for SensorFusionEngine: MIDI authority, estimate->confirm correlation,
## finger attachment, independent-source corroboration and dedupe.

const MIDI := OPVRTypes.DetectionSource.MIDI
const HAND := OPVRTypes.DetectionSource.HAND_CONTACT
const VISUAL := OPVRTypes.DetectionSource.VISUAL_KEY
const AUDIO := OPVRTypes.DetectionSource.AUDIO
const VIRTUAL := OPVRTypes.DetectionSource.VIRTUAL_KEY
const L := OPVRTypes.HandId.LEFT
const R := OPVRTypes.HandId.RIGHT
const F1 := OPVRTypes.FingerId.THUMB
const F2 := OPVRTypes.FingerId.INDEX
const F3 := OPVRTypes.FingerId.MIDDLE

var fusion: SensorFusionEngine


func before_each() -> void:
	fusion = SensorFusionEngine.new()


func _on(
	note: int,
	ts: int,
	source: int,
	status: int = OPVRTypes.DetectionStatus.ESTIMATED,
	confidence: float = 0.8,
	hand: int = OPVRTypes.HandId.UNKNOWN,
	finger: int = OPVRTypes.FingerId.UNKNOWN,
	finger_conf: float = 0.0,
	velocity: int = 0
) -> NoteDetection:
	var det := NoteDetection.new()
	det.event_type = OPVRTypes.NoteEventType.NOTE_ON
	det.timestamp_us = ts
	det.midi_note = note
	det.velocity = velocity
	det.source = source
	det.status = status
	det.confidence = confidence
	det.hand_id = hand
	det.finger_id = finger
	det.finger_confidence = finger_conf
	return det


func _off(
	note: int,
	ts: int,
	source: int,
	status: int = OPVRTypes.DetectionStatus.ESTIMATED,
	confidence: float = 0.7,
	hand: int = OPVRTypes.HandId.UNKNOWN,
	finger: int = OPVRTypes.FingerId.UNKNOWN
) -> NoteDetection:
	var det := _on(note, ts, source, status, confidence, hand, finger, 0.0)
	det.event_type = OPVRTypes.NoteEventType.NOTE_OFF
	return det


func _midi_on(note: int, ts: int, velocity: int = 90) -> NoteDetection:
	return _on(
		note,
		ts,
		MIDI,
		OPVRTypes.DetectionStatus.CONFIRMED,
		1.0,
		OPVRTypes.HandId.UNKNOWN,
		OPVRTypes.FingerId.UNKNOWN,
		0.0,
		velocity
	)


func _midi_off(note: int, ts: int) -> NoteDetection:
	return _off(note, ts, MIDI, OPVRTypes.DetectionStatus.CONFIRMED, 1.0)


func _hand_on(
	note: int, ts: int, hand: int = R, finger: int = F2, conf: float = 0.8
) -> NoteDetection:
	return _on(note, ts, HAND, OPVRTypes.DetectionStatus.ESTIMATED, conf, hand, finger, conf)


func _hand_off(
	note: int, ts: int, hand: int = R, finger: int = F2, conf: float = 0.7
) -> NoteDetection:
	return _off(note, ts, HAND, OPVRTypes.DetectionStatus.ESTIMATED, conf, hand, finger)


func test_midi_only_is_confirmed_and_authoritative() -> void:
	var out: Array[NoteDetection] = fusion.ingest(_midi_on(60, 1000, 90))
	assert_eq(out.size(), 1)
	var on: NoteDetection = out[0]
	assert_eq(on.event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(on.source, MIDI)
	assert_eq(on.status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_almost_eq(on.confidence, 1.0, 0.0001)
	assert_eq(on.midi_note, 60)
	assert_eq(on.velocity, 90)
	assert_eq(on.correlates_with_id, 0)
	assert_eq(on.corroborating_sources, [MIDI])
	assert_gt(float(on.event_id), 0.0)
	assert_true(fusion.is_midi_voice_active(60))
	var release: Array[NoteDetection] = fusion.ingest(_midi_off(60, 1200))
	assert_eq(release.size(), 1)
	assert_eq(release[0].event_type, OPVRTypes.NoteEventType.NOTE_OFF)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(release[0].correlates_with_id, on.event_id)
	assert_eq(release[0].midi_note, 60)
	assert_false(fusion.is_midi_voice_active(60))
	assert_gt(float(release[0].event_id), float(on.event_id))
	# Stray MIDI release without an active voice is dropped.
	assert_eq(fusion.ingest(_midi_off(60, 1300)).size(), 0)
	# MIDI stays authoritative even if a provider mislabels its status.
	var odd: Array[NoteDetection] = fusion.ingest(
		_on(
			62,
			2000,
			MIDI,
			OPVRTypes.DetectionStatus.ESTIMATED,
			0.2,
			OPVRTypes.HandId.UNKNOWN,
			OPVRTypes.FingerId.UNKNOWN,
			0.0,
			70
		)
	)
	assert_eq(odd.size(), 1)
	assert_eq(odd[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_almost_eq(odd[0].confidence, 1.0, 0.0001)


func test_hand_only_is_estimated_never_confirmed() -> void:
	var out: Array[NoteDetection] = fusion.ingest(_hand_on(60, 1000, R, F2, 0.8))
	assert_eq(out.size(), 1)
	assert_eq(out[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_eq(out[0].source, HAND)
	assert_eq(out[0].hand_id, R)
	assert_eq(out[0].finger_id, F2)
	assert_eq(out[0].corroborating_sources, [HAND])
	assert_true(fusion.is_provisional_active(60))
	# Duplicate onset from the same source is not emitted twice.
	assert_eq(fusion.ingest(_hand_on(60, 1010, R, F2, 0.8)).size(), 0)
	# Release.
	var release: Array[NoteDetection] = fusion.ingest(_hand_off(60, 1200, R, F2))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_eq(release[0].correlates_with_id, out[0].event_id)
	assert_eq(release[0].hand_id, R)
	assert_eq(release[0].finger_id, F2)
	assert_false(fusion.is_provisional_active(60))
	# Stray release dropped.
	assert_eq(fusion.ingest(_hand_off(60, 1300)).size(), 0)


func test_hand_estimate_is_superseded_by_midi_within_window() -> void:
	var prose: Array[NoteDetection] = fusion.ingest(_hand_on(60, 1000000, R, F2, 0.8))
	assert_eq(prose.size(), 1)
	assert_eq(prose[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	var confirmed: Array[NoteDetection] = fusion.ingest(_midi_on(60, 1030000, 95))
	assert_eq(confirmed.size(), 1)
	var c: NoteDetection = confirmed[0]
	assert_eq(c.status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(c.source, MIDI)
	assert_eq(c.velocity, 95)
	assert_eq(c.correlates_with_id, prose[0].event_id)
	assert_eq(c.hand_id, R)
	assert_eq(c.finger_id, F2)
	assert_almost_eq(c.finger_confidence, 0.8, 0.0001)
	assert_eq(c.corroborating_sources, [HAND, MIDI])
	assert_eq(c.reason, "midi_confirmed")
	assert_false(fusion.is_provisional_active(60))
	assert_true(fusion.is_midi_voice_active(60))
	# Hand release while MIDI holds the note is ignored.
	assert_eq(fusion.ingest(_hand_off(60, 1120000, R, F2)).size(), 0)
	# MIDI release is confirmed, carries finger, and correlates with the MIDI onset.
	var release: Array[NoteDetection] = fusion.ingest(_midi_off(60, 1200000))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(release[0].correlates_with_id, c.event_id)
	assert_eq(release[0].hand_id, R)
	assert_eq(release[0].finger_id, F2)
	assert_eq(release[0].corroborating_sources, [MIDI, HAND])
	assert_false(fusion.is_midi_voice_active(60))
	# Late stray hand release after MIDI ended is dropped.
	assert_eq(fusion.ingest(_hand_off(60, 1220000, R, F2)).size(), 0)


func test_midi_first_then_hand_attaches_finger_via_finger_assigned() -> void:
	var first: Array[NoteDetection] = fusion.ingest(_midi_on(60, 2000000, 88))
	assert_eq(first.size(), 1)
	assert_eq(first[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_false(first[0].has_finger())
	var attach: Array[NoteDetection] = fusion.ingest(_hand_on(60, 2040000, L, F1, 0.85))
	assert_eq(attach.size(), 1, "must emit FINGER_ASSIGNED instead of a duplicate note")
	var a: NoteDetection = attach[0]
	assert_eq(a.event_type, OPVRTypes.NoteEventType.FINGER_ASSIGNED)
	assert_eq(a.correlates_with_id, first[0].event_id)
	assert_eq(a.midi_note, 60)
	assert_eq(a.hand_id, L)
	assert_eq(a.finger_id, F1)
	assert_eq(a.status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(a.source, HAND)
	assert_eq(a.velocity, 88)
	assert_eq(a.reason, "finger_attached_to_midi")
	assert_eq(a.corroborating_sources, [MIDI, HAND])
	# A second finger estimate for the same held note is ignored.
	assert_eq(fusion.ingest(_hand_on(60, 2050000, R, F3, 0.9)).size(), 0)
	# Hand release ignored while MIDI voice held.
	assert_eq(fusion.ingest(_hand_off(60, 2100000, L, F1)).size(), 0)
	var release: Array[NoteDetection] = fusion.ingest(_midi_off(60, 2200000))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(release[0].hand_id, L)
	assert_eq(release[0].finger_id, F1)
	assert_eq(release[0].corroborating_sources, [MIDI, HAND])


func test_hand_after_midi_beyond_attach_window_is_ignored() -> void:
	var first: Array[NoteDetection] = fusion.ingest(_midi_on(60, 3000000))
	assert_eq(first.size(), 1)
	assert_eq(
		fusion.ingest(_hand_on(60, 3300000, R, F2, 0.8)).size(),
		0,
		"300 ms late finger data is ignored"
	)
	assert_eq(fusion.ingest(_hand_off(60, 3310000, R, F2)).size(), 0)
	var release: Array[NoteDetection] = fusion.ingest(_midi_off(60, 3400000))
	assert_eq(release.size(), 1)
	assert_false(release[0].has_finger())


func test_hand_attaches_to_finger_less_confirmed_non_midi_voice() -> void:
	# Audio + visual confirm without finger data; a later hand onset attaches the finger.
	var audio: Array[NoteDetection] = fusion.ingest(
		_on(72, 4000000, AUDIO, OPVRTypes.DetectionStatus.ESTIMATED, 0.7)
	)
	assert_eq(audio.size(), 1)
	assert_eq(audio[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	var visual: Array[NoteDetection] = fusion.ingest(
		_on(72, 4015000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.75)
	)
	assert_eq(visual.size(), 1)
	assert_eq(visual[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_false(visual[0].has_finger())
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(72, 4040000, R, F3, 0.85))
	assert_eq(hand.size(), 1)
	assert_eq(hand[0].event_type, OPVRTypes.NoteEventType.FINGER_ASSIGNED)
	assert_eq(hand[0].correlates_with_id, visual[0].event_id)
	assert_eq(hand[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(hand[0].hand_id, R)
	assert_eq(hand[0].finger_id, F3)
	# Release from any contributing source releases the confirmed voice.
	var release: Array[NoteDetection] = fusion.ingest(_hand_off(72, 4300000, R, F3))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(release[0].hand_id, R)
	assert_eq(release[0].finger_id, F3)


func test_midi_after_stale_hand_estimate_absorbs_it() -> void:
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(60, 5000000, R, F2))
	assert_eq(hand.size(), 1)
	var midi: Array[NoteDetection] = fusion.ingest(_midi_on(60, 5600000, 100))  # 600 ms later
	assert_eq(midi.size(), 1)
	assert_eq(midi[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(midi[0].correlates_with_id, 0, "stale estimate must not be correlated")
	assert_false(midi[0].has_finger())
	assert_false(fusion.is_provisional_active(60))
	assert_eq(fusion.ingest(_hand_off(60, 5700000, R, F2)).size(), 0)
	var release: Array[NoteDetection] = fusion.ingest(_midi_off(60, 5800000))
	assert_eq(release.size(), 1)
	assert_false(release[0].has_finger())


func test_two_independent_non_midi_sources_confirm() -> void:
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(64, 6000000, R, F3, 0.8))
	assert_eq(hand.size(), 1)
	var visual: Array[NoteDetection] = fusion.ingest(
		_on(64, 6030000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.85)
	)
	assert_eq(visual.size(), 1)
	var c: NoteDetection = visual[0]
	assert_eq(c.event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(c.status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(c.correlates_with_id, hand[0].event_id)
	assert_eq(c.source, VISUAL)
	assert_eq(c.hand_id, R, "finger evidence from hand source is retained")
	assert_eq(c.finger_id, F3)
	assert_eq(c.corroborating_sources, [HAND, VISUAL])
	assert_eq(c.reason, "non_midi_corroboration")
	assert_almost_eq(c.confidence, 0.90, 0.0001)
	# Same source again does not emit anything.
	assert_eq(
		fusion.ingest(_on(64, 6040000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.85)).size(), 0
	)
	# Release through a contributing source is confirmed and correlates with the upgrade.
	var release: Array[NoteDetection] = fusion.ingest(_hand_off(64, 6200000, R, F3))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(release[0].correlates_with_id, c.event_id)
	assert_eq(release[0].hand_id, R)
	assert_eq(release[0].finger_id, F3)
	assert_eq(release[0].corroborating_sources, [HAND, VISUAL])
	assert_false(fusion.is_provisional_active(64))


func test_low_confidence_and_uncertain_sources_do_not_confirm() -> void:
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(65, 7000000, R, F2, 0.8))
	assert_eq(hand.size(), 1)
	# Confidence below the 0.3 corroboration threshold: recorded but not qualifying.
	assert_eq(
		fusion.ingest(_on(65, 7010000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.2)).size(), 0
	)
	# Uncertain detection never qualifies as evidence.
	assert_eq(
		fusion.ingest(_on(65, 7020000, AUDIO, OPVRTypes.DetectionStatus.UNCERTAIN, 0.9)).size(), 0
	)
	# Still a single-source estimate.
	var release: Array[NoteDetection] = fusion.ingest(_hand_off(65, 7200000, R, F2))
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	# Release from a source that never contributed is ignored.
	fusion.ingest(_hand_on(66, 7300000, R, F2))
	assert_eq(
		fusion.ingest(_off(66, 7310000, AUDIO, OPVRTypes.DetectionStatus.ESTIMATED, 0.8)).size(), 0
	)
	assert_true(fusion.is_provisional_active(66))
	assert_eq(
		fusion.ingest(_off(66, 7320000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.8)).size(), 0
	)


func test_uncertain_onset_needs_two_qualified_sources_to_confirm() -> void:
	var uncertain: Array[NoteDetection] = fusion.ingest(
		_on(67, 8000000, HAND, OPVRTypes.DetectionStatus.UNCERTAIN, 0.25, R, F2, 0.25)
	)
	assert_eq(uncertain.size(), 1)
	assert_eq(uncertain[0].status, OPVRTypes.DetectionStatus.UNCERTAIN)
	var with_visual: Array[NoteDetection] = fusion.ingest(
		_on(67, 8020000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.8)
	)
	assert_eq(
		with_visual.size(), 0, "one qualified source is not enough when the baseline is uncertain"
	)
	var with_audio: Array[NoteDetection] = fusion.ingest(
		_on(67, 8040000, AUDIO, OPVRTypes.DetectionStatus.ESTIMATED, 0.75)
	)
	assert_eq(with_audio.size(), 1)
	assert_eq(with_audio[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(with_audio[0].correlates_with_id, uncertain[0].event_id)
	assert_eq(with_audio[0].corroborating_sources, [VISUAL, AUDIO])
	assert_eq(with_audio[0].source, AUDIO)


func test_non_midi_sources_cannot_self_confirm() -> void:
	var out: Array[NoteDetection] = fusion.ingest(
		_on(67, 8500000, VIRTUAL, OPVRTypes.DetectionStatus.CONFIRMED, 0.99, R, F2, 0.99)
	)
	assert_eq(out.size(), 1)
	assert_eq(
		out[0].status,
		OPVRTypes.DetectionStatus.ESTIMATED,
		"self-declared CONFIRMED from a non-MIDI source is capped"
	)
	assert_eq(
		fusion.ingest(_on(67, 8520000, AUDIO, OPVRTypes.DetectionStatus.ESTIMATED, 0.7)).size(), 1
	)
	assert_true(fusion.is_provisional_active(67))


func test_confirmation_can_be_disabled_by_policy() -> void:
	fusion.allow_non_midi_confirmation = false
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(68, 9000000, L, F1, 0.85))
	assert_eq(hand.size(), 1)
	assert_eq(
		fusion.ingest(_on(68, 9010000, VISUAL, OPVRTypes.DetectionStatus.ESTIMATED, 0.9)).size(), 0
	)
	var release: Array[NoteDetection] = fusion.ingest(
		_on(68, 9200000, HAND, OPVRTypes.DetectionStatus.ESTIMATED, 0.5, L, F1)
	)
	release[0].event_type = OPVRTypes.NoteEventType.NOTE_OFF
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	fusion.allow_non_midi_confirmation = true


func test_fresh_onset_after_correlation_window_replaces_provisional() -> void:
	var first: Array[NoteDetection] = fusion.ingest(_hand_on(70, 10000000, R, F2, 0.8))
	assert_eq(first.size(), 1)
	# 200 ms later (> 120 ms window): treated as a new strike, not a duplicate.
	var second: Array[NoteDetection] = fusion.ingest(_hand_on(70, 10200000, R, F2, 0.82))
	assert_eq(second.size(), 1)
	assert_eq(second[0].event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(second[0].status, OPVRTypes.DetectionStatus.ESTIMATED)
	assert_gt(float(second[0].event_id), float(first[0].event_id))
	assert_eq(fusion.ingest(_hand_off(70, 10300000, R, F2)).size(), 1)


func test_uncertain_release_is_propagated_and_event_ids_are_monotonic() -> void:
	var ids: Array[int] = []
	var hand: Array[NoteDetection] = fusion.ingest(_hand_on(71, 11000000, R, F2, 0.8))
	ids.append(hand[0].event_id)
	var late_hand: NoteDetection = _on(
		71, 11050000, HAND, OPVRTypes.DetectionStatus.ESTIMATED, 0.8, R, F2, 0.8
	)
	late_hand.event_type = OPVRTypes.NoteEventType.NOTE_OFF
	late_hand.status = OPVRTypes.DetectionStatus.UNCERTAIN
	late_hand.confidence = 0.15
	var release: Array[NoteDetection] = fusion.ingest(late_hand)
	assert_eq(release.size(), 1)
	assert_eq(release[0].status, OPVRTypes.DetectionStatus.UNCERTAIN)
	assert_eq(release[0].correlates_with_id, hand[0].event_id)
	ids.append(release[0].event_id)
	var midi_on: Array[NoteDetection] = fusion.ingest(_midi_on(71, 12000000))
	var midi_off: Array[NoteDetection] = fusion.ingest(_midi_off(71, 12100000))
	ids.append(midi_on[0].event_id)
	ids.append(midi_off[0].event_id)
	for i in range(1, ids.size()):
		assert_gt(float(ids[i]), float(ids[i - 1]), "event ids must increase monotonically")


func test_invalid_and_out_of_range_detections_are_dropped() -> void:
	var invalid := _hand_on(60, 0)
	invalid.status = OPVRTypes.DetectionStatus.INVALID
	assert_eq(fusion.ingest(invalid).size(), 0)
	assert_eq(fusion.ingest(null).size(), 0)
	var out_of_range := _hand_on(200, 0)
	assert_eq(fusion.ingest(out_of_range).size(), 0)
	# FINGER_ASSIGNED/control events pass through with a fresh event id.
	var other := _on(60, 0, MIDI, OPVRTypes.DetectionStatus.CONFIRMED, 1.0)
	other.event_type = OPVRTypes.NoteEventType.CONTROL_CHANGE
	var passed: Array[NoteDetection] = fusion.ingest(other)
	assert_eq(passed.size(), 1)
	assert_eq(passed[0].event_type, OPVRTypes.NoteEventType.CONTROL_CHANGE)
	assert_gt(float(passed[0].event_id), 0.0)
	# reset() clears voices.
	fusion.ingest(_midi_on(60, 100))
	fusion.ingest(_hand_on(62, 100))
	assert_true(fusion.is_midi_voice_active(60))
	assert_true(fusion.is_provisional_active(62))
	fusion.reset()
	assert_false(fusion.is_midi_voice_active(60))
	assert_false(fusion.is_provisional_active(62))
	assert_eq(fusion.get_midi_voice_count(), 0)
	assert_eq(fusion.get_provisional_count(), 0)
