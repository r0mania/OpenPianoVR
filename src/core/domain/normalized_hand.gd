class_name NormalizedHand
extends RefCounted
## Provider-independent hand pose used by all tracking providers and recognition engines.
##
## Joint layout mirrors OpenXR `XR_EXT_hand_tracking` (XR_HAND_JOINT_COUNT_EXT = 26):
##   0 PALM, 1 WRIST,
##   2..5   THUMB  (metacarpal, proximal, distal, tip),
##   6..10  INDEX  (metacarpal, proximal, intermediate, distal, tip),
##   11..15 MIDDLE, 16..20 RING, 21..25 LITTLE (same five-joint layout as INDEX).
##
## Providers must convert their native joint space into OpenPianoVR's recognition space
## (piano-local metres) before handing frames to recognition engines. Gameplay and
## recognition code never inspects vendor-specific data.

const JOINT_COUNT := 26
const JOINT_PALM := 0
const JOINT_WRIST := 1
const JOINT_INDEX_METACARPAL := 6
const JOINT_LITTLE_METACARPAL := 21
const FINGER_COUNT := 5

const FINGER_JOINTS := {
	1: [2, 3, 4, 5],
	2: [6, 7, 8, 9, 10],
	3: [11, 12, 13, 14, 15],
	4: [16, 17, 18, 19, 20],
	5: [21, 22, 23, 24, 25],
}

var hand_id: int = OPVRTypes.HandId.UNKNOWN
var timestamp_us: int = 0
## False means the provider currently has no valid tracking for this hand.
var tracked: bool = false
## Normalised 0..1 confidence. Only meaningful when confidence_available is true.
var confidence: float = 0.0
var confidence_available: bool = false
## Joint positions in metres, in the coordinate space named by space_id.
var joints: PackedVector3Array = PackedVector3Array()
var joint_valid: PackedByteArray = PackedByteArray()
var space_id: String = "piano_local"


func _init(p_hand_id: int = OPVRTypes.HandId.UNKNOWN, p_timestamp_us: int = 0) -> void:
	hand_id = p_hand_id
	timestamp_us = p_timestamp_us
	_ensure_arrays()


func _ensure_arrays() -> void:
	if joints.size() != JOINT_COUNT:
		joints.resize(JOINT_COUNT)
	if joint_valid.size() != JOINT_COUNT:
		joint_valid.resize(JOINT_COUNT)


static func fingertip_index(finger_id: int) -> int:
	var chain: Array = FINGER_JOINTS.get(finger_id, [])
	if chain.is_empty():
		return -1
	return chain[chain.size() - 1]


static func finger_joint_indices(finger_id: int) -> Array:
	return FINGER_JOINTS.get(finger_id, []).duplicate()


func is_joint_valid(joint_index: int) -> bool:
	if joint_index < 0 or joint_index >= JOINT_COUNT:
		return false
	return joint_valid[joint_index] != 0


func set_joint(joint_index: int, position: Vector3, valid: bool = true) -> void:
	if joint_index < 0 or joint_index >= JOINT_COUNT:
		return
	_ensure_arrays()
	joints[joint_index] = position
	joint_valid[joint_index] = 1 if valid else 0


func get_joint(joint_index: int) -> Vector3:
	if joint_index < 0 or joint_index >= JOINT_COUNT:
		return Vector3.ZERO
	return joints[joint_index]


func is_fingertip_valid(finger_id: int) -> bool:
	var tip: int = fingertip_index(finger_id)
	if tip < 0 or not tracked:
		return false
	return is_joint_valid(tip)


func get_fingertip(finger_id: int) -> Vector3:
	var tip: int = fingertip_index(finger_id)
	if tip < 0:
		return Vector3.ZERO
	return joints[tip]


## Convenience helper for tests and simulators: places a fingertip and synthesises
## plausible proximal joints behind it along -Y (hand above the keys). Real providers
## populate all 26 joints from OpenXR.
func set_fingertip(finger_id: int, tip_pos: Vector3, approach_dir: Vector3 = Vector3.UP) -> void:
	var chain: Array = FINGER_JOINTS.get(finger_id, [])
	if chain.is_empty():
		return
	_ensure_arrays()
	var n: int = chain.size()
	var direction: Vector3 = approach_dir.normalized()
	if direction.length_squared() < 0.5:
		direction = Vector3.UP
	# Segment lengths for a plausible adult finger (metres). The last entry is the
	# distal segment; earlier joints are spaced along the approach direction.
	var segment_lengths: Array[float] = [0.045, 0.040, 0.030, 0.022]
	for i in range(n):
		var joint_index: int = chain[i]
		var distance_from_tip: float = 0.0
		for k in range(i + 1, n):
			var seg_idx: int = k - (n - segment_lengths.size())
			if seg_idx < 0:
				seg_idx = 0
			distance_from_tip += segment_lengths[seg_idx]
		joints[joint_index] = tip_pos + direction * distance_from_tip
		joint_valid[joint_index] = 1
	if not is_joint_valid(JOINT_WRIST):
		set_joint(JOINT_WRIST, tip_pos + direction * 0.15, true)
	if not is_joint_valid(JOINT_PALM):
		set_joint(JOINT_PALM, tip_pos + direction * 0.10, true)


## Unit vector pointing from the penultimate joint to the fingertip (finger axis).
func get_finger_direction(finger_id: int) -> Vector3:
	var chain: Array = FINGER_JOINTS.get(finger_id, [])
	if chain.size() < 2:
		return Vector3.DOWN
	var tip_index: int = chain[chain.size() - 1]
	var prev_index: int = chain[chain.size() - 2]
	if not is_joint_valid(tip_index) or not is_joint_valid(prev_index):
		return Vector3.DOWN
	var delta: Vector3 = joints[tip_index] - joints[prev_index]
	if delta.length_squared() < 1e-10:
		return Vector3.DOWN
	return delta.normalized()


## Total bend across the finger chain in degrees (0 = straight finger).
func get_finger_flexion_deg(finger_id: int) -> float:
	var chain: Array = FINGER_JOINTS.get(finger_id, [])
	if chain.size() < 3:
		return 0.0
	for joint_index in chain:
		if not is_joint_valid(joint_index):
			return 0.0
	var total: float = 0.0
	for i in range(1, chain.size() - 1):
		var a: Vector3 = joints[chain[i]] - joints[chain[i - 1]]
		var b: Vector3 = joints[chain[i + 1]] - joints[chain[i]]
		if a.length_squared() < 1e-10 or b.length_squared() < 1e-10:
			continue
		var cos_angle: float = clampf(a.normalized().dot(b.normalized()), -1.0, 1.0)
		total += rad_to_deg(acos(cos_angle))
	return total


func get_fingertips() -> Dictionary:
	var result: Dictionary = {}
	for finger_id in range(1, FINGER_COUNT + 1):
		if is_fingertip_valid(finger_id):
			result[finger_id] = get_fingertip(finger_id)
	return result


func duplicate_hand() -> NormalizedHand:
	var copy := NormalizedHand.new(hand_id, timestamp_us)
	copy.tracked = tracked
	copy.confidence = confidence
	copy.confidence_available = confidence_available
	copy.space_id = space_id
	copy.joints = joints.duplicate()
	copy.joint_valid = joint_valid.duplicate()
	return copy
