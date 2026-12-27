class_name PianoContactRecognitionEngine
extends RefCounted
## Source A - hand-based key contact estimation.
##
## Maps tracked fingertips (piano-local space) to calibrated keys and emits
## ESTIMATED Note On/Off detections. It never emits CONFIRMED events on its own:
## confirmation comes from sensor fusion (MIDI or corroborating sources).
##
## Key behaviours:
## - Proximity alone does not trigger a note. A press requires entering the contact
##   zone (<= press_enter_distance_m) plus one of: deep contact, sufficient downward
##   velocity, or a minimum dwell time (to support slow, deliberate presses).
## - Hysteresis between press_enter_distance_m and press_exit_distance_m avoids
##   chatter near the surface.
## - Tracking loss while pressed holds the contact during occlusion_grace_us and then
##   releases it with status UNCERTAIN and reason "tracking_lost". No press is invented
##   while tracking is unreliable.
## - Sliding from one key to another releases the old key and requires a fresh press
##   criterion on the new key.
##
## Input hands must already be expressed in piano-local coordinates (metres).
## Call evaluate() once per tracking tick, even when hands are missing, so occlusion
## timers advance.

enum ContactState {
	IDLE = 0,
	APPROACHING = 1,
	PRESSED = 2,
	OCCLUDED = 3,
}

# Tunable thresholds (metres / m/s / microseconds). Defaults are provisional and must
# be calibrated against MIDI ground truth on real hardware (see docs/testing).
var hover_distance_m: float = 0.060
var press_enter_distance_m: float = 0.010
var deep_press_distance_m: float = 0.004
var press_exit_distance_m: float = 0.022
var edge_tolerance_m: float = 0.0
## While a finger is pressed, it stays locked to that key until its fingertip moves
## farther than this horizontal distance outside the key footprint (prevents key
## flicker/re-press from lateral tracking jitter across narrow black-key edges).
var key_lock_tolerance_m: float = 0.004
var min_press_speed_mps: float = 0.04
var min_dwell_us: int = 25000
var occlusion_grace_us: int = 80000
var max_dt_us: int = 100000
var min_tracking_confidence: float = 0.2
var max_confidence: float = 0.9
var velocity_smoothing: float = 0.5

var _profile: PianoProfile = null
var _layout: Array[KeyGeometry] = []
var _states: Dictionary = {}


func configure(profile: PianoProfile, layout: Array[KeyGeometry]) -> void:
	_profile = profile
	_layout = layout
	reset()


func is_configured() -> bool:
	return _profile != null and not _layout.is_empty()


func reset() -> void:
	_states.clear()


## Number of contacts currently held, including presses temporarily held through
## occlusion (ContactState.PRESSED or OCCLUDED).
func get_active_press_count() -> int:
	var count: int = 0
	for key in _states.keys():
		var state: int = int(_states[key]["state"])
		if state == ContactState.PRESSED or state == ContactState.OCCLUDED:
			count += 1
	return count


## Returns a copy of the tracking state for one finger (for diagnostics/tests).
func get_finger_state(hand_id: int, finger_id: int) -> Dictionary:
	var key: String = _finger_key(hand_id, finger_id)
	if not _states.has(key):
		return {}
	return (_states[key] as Dictionary).duplicate(true)


func get_all_states() -> Dictionary:
	return _states.duplicate(true)


static func _finger_key(hand_id: int, finger_id: int) -> String:
	return "%d:%d" % [hand_id, finger_id]


func _ensure_state(hand_id: int, finger_id: int) -> Dictionary:
	var key: String = _finger_key(hand_id, finger_id)
	if not _states.has(key):
		_states[key] = {
			"state": ContactState.IDLE,
			"hand_id": hand_id,
			"finger_id": finger_id,
			"key_midi": -1,
			"key_index": -1,
			"candidate_midi": -1,
			"contact_start_us": 0,
			"occluded_since_us": 0,
			"zone_key_midi": -1,
			"in_zone_since_us": 0,
			"suppress_midi": -1,
			"press_velocity_mps": 0.0,
			"velocity_y_mps": 0.0,
			"confidence": 0.0,
			"last_tip": Vector3.ZERO,
			"last_tip_valid": false,
			"last_update_us": 0,
		}
	return _states[key]


