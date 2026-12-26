class_name PianoHandTrackingEngine
extends RefCounted
## Central normalized hand-tracking engine.
##
## Wraps a HandTrackingProvider (native OpenXR provider in future, simulator/desktop in
## tests) and maintains per-finger tracking state for both hands and all ten fingers:
## fingertip position, smoothed velocity/speed, direction, flexion, bounded trajectory
## history, derived confidence and last-seen timestamps, plus hand orientation.
##
## Recognition engines receive the plain HandFrame (NormalizedHand joints); this engine
## adds the temporal/derived information needed by gameplay, visualisation and metrics.
## It never fabricates a tracked finger when the frame lacks a valid fingertip.

const LEFT: int = OPVRTypes.HandId.LEFT
const RIGHT: int = OPVRTypes.HandId.RIGHT

var max_dt_us: int = 100000
var velocity_smoothing: float = 0.5
var max_tracked_speed_mps: float = 10.0
var max_trajectory_samples: int = 16

var _provider: HandTrackingProvider = null
var _states: Dictionary = {}
var _trajectories: Dictionary = {}
var _hand_orientation: Dictionary = {}
var _last_frame: HandFrame = null
var _empty_frame_count: int = 0


func _init(p_provider: HandTrackingProvider = null) -> void:
	_init_states()
	if p_provider != null:
		_provider = p_provider


func _init_states() -> void:
	_states.clear()
	_trajectories.clear()
	_hand_orientation.clear()
	for hand_id in [LEFT, RIGHT]:
		for finger_id in range(1, NormalizedHand.FINGER_COUNT + 1):
			var key: String = _finger_key(hand_id, finger_id)
			var state := FingerTrackingState.new()
			state.hand_id = hand_id
			state.finger_id = finger_id
			_states[key] = state
			_trajectories[key] = []
		_hand_orientation[hand_id] = {
			"tracked": false,
			"forward": Vector3.ZERO,
			"palm_normal": Vector3.ZERO,
			"timestamp_us": 0,
		}


static func _finger_key(hand_id: int, finger_id: int) -> String:
	return "%d:%d" % [hand_id, finger_id]


# ---------------------------------------------------------------------------
# Provider binding & polling
# ---------------------------------------------------------------------------


func bind_provider(provider: HandTrackingProvider) -> void:
	_provider = provider


func get_provider() -> HandTrackingProvider:
	return _provider


func get_provider_name() -> String:
	if _provider == null:
		return "none"
	return _provider.get_provider_name()


## Polls the bound provider (if available) and ingests the resulting frame.
## When no provider or an unavailable provider is bound, an empty frame is ingested
## so all fingers become untracked.
func poll(timestamp_us: int) -> HandFrame:
	if _provider == null or not _provider.is_available():
		var empty := HandFrame.new()
		empty.timestamp_us = timestamp_us
		return ingest_frame(empty)
	return ingest_frame(_provider.poll(timestamp_us))


## Processes one HandFrame and updates derived per-finger state. Returns the frame.
func ingest_frame(frame: HandFrame) -> HandFrame:
	if frame == null:
		frame = HandFrame.new()
	_last_frame = frame
	var timestamp_us: int = frame.timestamp_us
	if frame.is_empty():
		_empty_frame_count += 1
	else:
		_empty_frame_count = 0

	var seen: Dictionary = {}
	for hand in frame.hands:
		if hand == null:
			continue
		if hand.hand_id != LEFT and hand.hand_id != RIGHT:
			continue
		_update_hand_orientation(hand, timestamp_us)
		for finger_id in range(1, NormalizedHand.FINGER_COUNT + 1):
			var key: String = _finger_key(hand.hand_id, finger_id)
			var state: FingerTrackingState = _states[key]
			if not hand.tracked or not hand.is_fingertip_valid(finger_id):
				if state.valid:
					_mark_missing(state)
				continue
			seen[key] = true
			_update_tracked_finger(state, key, hand, finger_id, timestamp_us)

	for key in _states.keys():
		if seen.has(key):
			continue
		var state: FingerTrackingState = _states[key]
		if state.valid:
			_mark_missing(state)

	# Hands absent or untracked in this frame are no longer orientation-tracked.
	for hand_id in [LEFT, RIGHT]:
		var hand: NormalizedHand = frame.get_tracked_hand(hand_id)
		if hand == null:
			var info: Dictionary = _hand_orientation[hand_id]
			info["tracked"] = false
	return frame


func _update_tracked_finger(
	state: FingerTrackingState, key: String, hand: NormalizedHand, finger_id: int, timestamp_us: int
) -> void:
	var tip: Vector3 = hand.get_fingertip(finger_id)
	var dt_us: int = 0
	if state.valid:
		dt_us = timestamp_us - state.last_seen_us
	if state.valid and dt_us > 0 and dt_us <= max_dt_us:
		var raw_velocity: Vector3 = (
			(tip - state.tip_position) / (float(dt_us) / float(OPVRTypes.US_PER_SECOND))
		)
		if raw_velocity.length() > max_tracked_speed_mps:
			raw_velocity = raw_velocity.normalized() * max_tracked_speed_mps
		state.tip_velocity_mps = state.tip_velocity_mps.lerp(raw_velocity, velocity_smoothing)
	else:
		# First observation, recovery after loss, duplicate timestamp or long gap:
		# never report a velocity spike across the discontinuity.
		state.tip_velocity_mps = Vector3.ZERO
	state.valid = true
	state.tip_position = tip
	state.tip_speed_mps = state.tip_velocity_mps.length()
	state.direction = hand.get_finger_direction(finger_id)
	state.flexion_deg = hand.get_finger_flexion_deg(finger_id)
	_update_confidence(state, hand, finger_id)
	if state.frames_tracked == 0:
		state.first_seen_us = timestamp_us
	state.last_seen_us = timestamp_us
	state.frames_tracked += 1
	_append_trajectory(key, timestamp_us, tip)


