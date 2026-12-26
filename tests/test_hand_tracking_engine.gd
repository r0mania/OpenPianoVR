extends TestCase
## Tests for PianoHandTrackingEngine: per-finger derived state, trajectories, velocity,
## flexion/orientation, confidence sources, missing-finger handling, provider polling.

const L: int = OPVRTypes.HandId.LEFT
const R: int = OPVRTypes.HandId.RIGHT


class FakeProvider:
	extends HandTrackingProvider
	var frames: Array[HandFrame] = []
	var available: bool = true
	var poll_calls: int = 0
	var reset_calls: int = 0

	func get_provider_name() -> String:
		return "fake"

	func is_available() -> bool:
		return available

	func poll(timestamp_us: int) -> HandFrame:
		poll_calls += 1
		if frames.is_empty():
			var frame := HandFrame.new()
			frame.timestamp_us = timestamp_us
			return frame
		return frames.pop_front()

	func reset() -> void:
		reset_calls += 1


func _make_hand(
	hand_id: int, ts: int, tips: Dictionary, confidence: float = -1.0, tracked: bool = true
) -> NormalizedHand:
	var hand := NormalizedHand.new(hand_id, ts)
	hand.tracked = tracked
	if confidence >= 0.0:
		hand.confidence_available = true
		hand.confidence = confidence
	for finger_id in tips.keys():
		hand.set_fingertip(int(finger_id), tips[finger_id])
	return hand


func _frame(ts: int, hands: Array) -> HandFrame:
	var frame := HandFrame.new()
	frame.timestamp_us = ts
	for hand in hands:
		frame.set_hand(hand)
	return frame


func _five_tips(y: float) -> Dictionary:
	return {
		1: Vector3(-0.04, y, 0.0),
		2: Vector3(-0.02, y, 0.0),
		3: Vector3(0.0, y, 0.0),
		4: Vector3(0.02, y, 0.0),
		5: Vector3(0.04, y, 0.0),
	}


func test_initial_state_and_null_provider() -> void:
	var engine := PianoHandTrackingEngine.new()
	assert_eq(engine.get_provider_name(), "none")
	assert_eq(engine.get_tracked_finger_count(), 0)
	assert_eq(engine.get_finger_states_for_hand(R).size(), 5)
	assert_eq(engine.get_finger_states_for_hand(L).size(), 5)
	assert_null(engine.get_finger_state(OPVRTypes.HandId.UNKNOWN, 1))
	var state: FingerTrackingState = engine.get_finger_state(R, OPVRTypes.FingerId.INDEX)
	assert_not_null(state)
	assert_false(state.valid)
	assert_eq(state.confidence_source, "none")
	assert_eq(state.label(), "RightHand + Finger2")
	# Polling with no provider returns an empty, timestamped frame.
	var frame: HandFrame = engine.poll(1234)
	assert_not_null(frame)
	assert_eq(frame.timestamp_us, 1234)
	assert_true(frame.is_empty())
	assert_eq(engine.get_empty_frame_count(), 1)
	assert_eq(engine.get_tracked_finger_count(), 0)
	# Null provider behaves the same but reports its name and counts as available.
	var null_engine := PianoHandTrackingEngine.new(NullHandTrackingProvider.new())
	assert_eq(null_engine.get_provider_name(), "null")
	assert_true(null_engine.get_provider().is_available() == false, "null provider has no data")
	var null_frame: HandFrame = null_engine.poll(50)
	assert_eq(null_frame.timestamp_us, 50)
	assert_eq(null_engine.get_tracked_finger_count(), 0)