func _find_candidate_key(tip: Vector3) -> KeyGeometry:
	if _layout.is_empty():
		return null
	var tol: float = edge_tolerance_m
	# Black keys first: they physically sit above the white keys.
	if tol <= 0.0:
		return PianoCalibrationEngine.find_key_at(_layout, tip.x, tip.z)
	for key in _layout:
		if (
			key.is_black
			and tip.x >= key.x_min - tol
			and tip.x <= key.x_max + tol
			and tip.z >= key.z_min - tol
			and tip.z <= key.z_max + tol
		):
			return key
	for key in _layout:
		if (
			not key.is_black
			and tip.x >= key.x_min - tol
			and tip.x <= key.x_max + tol
			and tip.z >= key.z_min - tol
			and tip.z <= key.z_max + tol
		):
			return key
	return null


## Processes one tracking tick. Returns NoteDetection events in chronological order
## (all share the frame timestamp). Never emits CONFIRMED events.
func evaluate(frame: HandFrame, timestamp_us: int) -> Array[NoteDetection]:
	var events: Array[NoteDetection] = []
	if not is_configured() or frame == null:
		return events

	var touched: Dictionary = {}
	for hand in frame.hands:
		if hand == null:
			continue
		if hand.hand_id != OPVRTypes.HandId.LEFT and hand.hand_id != OPVRTypes.HandId.RIGHT:
			continue
		for finger_id in range(1, NormalizedHand.FINGER_COUNT + 1):
			var state_key: String = _finger_key(hand.hand_id, finger_id)
			touched[state_key] = true
			var st: Dictionary = _ensure_state(hand.hand_id, finger_id)
			if _is_tracking_reliable(hand, finger_id):
				_process_tracked_finger(st, hand, finger_id, timestamp_us, events)
			else:
				_process_unreliable_finger(st, timestamp_us, events)

	# Fingers that were pressed earlier but are absent from this frame are occluded.
	for state_key in _states.keys():
		if touched.has(state_key):
			continue
		var st: Dictionary = _states[state_key]
		if int(st["state"]) == ContactState.IDLE or int(st["state"]) == ContactState.APPROACHING:
			continue
		_process_unreliable_finger(st, timestamp_us, events)
	return events


func _is_tracking_reliable(hand: NormalizedHand, finger_id: int) -> bool:
	if not hand.tracked:
		return false
	if not hand.is_fingertip_valid(finger_id):
		return false
	if hand.confidence_available and hand.confidence < min_tracking_confidence:
		return false
	return true


func _process_unreliable_finger(st: Dictionary, now_us: int, events: Array[NoteDetection]) -> void:
	var state: int = int(st["state"])
	if state == ContactState.PRESSED:
		st["state"] = ContactState.OCCLUDED
		st["occluded_since_us"] = now_us
		st["velocity_y_mps"] = 0.0
		st["last_tip_valid"] = false
		return
	if state == ContactState.OCCLUDED:
		var elapsed: int = now_us - int(st["occluded_since_us"])
		if elapsed >= occlusion_grace_us:
			var lost_midi: int = int(st["key_midi"])
			_emit_release(
				st, events, now_us, OPVRTypes.DetectionStatus.UNCERTAIN, 0.15, "tracking_lost"
			)
			_reset_state_after_release(st)
			# Do not emit a fresh estimated press if the finger reappears still resting
			# on this key; re-arm only after it lifts or moves to another key.
			st["suppress_midi"] = lost_midi
		return
	# IDLE / APPROACHING: nothing to emit, just forget transient approach data.
	st["state"] = ContactState.IDLE
	st["candidate_midi"] = -1
	st["zone_key_midi"] = -1
	st["in_zone_since_us"] = 0
	st["velocity_y_mps"] = 0.0
	st["last_tip_valid"] = false