func _mark_missing(state: FingerTrackingState) -> void:
	state.valid = false
	state.tip_velocity_mps = Vector3.ZERO
	state.tip_speed_mps = 0.0
	state.confidence = 0.0
	state.confidence_source = "none"


func _update_confidence(state: FingerTrackingState, hand: NormalizedHand, finger_id: int) -> void:
	if hand.confidence_available:
		state.confidence = clampf(hand.confidence, 0.0, 1.0)
		state.confidence_source = "provider"
		return
	# OpenXR exposes no scalar confidence. Derive an honest coverage-based quality in
	# 0..1: fraction of valid joints along the finger chain plus palm/wrist anchors.
	# This is NOT a calibrated probability of correctness; it only reflects how
	# complete the skeleton is for this finger.
	var chain: Array = NormalizedHand.finger_joint_indices(finger_id)
	var valid_joints: int = 0
	for joint_index in chain:
		if hand.is_joint_valid(int(joint_index)):
			valid_joints += 1
	var coverage: float = float(valid_joints) / float(maxi(1, chain.size()))
	var anchors: float = (
		0.5
		* float(
			(
				int(hand.is_joint_valid(NormalizedHand.JOINT_WRIST))
				+ int(hand.is_joint_valid(NormalizedHand.JOINT_PALM))
			)
		)
	)
	state.confidence = clampf(0.85 * coverage + 0.15 * anchors, 0.0, 1.0)
	state.confidence_source = "derived_coverage"


func _append_trajectory(key: String, timestamp_us: int, tip: Vector3) -> void:
	var samples: Array = _trajectories[key]
	samples.append({"timestamp_us": timestamp_us, "position": tip})
	while samples.size() > max_trajectory_samples:
		samples.pop_front()


func _update_hand_orientation(hand: NormalizedHand, timestamp_us: int) -> void:
	var info: Dictionary = _hand_orientation[hand.hand_id]
	if not hand.tracked:
		info["tracked"] = false
		return
	var wrist_valid: bool = hand.is_joint_valid(NormalizedHand.JOINT_WRIST)
	var palm_valid: bool = hand.is_joint_valid(NormalizedHand.JOINT_PALM)
	var middle_mcp_valid: bool = hand.is_joint_valid(11)
	var forward: Vector3 = Vector3.ZERO
	if wrist_valid and middle_mcp_valid:
		forward = hand.get_joint(11) - hand.get_joint(NormalizedHand.JOINT_WRIST)
	elif wrist_valid and palm_valid:
		forward = (
			hand.get_joint(NormalizedHand.JOINT_PALM) - hand.get_joint(NormalizedHand.JOINT_WRIST)
		)
	if forward.length_squared() > 1e-10:
		forward = forward.normalized()
	var palm_normal: Vector3 = Vector3.ZERO
	if (
		hand.is_joint_valid(NormalizedHand.JOINT_INDEX_METACARPAL)
		and hand.is_joint_valid(NormalizedHand.JOINT_LITTLE_METACARPAL)
	):
		var across: Vector3 = (
			hand.get_joint(NormalizedHand.JOINT_INDEX_METACARPAL)
			- hand.get_joint(NormalizedHand.JOINT_LITTLE_METACARPAL)
		)
		var cross: Vector3 = forward.cross(across)
		if cross.length_squared() > 1e-10:
			palm_normal = cross.normalized()
	info["forward"] = forward
	info["palm_normal"] = palm_normal
	info["tracked"] = wrist_valid or palm_valid or middle_mcp_valid
	info["timestamp_us"] = timestamp_us


# ---------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------


func get_finger_state(hand_id: int, finger_id: int) -> FingerTrackingState:
	var key: String = _finger_key(hand_id, finger_id)
	if not _states.has(key):
		return null
	return _states[key]


func get_finger_states_for_hand(hand_id: int) -> Array[FingerTrackingState]:
	var result: Array[FingerTrackingState] = []
	if hand_id != LEFT and hand_id != RIGHT:
		return result
	for finger_id in range(1, NormalizedHand.FINGER_COUNT + 1):
		result.append(_states[_finger_key(hand_id, finger_id)])
	return result


func get_tracked_finger_count() -> int:
	var count: int = 0
	for key in _states.keys():
		if (_states[key] as FingerTrackingState).valid:
			count += 1
	return count


func is_hand_tracked(hand_id: int) -> bool:
	if not _hand_orientation.has(hand_id):
		return false
	return bool((_hand_orientation[hand_id] as Dictionary)["tracked"])


## Returns { tracked, forward, palm_normal, timestamp_us } for a hand.
func get_hand_orientation(hand_id: int) -> Dictionary:
	if not _hand_orientation.has(hand_id):
		return {
			"tracked": false,
			"forward": Vector3.ZERO,
			"palm_normal": Vector3.ZERO,
			"timestamp_us": 0
		}
	return (_hand_orientation[hand_id] as Dictionary).duplicate()


## Chronological trajectory samples [{timestamp_us, position}] (copy).
func get_trajectory(hand_id: int, finger_id: int) -> Array:
	var key: String = _finger_key(hand_id, finger_id)
	if not _trajectories.has(key):
		return []
	return (_trajectories[key] as Array).duplicate(true)


func get_last_frame() -> HandFrame:
	return _last_frame


func get_empty_frame_count() -> int:
	return _empty_frame_count


## Clears derived state and resets the bound provider. The provider binding is kept.
func reset() -> void:
	_init_states()
	_last_frame = null
	_empty_frame_count = 0
	if _provider != null:
		_provider.reset()
