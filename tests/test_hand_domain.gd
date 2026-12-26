extends TestCase
## Tests for NormalizedHand, HandFrame and shared OPVRTypes conventions.


func test_finger_numbering_and_labels() -> void:
	assert_eq(OPVRTypes.FingerId.THUMB, 1)
	assert_eq(OPVRTypes.FingerId.INDEX, 2)
	assert_eq(OPVRTypes.FingerId.MIDDLE, 3)
	assert_eq(OPVRTypes.FingerId.RING, 4)
	assert_eq(OPVRTypes.FingerId.LITTLE, 5)
	assert_eq(
		OPVRTypes.finger_label(OPVRTypes.HandId.RIGHT, OPVRTypes.FingerId.MIDDLE),
		"RightHand + Finger3"
	)
	assert_eq(
		OPVRTypes.finger_label(OPVRTypes.HandId.LEFT, OPVRTypes.FingerId.THUMB),
		"LeftHand + Finger1"
	)
	assert_eq(
		OPVRTypes.finger_label(OPVRTypes.HandId.UNKNOWN, OPVRTypes.FingerId.THUMB),
		"UnknownHand + UnknownFinger"
	)


func test_opxr_joint_layout_helpers() -> void:
	assert_eq(NormalizedHand.JOINT_COUNT, 26)
	assert_eq(NormalizedHand.fingertip_index(OPVRTypes.FingerId.THUMB), 5)
	assert_eq(NormalizedHand.fingertip_index(OPVRTypes.FingerId.INDEX), 10)
	assert_eq(NormalizedHand.fingertip_index(OPVRTypes.FingerId.MIDDLE), 15)
	assert_eq(NormalizedHand.fingertip_index(OPVRTypes.FingerId.RING), 20)
	assert_eq(NormalizedHand.fingertip_index(OPVRTypes.FingerId.LITTLE), 25)
	assert_eq(NormalizedHand.fingertip_index(0), -1)
	assert_eq(NormalizedHand.finger_joint_indices(OPVRTypes.FingerId.THUMB), [2, 3, 4, 5])
	assert_eq(NormalizedHand.finger_joint_indices(OPVRTypes.FingerId.INDEX), [6, 7, 8, 9, 10])
	assert_eq(NormalizedHand.finger_joint_indices(OPVRTypes.FingerId.LITTLE), [21, 22, 23, 24, 25])


func test_fingertip_and_validity() -> void:
	var hand := NormalizedHand.new(OPVRTypes.HandId.RIGHT, 1234)
	assert_eq(hand.joints.size(), 26)
	assert_eq(hand.joint_valid.size(), 26)
	assert_false(
		hand.is_fingertip_valid(OPVRTypes.FingerId.INDEX), "untracked hand has no valid tips"
	)
	hand.tracked = true
	assert_false(hand.is_fingertip_valid(OPVRTypes.FingerId.INDEX), "joints still unset")
	hand.set_fingertip(OPVRTypes.FingerId.INDEX, Vector3(0.01, 0.005, -0.05))
	assert_true(hand.is_fingertip_valid(OPVRTypes.FingerId.INDEX))
	assert_false(hand.is_fingertip_valid(OPVRTypes.FingerId.THUMB))
	assert_almost_eq(hand.get_fingertip(OPVRTypes.FingerId.INDEX).x, 0.01, 0.000001)
	assert_almost_eq(hand.get_fingertip(OPVRTypes.FingerId.INDEX).y, 0.005, 0.000001)
	assert_almost_eq(hand.get_fingertip(OPVRTypes.FingerId.INDEX).z, -0.05, 0.000001)
	# Joints of the index chain lie above the tip along the approach direction.
	assert_gt(hand.get_joint(9).y, hand.get_joint(10).y)
	assert_gt(hand.get_joint(6).y, hand.get_joint(7).y)
	assert_true(hand.is_joint_valid(NormalizedHand.JOINT_WRIST))
	assert_true(hand.is_joint_valid(NormalizedHand.JOINT_PALM))
	# Finger direction points down towards the tip.
	var direction: Vector3 = hand.get_finger_direction(OPVRTypes.FingerId.INDEX)
	assert_almost_eq(direction.y, -1.0, 0.0001)