func _process_tracked_finger(
	st: Dictionary, hand: NormalizedHand, finger_id: int, now_us: int, events: Array[NoteDetection]
) -> void:
	var tip: Vector3 = hand.get_fingertip(finger_id)
	var state: int = int(st["state"])
	var dt_us: int = 0
	if bool(st["last_tip_valid"]):
		dt_us = now_us - int(st["last_update_us"])

	# Long gap between observations treated as tracking interruption.
	if dt_us > max_dt_us and (state == ContactState.PRESSED or state == ContactState.OCCLUDED):
		if state == ContactState.PRESSED:
			st["state"] = ContactState.OCCLUDED
			st["occluded_since_us"] = int(st["last_update_us"]) + max_dt_us
		_process_unreliable_finger(st, now_us, events)
		if int(st["state"]) == ContactState.OCCLUDED:
			# Still within the occlusion grace window: remember the tip but keep holding.
			st["last_tip"] = tip
			st["last_update_us"] = now_us
			st["last_tip_valid"] = true
			return
		state = int(st["state"])

	var key: KeyGeometry = _find_candidate_key(tip)
	# Sticky key lock: while pressed, keep the current key as long as the fingertip is
	# within key_lock_tolerance_m of its footprint and not lifted above the exit band.
	if state == ContactState.PRESSED and (key == null or key.midi_note != int(st["key_midi"])):
		var locked_key: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(
			_layout, int(st["key_midi"])
		)
		if (
			locked_key != null
			and locked_key.horizontal_distance_xz(tip.x, tip.z) <= key_lock_tolerance_m
			and (tip.y - locked_key.top_y) <= press_exit_distance_m
		):
			key = locked_key
	var vy: float = 0.0
	if dt_us > 0 and dt_us <= max_dt_us:
		var raw_vy: float = (
			(tip.y - (st["last_tip"] as Vector3).y)
			/ (float(dt_us) / float(OPVRTypes.US_PER_SECOND))
		)
		raw_vy = clampf(raw_vy, -3.0, 3.0)
		var previous_vy: float = float(st["velocity_y_mps"])
		vy = lerpf(previous_vy, raw_vy, velocity_smoothing)
	st["velocity_y_mps"] = vy
	st["last_tip"] = tip
	st["last_update_us"] = now_us
	st["last_tip_valid"] = true

	# Handle recovery from occlusion first.
	if state == ContactState.OCCLUDED:
		var pressed_midi: int = int(st["key_midi"])
		if (
			key != null
			and key.midi_note == pressed_midi
			and (tip.y - key.top_y) <= press_exit_distance_m
		):
			# Finger reappeared still on the same key: resume the existing press.
			st["state"] = ContactState.PRESSED
			st["occluded_since_us"] = 0
			st["confidence"] = _press_confidence(tip.y - key.top_y, 0.0, hand)
			return
		# Released or moved elsewhere while occluded.
		_emit_release(
			st, events, now_us, OPVRTypes.DetectionStatus.ESTIMATED, 0.5, "released_after_occlusion"
		)
		_reset_state_after_release(st)
		state = ContactState.IDLE

	# Finger left the keyboard footprint.
	if key == null:
		# Valid tracking away from the keyboard ends any post-loss re-association hold.
		st["suppress_midi"] = -1
		if state == ContactState.PRESSED:
			_emit_release(
				st,
				events,
				now_us,
				OPVRTypes.DetectionStatus.ESTIMATED,
				_release_confidence(st),
				"left_key_zone"
			)
		_reset_state_after_release(st)
		st["state"] = ContactState.IDLE if tip.y > hover_distance_m else ContactState.APPROACHING
		return

	var clearance: float = tip.y - key.top_y
	var in_zone: bool = clearance <= press_enter_distance_m
	st["candidate_midi"] = key.midi_note

	# Tracking-loss re-association guard: after an UNCERTAIN tracking_lost release,
	# a finger that reappears still resting on the same key must not produce a fresh
	# ESTIMATED press (it would duplicate the note that was already held). Wait until
	# the finger lifts above the exit threshold or moves to a different key.
	var suppressed_midi: int = int(st["suppress_midi"])
	if suppressed_midi >= 0 and state != ContactState.PRESSED:
		if key.midi_note != suppressed_midi or clearance >= press_exit_distance_m:
			st["suppress_midi"] = -1
		else:
			st["state"] = (
				ContactState.APPROACHING if clearance <= hover_distance_m else ContactState.IDLE
			)
			st["zone_key_midi"] = -1
			st["in_zone_since_us"] = 0
			st["confidence"] = 0.0
			return

	if state == ContactState.PRESSED:
		if key.midi_note == int(st["key_midi"]):
			if clearance >= press_exit_distance_m:
				_emit_release(
					st,
					events,
					now_us,
					OPVRTypes.DetectionStatus.ESTIMATED,
					_release_confidence(st),
					"lifted"
				)
				_reset_state_after_release(st)
				st["state"] = (
					ContactState.APPROACHING if clearance <= hover_distance_m else ContactState.IDLE
				)
				return
			st["confidence"] = _press_confidence(clearance, vy, hand)
			return
		# Slid onto a different key without lifting: release the old one and require a
		# fresh press criterion for the new key.
		_emit_release(
			st,
			events,
			now_us,
			OPVRTypes.DetectionStatus.ESTIMATED,
			_release_confidence(st),
			"slid_to_other_key"
		)
		_reset_state_after_release(st)
		# Lateral sliding is not a downward strike: clear residual vertical velocity
		# so the destination key requires deep contact or a fresh dwell.
		st["velocity_y_mps"] = 0.0
		vy = 0.0
		state = ContactState.IDLE

	# Not pressed: manage the contact-zone dwell timer.
	if in_zone:
		if int(st["zone_key_midi"]) != key.midi_note or int(st["in_zone_since_us"]) == 0:
			st["zone_key_midi"] = key.midi_note
			st["in_zone_since_us"] = now_us
	else:
		st["zone_key_midi"] = -1
		st["in_zone_since_us"] = 0

	var dwell_us: int = 0
	if in_zone and int(st["zone_key_midi"]) == key.midi_note and int(st["in_zone_since_us"]) != 0:
		dwell_us = now_us - int(st["in_zone_since_us"])
	var deep_contact: bool = clearance <= deep_press_distance_m
	var falling_fast: bool = vy <= -min_press_speed_mps
	if in_zone and (deep_contact or falling_fast or dwell_us >= min_dwell_us):
		var confidence: float = _press_confidence(clearance, vy, hand)
		var key_index: int = PianoCalibrationEngine.key_index_by_midi(_layout, key.midi_note)
		var det := NoteDetection.new()
		det.event_type = OPVRTypes.NoteEventType.NOTE_ON
		det.timestamp_us = now_us
		det.midi_note = key.midi_note
		det.velocity = 0
		det.source = OPVRTypes.DetectionSource.HAND_CONTACT
		det.status = OPVRTypes.DetectionStatus.ESTIMATED
		det.confidence = confidence
		det.hand_id = hand.hand_id
		det.finger_id = finger_id
		det.finger_confidence = confidence
		det.key_index = key_index
		det.reason = "hand_contact"
		events.append(det)
		st["state"] = ContactState.PRESSED
		st["key_midi"] = key.midi_note
		st["key_index"] = key_index
		st["contact_start_us"] = now_us
		st["occluded_since_us"] = 0
		st["press_velocity_mps"] = maxf(0.0, -vy)
		st["confidence"] = confidence
		st["zone_key_midi"] = -1
		st["in_zone_since_us"] = 0
		return

	st["state"] = ContactState.APPROACHING if clearance <= hover_distance_m else ContactState.IDLE
	st["confidence"] = 0.0