func test_ingest_frame_exposes_all_ten_fingers_and_pose() -> void:
	var engine := PianoHandTrackingEngine.new()
	var left := _make_hand(L, 1000, _five_tips(0.020))
	var right := _make_hand(R, 1000, _five_tips(0.015))
	var frame := _frame(1000, [left, right])
	var returned: HandFrame = engine.ingest_frame(frame)
	assert_eq(returned, frame)
	assert_eq(engine.get_last_frame(), frame)
	assert_eq(engine.get_tracked_finger_count(), 10)
	for hand_id in [L, R]:
		assert_true(engine.is_hand_tracked(hand_id))
		var states: Array[FingerTrackingState] = engine.get_finger_states_for_hand(hand_id)
		assert_eq(states.size(), 5)
		for i in range(5):
			var state: FingerTrackingState = states[i]
			assert_true(state.valid)
			assert_eq(state.hand_id, hand_id)
			assert_eq(state.finger_id, i + 1)
			assert_eq(state.frames_tracked, 1)
			assert_eq(state.last_seen_us, 1000)
			assert_eq(state.first_seen_us, 1000)
	assert_almost_eq(engine.get_finger_state(R, 2).tip_position.y, 0.015, 0.000001)
	assert_almost_eq(engine.get_finger_state(L, 5).tip_position.x, 0.04, 0.000001)
	# Wrist/palm/joint data remain available through the last frame's normalized hands.
	var stored_right: NormalizedHand = engine.get_last_frame().get_tracked_hand(R)
	assert_not_null(stored_right)
	assert_true(stored_right.is_joint_valid(NormalizedHand.JOINT_WRIST))
	assert_true(stored_right.is_joint_valid(NormalizedHand.JOINT_PALM))
	assert_true(stored_right.is_joint_valid(NormalizedHand.JOINT_INDEX_METACARPAL))


func test_velocity_smoothing_gap_and_clamp() -> void:
	var engine := PianoHandTrackingEngine.new()
	var y_positions: Array[float] = [0.10, 0.08, 0.07, 0.07, 0.07, 0.07, 0.07, 0.07]
	for i in range(y_positions.size()):
		var ts: int = i * 10000
		engine.ingest_frame(_frame(ts, [_make_hand(R, ts, {2: Vector3(0.0, y_positions[i], 0.0)})]))
		var state: FingerTrackingState = engine.get_finger_state(R, 2)
		if i == 0:
			assert_almost_eq(
				state.tip_velocity_mps.y, 0.0, 0.000001, "first observation has zero velocity"
			)
		elif i == 1:
			assert_almost_eq(
				state.tip_velocity_mps.y, -1.0, 0.0001, "half of raw -2 m/s (smoothing 0.5)"
			)
		elif i == 2:
			assert_almost_eq(state.tip_velocity_mps.y, -1.0, 0.0001, "lerp(-1, -1) stays -1")
		elif i == 3:
			assert_almost_eq(
				state.tip_velocity_mps.y, -0.5, 0.0001, "stationary frame halves smoothed velocity"
			)
		elif i == 7:
			assert_lt(absf(state.tip_velocity_mps.y), 0.05, "stationary finger decays towards zero")
		assert_almost_eq(state.tip_speed_mps, state.tip_velocity_mps.length(), 0.000001)
	# Long gap: velocity resets instead of spiking across the discontinuity.
	var state_gap: FingerTrackingState = engine.get_finger_state(R, 2)
	var before_y: float = state_gap.tip_position.y
	engine.ingest_frame(
		_frame(2000000, [_make_hand(R, 2000000, {2: Vector3(0.0, before_y - 0.05, 0.0)})])
	)
	state_gap = engine.get_finger_state(R, 2)
	assert_almost_eq(state_gap.tip_velocity_mps.y, 0.0, 0.000001)
	assert_true(state_gap.valid)
	assert_eq(state_gap.frames_tracked, y_positions.size() + 1)
	# Absurd jump within a short dt is clamped to max_tracked_speed_mps.
	var ts_short: int = 2010000
	engine.ingest_frame(
		_frame(ts_short, [_make_hand(R, ts_short, {2: Vector3(5.0, before_y - 0.05, 0.0)})])
	)
	var clamped: FingerTrackingState = engine.get_finger_state(R, 2)
	assert_lte(clamped.tip_speed_mps, engine.max_tracked_speed_mps + 0.0001)
	assert_gt(clamped.tip_speed_mps, 0.0)


