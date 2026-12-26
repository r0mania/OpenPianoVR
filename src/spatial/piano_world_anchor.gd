class_name PianoWorldAnchor
extends Node3D
## World-locked anchor for the piano and everything physically attached to it
## (keyboard geometry, falling notes, hit zone, hand visualisations, score indicators).
##
## Rules enforced here:
## - The anchor (and the piano root beneath it) is never parented to a camera/head.
## - Its transform changes only through apply_profile() (calibration), never in
##   response to head movement or distance.
## - All piano-attached visuals are children of the piano root, in piano-local space.
##
## The caller (Main) places this anchor at the origin of the XR reference space
## (STAGE / LOCAL_FLOOR); PianoRoot gets the calibrated keyboard transform relative
## to that origin.

signal calibration_applied(profile_id: String)

var reference_space_mode: String = "LOCAL_FLOOR"

var _piano_root: Node3D = null
var _profile: PianoProfile = null
var _calibration_count: int = 0


func _ready() -> void:
	_assert_not_camera_ancestor()


func _assert_not_camera_ancestor() -> bool:
	var node: Node = self
	while node != null:
		if node is Camera3D:
			push_error("PianoWorldAnchor must never be parented under a camera/head node.")
			return false
		node = node.get_parent()
	return true


func set_reference_space_mode(mode: String) -> void:
	reference_space_mode = mode


func get_reference_space_mode() -> String:
	return reference_space_mode


## World-locked by construction: the anchor never follows the camera.
func is_world_locked() -> bool:
	return true


## Attaches the piano root beneath this anchor. The root keeps its own fixed
## piano-local coordinate system; it must not be used as a camera child.
func attach_piano_root(root: Node3D) -> void:
	if root == null:
		return
	_assert_not_camera_ancestor()
	_piano_root = root
	if _piano_root.get_parent() == null:
		add_child(_piano_root)
	if _profile != null and _piano_root is Node3D:
		(_piano_root as Node3D).transform = PianoCalibrationEngine.keyboard_transform(_profile)


func get_piano_root() -> Node3D:
	return _piano_root


## Applies a calibration profile. This is the ONLY place the piano transform changes.
func apply_profile(profile: PianoProfile) -> void:
	_profile = profile
	if _piano_root != null and profile != null:
		_piano_root.transform = PianoCalibrationEngine.keyboard_transform(profile)
		_calibration_count += 1
		calibration_applied.emit(profile.id)
	else:
		calibration_applied.emit("")


func get_profile() -> PianoProfile:
	return _profile


func get_calibration_count() -> int:
	return _calibration_count


## Piano-local point -> world point, through the stable anchor transform.
func piano_to_world(local_point: Vector3) -> Vector3:
	if _piano_root == null:
		return local_point
	return _piano_root.global_transform * local_point


## World point -> piano-local point, through the stable anchor transform.
func world_to_piano(world_point: Vector3) -> Vector3:
	if _piano_root == null:
		return world_point
	return _piano_root.global_transform.affine_inverse() * world_point