func test_finger_flexion() -> void:
	var hand := NormalizedHand.new(OPVRTypes.HandId.LEFT, 0)
	hand.tracked = true
	# Straight finger chain along -Y.
	var chain: Array = [6, 7, 8, 9, 10]
	for i in range(chain.size()):
		hand.set_joint(chain[i], Vector3(0.0, 0.2 - 0.03 * i, 0.0), true)
	assert_almost_eq(hand.get_finger_flexion_deg(OPVRTypes.FingerId.INDEX), 0.0, 0.01)
	# Bend the distal joint 90 degrees.
	hand.set_joint(9, Vector3(0.0, 0.11, 0.0), true)
	hand.set_joint(10, Vector3(0.0, 0.08, 0.0), true)  # this unbends; build a real 90-degree corner:
	hand.set_joint(8, Vector3(0.0, 0.14, 0.0), true)
	hand.set_joint(9, Vector3(0.0, 0.11, 0.0), true)
	hand.set_joint(10, Vector3(0.0, 0.11, -0.03), true)
	var flexion: float = hand.get_finger_flexion_deg(OPVRTypes.FingerId.INDEX)
	assert_almost_eq(flexion, 90.0, 0.1)
	assert_almost_eq(hand.get_finger_direction(OPVRTypes.FingerId.INDEX).z, -1.0, 0.001)


func test_duplicate_hand_is_deep_copy() -> void:
	var hand := NormalizedHand.new(OPVRTypes.HandId.LEFT, 42)
	hand.tracked = true
	hand.confidence = 0.8
	hand.confidence_available = true
	hand.set_fingertip(OPVRTypes.FingerId.THUMB, Vector3(0.0, 0.0, 0.0))
	var copy: NormalizedHand = hand.duplicate_hand()
	assert_eq(copy.hand_id, OPVRTypes.HandId.LEFT)
	assert_eq(copy.timestamp_us, 42)
	assert_true(copy.tracked)
	assert_almost_eq(copy.confidence, 0.8, 0.0001)
	copy.set_fingertip(OPVRTypes.FingerId.THUMB, Vector3(1.0, 1.0, 1.0))
	assert_almost_eq(
		hand.get_fingertip(OPVRTypes.FingerId.THUMB).x, 0.0, 0.0001, "original must not change"
	)
	hand.tracked = false
	assert_true(copy.tracked, "copy.tracked must not alias original")


func test_hand_frame_accessors() -> void:
	var frame := HandFrame.new()
	frame.timestamp_us = 100
	assert_true(frame.is_empty())
	var left := NormalizedHand.new(OPVRTypes.HandId.LEFT, 100)
	left.tracked = true
	left.set_fingertip(OPVRTypes.FingerId.INDEX, Vector3.ZERO)
	frame.set_hand(left)
	assert_false(frame.is_empty())
	assert_eq(frame.get_hand(OPVRTypes.HandId.LEFT), left)
	assert_not_null(frame.get_tracked_hand(OPVRTypes.HandId.LEFT))
	assert_null(frame.get_tracked_hand(OPVRTypes.HandId.RIGHT))
	assert_eq(frame.get_tracked_hands().size(), 1)
	var right := NormalizedHand.new(OPVRTypes.HandId.RIGHT, 100)
	right.tracked = false
	frame.set_hand(right)
	assert_null(frame.get_tracked_hand(OPVRTypes.HandId.RIGHT))
	assert_eq(frame.hands.size(), 2)
	assert_eq(frame.get_tracked_hands().size(), 1)
	# set_hand replaces an existing hand with the same id.
	var left2 := NormalizedHand.new(OPVRTypes.HandId.LEFT, 200)
	left2.tracked = true
	left2.confidence = 0.5
	frame.set_hand(left2)
	assert_eq(frame.hands.size(), 2)
	assert_eq(frame.get_hand(OPVRTypes.HandId.LEFT).timestamp_us, 200)


func test_midi_frequency_and_key_colors() -> void:
	assert_almost_eq(OPVRTypes.midi_to_hz(69.0), 440.0, 0.0001)
	assert_almost_eq(OPVRTypes.midi_to_hz(81.0), 880.0, 0.0001)
	assert_true(OPVRTypes.is_black_key(61))  # C#4
	assert_false(OPVRTypes.is_black_key(60))  # C4
	assert_true(OPVRTypes.is_black_key(70))  # A#4
	assert_false(OPVRTypes.is_black_key(21))  # A0 white
	var black_count: int = 0
	for midi_note in range(21, 109):
		if OPVRTypes.is_black_key(midi_note):
			black_count += 1
	assert_eq(black_count, 36)