func test_trajectory_history_is_bounded_and_ordered() -> void:
	var engine := PianoHandTrackingEngine.new()
	assert_eq(engine.get_trajectory(R, 2).size(), 0)
	var total: int = 25
	for i in range(total):
		var ts: int = i * 8333
		engine.ingest_frame(_frame(ts, [_make_hand(R, ts, {2: Vector3(0.001 * i, 0.05, 0.0)})]))
	var trajectory: Array = engine.get_trajectory(R, 2)
	assert_eq(trajectory.size(), engine.max_trajectory_samples)
	var previous_ts: int = -1
	for sample in trajectory:
		var sample_ts: int = int((sample as Dictionary)["timestamp_us"])
		assert_gt(float(sample_ts), float(previous_ts), "trajectory samples are chronological")
		previous_ts = sample_ts
	var last_sample: Dictionary = trajectory[trajectory.size() - 1]
	assert_eq(int(last_sample["timestamp_us"]), (total - 1) * 8333)
	assert_almost_eq((last_sample["position"] as Vector3).x, 0.024, 0.0001)
	# Returned trajectory is a copy.
	(last_sample as Dictionary)["timestamp_us"] = -999
	assert_eq(
		int(engine.get_trajectory(R, 2)[trajectory.size() - 1]["timestamp_us"]), (total - 1) * 8333
	)
	# Trajectories are per finger.
	assert_eq(engine.get_trajectory(R, 3).size(), 0)
	assert_eq(engine.get_trajectory(L, 2).size(), 0)


func test_flexion_direction_and_orientation() -> void:
	# Bent index finger (90 degrees at the distal joint) + middle/little anchors.
	var hand := NormalizedHand.new(R, 500)
	hand.tracked = true
	hand.set_joint(6, Vector3(0.0, 0.20, 0.0), true)
	hand.set_joint(7, Vector3(0.0, 0.17, 0.0), true)
	hand.set_joint(8, Vector3(0.0, 0.14, 0.0), true)
	hand.set_joint(9, Vector3(0.0, 0.11, 0.0), true)
	hand.set_joint(10, Vector3(0.0, 0.11, -0.03), true)
	hand.set_joint(NormalizedHand.JOINT_WRIST, Vector3(0.0, 0.30, 0.0), true)
	hand.set_joint(NormalizedHand.JOINT_PALM, Vector3(0.0, 0.25, 0.0), true)
	hand.set_joint(11, Vector3(0.0, 0.22, 0.0), true)
	# Joint 6 is the index metacarpal (already placed along the index chain).
	hand.set_joint(NormalizedHand.JOINT_LITTLE_METACARPAL, Vector3(-0.02, 0.21, 0.0), true)
	var engine := PianoHandTrackingEngine.new()
	engine.ingest_frame(_frame(500, [hand]))
	var index_state: FingerTrackingState = engine.get_finger_state(R, 2)
	assert_true(index_state.valid)
	assert_almost_eq(index_state.flexion_deg, 90.0, 0.1)
	assert_almost_eq(index_state.direction.x, 0.0, 0.0001)
	assert_almost_eq(index_state.direction.y, 0.0, 0.0001)
	assert_almost_eq(index_state.direction.z, -1.0, 0.0001)
	assert_false(engine.get_finger_state(R, 1).valid, "unset thumb must not be valid")
	var orientation: Dictionary = engine.get_hand_orientation(R)
	assert_true(bool(orientation["tracked"]))
	var forward: Vector3 = orientation["forward"]
	assert_almost_eq(
		forward.length(), 1.0, 0.0001, "forward vector is normalized (middle MCP - wrist)"
	)
	assert_almost_eq(forward.y, -1.0, 0.0001)
	var palm_normal: Vector3 = orientation["palm_normal"]
	assert_almost_eq(palm_normal.length(), 1.0, 0.0001)
	# Straight synthetic fingers: flexion 0, direction straight down.
	var engine2 := PianoHandTrackingEngine.new()
	engine2.ingest_frame(_frame(10, [_make_hand(L, 10, _five_tips(0.01))]))
	var straight: FingerTrackingState = engine2.get_finger_state(L, 3)
	assert_almost_eq(straight.flexion_deg, 0.0, 0.01)
	assert_almost_eq(straight.direction.y, -1.0, 0.0001)
	assert_true(engine2.is_hand_tracked(L))
	var orient_left: Dictionary = engine2.get_hand_orientation(L)
	assert_almost_eq((orient_left["palm_normal"] as Vector3).length(), 1.0, 0.0001)
	# Hand with no wrist/palm/middle joints cannot have a tracked orientation.
	var bare := NormalizedHand.new(L, 20)
	bare.tracked = true
	bare.set_joint(10, Vector3(0.0, 0.01, 0.0), true)
	bare.set_joint(9, Vector3(0.0, 0.03, 0.0), true)
	engine2.ingest_frame(_frame(20, [bare]))
	assert_false(engine2.is_hand_tracked(L))
	assert_true(
		engine2.get_finger_state(L, 2).valid, "finger can be valid even without orientation anchors"
	)
	assert_eq(engine2.get_hand_orientation(L)["forward"] as Vector3, Vector3.ZERO)