func _emit_release(
	st: Dictionary,
	events: Array[NoteDetection],
	now_us: int,
	status: int,
	confidence: float,
	reason: String
) -> void:
	var det := NoteDetection.new()
	det.event_type = OPVRTypes.NoteEventType.NOTE_OFF
	det.timestamp_us = now_us
	det.midi_note = int(st["key_midi"])
	det.velocity = 0
	det.source = OPVRTypes.DetectionSource.HAND_CONTACT
	det.status = status
	det.confidence = confidence
	det.hand_id = int(st["hand_id"])
	det.finger_id = int(st["finger_id"])
	det.finger_confidence = confidence
	det.key_index = int(st.get("key_index", -1))
	det.reason = reason
	events.append(det)


func _reset_state_after_release(st: Dictionary) -> void:
	st["state"] = ContactState.IDLE
	st["key_midi"] = -1
	st["key_index"] = -1
	st["contact_start_us"] = 0
	st["occluded_since_us"] = 0
	st["zone_key_midi"] = -1
	st["in_zone_since_us"] = 0
	st["press_velocity_mps"] = 0.0
	st["confidence"] = 0.0


func _press_confidence(clearance: float, vy: float, hand: NormalizedHand) -> float:
	var depth_term: float = clampf(
		1.0 - maxf(clearance, 0.0) / maxf(press_enter_distance_m, 0.0001), 0.0, 1.0
	)
	var speed_term: float = clampf(-vy / maxf(min_press_speed_mps * 8.0, 0.0001), 0.0, 1.0)
	var track_term: float = clampf(hand.confidence, 0.0, 1.0) if hand.confidence_available else 0.6
	var confidence: float = 0.40 + 0.25 * depth_term + 0.20 * speed_term + 0.15 * track_term
	return clampf(confidence, 0.05, max_confidence)


func _release_confidence(st: Dictionary) -> float:
	return clampf(float(st.get("confidence", 0.5)), 0.3, max_confidence)