func test_missing_hands_and_recovery_are_isolated() -> void:
	var engine := PianoHandTrackingEngine.new()
	var frame0 := _frame(
		0,
		[
			_make_hand(L, 0, {1: Vector3(-0.04, 0.02, 0.0), 2: Vector3(-0.02, 0.02, 0.0)}),
			_make_hand(R, 0, {2: Vector3(0.02, 0.10, 0.0)}),
		]
	)
	engine.ingest_frame(frame0)
	assert_eq(engine.get_tracked_finger_count(), 3)
	# Left hand absent in the next frame.
	engine.ingest_frame(_frame(10000, [_make_hand(R, 10000, {2: Vector3(0.02, 0.09, 0.0)})]))
	var left_thumb: FingerTrackingState = engine.get_finger_state(L, 1)
	assert_false(left_thumb.valid, "missing hand marks its fingers invalid")
	assert_eq(left_thumb.tip_velocity_mps, Vector3.ZERO)
	assert_almost_eq(left_thumb.tip_speed_mps, 0.0, 0.0001)
	assert_almost_eq(left_thumb.confidence, 0.0, 0.0001)
	assert_eq(left_thumb.confidence_source, "none")
	assert_almost_eq(left_thumb.tip_position.y, 0.02, 0.0001, "last valid tip position is retained")
	assert_false(engine.is_hand_tracked(L))
	assert_true(engine.get_finger_state(R, 2).valid)
	assert_eq(engine.get_tracked_finger_count(), 1)
	# Left thumb returns at a different height: valid, zero velocity (no spike across loss).
	(
		engine
		. ingest_frame(
			_frame(
				20000,
				[
					_make_hand(L, 20000, {1: Vector3(-0.04, 0.05, 0.0)}),
					_make_hand(R, 20000, {2: Vector3(0.02, 0.08, 0.0)}),
				]
			)
		)
	)
	left_thumb = engine.get_finger_state(L, 1)
	assert_true(left_thumb.valid)
	assert_eq(left_thumb.tip_velocity_mps, Vector3.ZERO)
	assert_eq(left_thumb.confidence_source, "derived_coverage")
	assert_true(left_thumb.frames_tracked >= 2, "frames_tracked counts observations, not resets")
	assert_true(engine.get_finger_state(L, 2).valid == false, "other left fingers stayed untracked")
	assert_true(engine.is_hand_tracked(L))
	# Hand present but tracked=false marks all its fingers invalid.
	engine.ingest_frame(
		_frame(30000, [_make_hand(R, 30000, {2: Vector3(0.02, 0.07, 0.0)}, -1.0, false)])
	)
	assert_false(engine.get_finger_state(R, 2).valid)
	assert_false(engine.is_hand_tracked(R))
	assert_false(engine.get_finger_state(L, 1).valid, "left hand absent this frame too")
	assert_eq(engine.get_tracked_finger_count(), 0)
	# Valid frame with only some fingertips valid.
	engine.ingest_frame(_frame(40000, [_make_hand(R, 40000, {1: Vector3(0.0, 0.03, 0.0)})]))
	assert_true(engine.get_finger_state(R, 1).valid)
	assert_false(engine.get_finger_state(R, 2).valid)


func test_confidence_sources() -> void:
	var engine := PianoHandTrackingEngine.new()
	# Full synthetic skeleton, no provider confidence -> derived coverage = 1.0.
	engine.ingest_frame(_frame(0, [_make_hand(R, 0, _five_tips(0.01))]))
	var state: FingerTrackingState = engine.get_finger_state(R, 2)
	assert_eq(state.confidence_source, "derived_coverage")
	assert_almost_eq(state.confidence, 1.0, 0.0001)
	# Missing one intermediate joint lowers coverage (4/5 valid) while anchors stay.
	var partial := _make_hand(R, 10000, _five_tips(0.01))
	partial.set_joint(9, Vector3.ZERO, false)
	engine.ingest_frame(_frame(10000, [partial]))
	state = engine.get_finger_state(R, 2)
	assert_eq(state.confidence_source, "derived_coverage")
	assert_almost_eq(state.confidence, 0.85 * 0.8 + 0.15 * 1.0, 0.0001)
	assert_true(state.valid, "fingertip itself is still valid")
	# Palm and wrist invalid as well: anchors = 0.
	var partial2 := _make_hand(R, 20000, _five_tips(0.01))
	partial2.set_joint(9, Vector3.ZERO, false)
	partial2.set_joint(NormalizedHand.JOINT_WRIST, Vector3.ZERO, false)
	partial2.set_joint(NormalizedHand.JOINT_PALM, Vector3.ZERO, false)
	engine.ingest_frame(_frame(20000, [partial2]))
	state = engine.get_finger_state(R, 2)
	assert_almost_eq(state.confidence, 0.85 * 0.8, 0.0001)
	# The unrelated finger has full chain coverage (5/5) but shares the hand-level
	# wrist/palm anchors, so its score is 0.85 * 1.0 and higher than the index finger's.
	assert_almost_eq(engine.get_finger_state(R, 3).confidence, 0.85, 0.0001)
	assert_gt(
		engine.get_finger_state(R, 3).confidence, engine.get_finger_state(R, 2).confidence + 0.05
	)
	# Provider-supplied confidence takes precedence and is clamped to 0..1.
	engine.ingest_frame(_frame(30000, [_make_hand(R, 30000, _five_tips(0.01), 0.42)]))
	state = engine.get_finger_state(R, 2)
	assert_eq(state.confidence_source, "provider")
	assert_almost_eq(state.confidence, 0.42, 0.0001)
	engine.ingest_frame(_frame(40000, [_make_hand(R, 40000, _five_tips(0.01), 1.7)]))
	assert_almost_eq(engine.get_finger_state(R, 2).confidence, 1.0, 0.0001)


func test_provider_polling_and_reset() -> void:
	var provider := FakeProvider.new()
	var engine := PianoHandTrackingEngine.new(provider)
	assert_eq(engine.get_provider_name(), "fake")
	var provided := _frame(500, [_make_hand(R, 500, {2: Vector3(0.01, 0.02, 0.0)})])
	provider.frames.append(provided)
	var result: HandFrame = engine.poll(999)
	assert_eq(provider.poll_calls, 1)
	assert_eq(result, provided, "engine ingests the provider frame with its own sample timestamp")
	assert_true(engine.get_finger_state(R, 2).valid)
	assert_true(engine.is_hand_tracked(R))
	# Unavailable provider -> empty frame, all fingers become untracked.
	provider.available = false
	result = engine.poll(1500)
	assert_eq(result.timestamp_us, 1500)
	assert_false(engine.get_finger_state(R, 2).valid)
	assert_eq(engine.get_tracked_finger_count(), 0)
	# Reset clears state and forwards reset to the provider; binding remains.
	provider.available = true
	engine.ingest_frame(_frame(2000, [_make_hand(R, 2000, {2: Vector3(0.01, 0.02, 0.0)})]))
	engine.reset()
	assert_eq(provider.reset_calls, 1)
	assert_eq(engine.get_tracked_finger_count(), 0)
	assert_eq(engine.get_trajectory(R, 2).size(), 0)
	assert_null(engine.get_last_frame())
	assert_eq(engine.get_finger_state(R, 2).frames_tracked, 0)
	assert_eq(engine.get_provider_name(), "fake")
	# Engine works again after reset.
	engine.ingest_frame(_frame(3000, [_make_hand(R, 3000, {2: Vector3(0.01, 0.02, 0.0)})]))
	assert_true(engine.get_finger_state(R, 2).valid)
