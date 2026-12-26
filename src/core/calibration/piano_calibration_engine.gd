class_name PianoCalibrationEngine
extends RefCounted
## Geometry engine for calibrated physical and virtual keyboards.
##
## Pure deterministic math: no scene-tree or vendor dependencies, fully unit-testable.
## Supports any keyboard range whose lowest and highest notes are white keys, from
## 25-key controllers up to 88-key pianos, plus custom key dimensions.

const MIN_MIDI := 21  # A0, lowest note of a standard 88-key piano
const MAX_MIDI := 108  # C8, highest note of a standard 88-key piano
const MIN_KEYS := 1
const MAX_KEYS := 88
const SCHEMA_VERSION := PianoProfile.SCHEMA_VERSION

const WHITE_PITCH_CLASSES: Array[int] = [0, 2, 4, 5, 7, 9, 11]
const BLACK_OFFSET_INDEX := {1: 0, 3: 1, 6: 2, 8: 3, 10: 4}
const EPSILON := 0.000001


## Returns an empty array when the profile is valid, otherwise human-readable errors.
static func validate(profile: PianoProfile) -> PackedStringArray:
	var errors := PackedStringArray()
	if profile == null:
		errors.append("Profile is null.")
		return errors
	if profile.schema_version != SCHEMA_VERSION:
		errors.append(
			(
				"Unsupported profile schema_version %d (expected %d)."
				% [profile.schema_version, SCHEMA_VERSION]
			)
		)
	if profile.low_midi < 0 or profile.low_midi > 127:
		errors.append("low_midi must be within 0..127 (got %d)." % profile.low_midi)
	if profile.high_midi < 0 or profile.high_midi > 127:
		errors.append("high_midi must be within 0..127 (got %d)." % profile.high_midi)
	if profile.low_midi > profile.high_midi:
		errors.append(
			(
				"low_midi (%d) must not be greater than high_midi (%d)."
				% [profile.low_midi, profile.high_midi]
			)
		)
		return errors
	var count: int = profile.key_count()
	if count < MIN_KEYS or count > MAX_KEYS:
		errors.append(
			"Keyboard must have between %d and %d keys (got %d)." % [MIN_KEYS, MAX_KEYS, count]
		)
	if profile.low_midi < MIN_MIDI or profile.high_midi > MAX_MIDI:
		errors.append(
			(
				"Keyboard range must stay within a standard 88-key piano (MIDI %d..%d)."
				% [MIN_MIDI, MAX_MIDI]
			)
		)
	if not OPVRTypes.is_white_key(profile.low_midi):
		errors.append("lowest note (MIDI %d) must be a white key." % profile.low_midi)
	if not OPVRTypes.is_white_key(profile.high_midi):
		errors.append("highest note (MIDI %d) must be a white key." % profile.high_midi)
	if profile.white_key_width_m <= 0.0:
		errors.append("white_key_width_m must be positive.")
	if profile.white_key_depth_m <= 0.0:
		errors.append("white_key_depth_m must be positive.")
	if profile.black_key_width_m <= 0.0:
		errors.append("black_key_width_m must be positive.")
	if profile.black_key_depth_m <= 0.0:
		errors.append("black_key_depth_m must be positive.")
	if profile.black_key_width_m >= profile.white_key_width_m:
		errors.append("black_key_width_m must be smaller than white_key_width_m.")
	if profile.black_key_depth_m >= profile.white_key_depth_m:
		errors.append("black_key_depth_m must be smaller than white_key_depth_m.")
	if profile.black_key_height_m < 0.0:
		errors.append("black_key_height_m must not be negative.")
	if profile.black_key_offsets.size() != 5:
		errors.append("black_key_offsets must contain exactly 5 values (C#, D#, F#, G#, A#).")
	else:
		for i in range(profile.black_key_offsets.size()):
			var value: float = profile.black_key_offsets[i]
			if is_nan(value) or is_inf(value) or value < -0.5 or value > 0.5:
				errors.append("black_key_offsets[%d] must be within -0.5..0.5." % i)
	return errors


static func is_valid(profile: PianoProfile) -> bool:
	return validate(profile).is_empty()


static func count_white_keys(low_midi: int, high_midi: int) -> int:
	var count: int = 0
	for midi_note in range(low_midi, high_midi + 1):
		if OPVRTypes.is_white_key(midi_note):
			count += 1
	return count


static func count_black_keys(low_midi: int, high_midi: int) -> int:
	var count: int = 0
	for midi_note in range(low_midi, high_midi + 1):
		if OPVRTypes.is_black_key(midi_note):
			count += 1
	return count


static func total_width_m(profile: PianoProfile) -> float:
	return float(count_white_keys(profile.low_midi, profile.high_midi)) * profile.white_key_width_m


## Builds the full key layout in ascending MIDI order (left to right).
## Returns an empty array if the profile is invalid.
static func build_layout(profile: PianoProfile) -> Array[KeyGeometry]:
	var layout: Array[KeyGeometry] = []
	if not is_valid(profile):
		return layout
	var white_count: int = count_white_keys(profile.low_midi, profile.high_midi)
	var total_width: float = float(white_count) * profile.white_key_width_m
	var x_origin: float = -total_width * 0.5
	var white_width: float = profile.white_key_width_m
	var white_depth: float = profile.white_key_depth_m
	var black_width: float = profile.black_key_width_m
	var black_depth: float = profile.black_key_depth_m
	var black_height: float = profile.black_key_height_m
	var half_black: float = black_width * 0.5

	var white_cursor: int = 0
	var order: int = 0
	for midi_note in range(profile.low_midi, profile.high_midi + 1):
		var key := KeyGeometry.new()
		key.midi_note = midi_note
		key.order_index = order
		order += 1
		if OPVRTypes.is_white_key(midi_note):
			key.is_black = false
			key.white_index = white_cursor
			key.x_min = x_origin + float(white_cursor) * white_width
			key.x_max = key.x_min + white_width
			key.z_min = -white_depth
			key.z_max = 0.0
			key.top_y = 0.0
			white_cursor += 1
		else:
			# The next white key index equals the boundary position: boundary_x is the
			# line between white key (white_cursor - 1) and white key (white_cursor).
			key.is_black = true
			key.white_index = white_cursor - 1
			var boundary_x: float = x_origin + float(white_cursor) * white_width
			var pitch_class: int = posmod(midi_note, 12)
			var offset_index: int = int(BLACK_OFFSET_INDEX.get(pitch_class, 0))
			var offset_fraction: float = profile.black_key_offsets[offset_index]
			var center_x: float = boundary_x + offset_fraction * white_width
			# Keep the black key inside the span of its two neighbouring white keys.
			var min_center: float = boundary_x - white_width + half_black
			var max_center: float = boundary_x + white_width - half_black
			center_x = clampf(center_x, min_center, max_center)
			key.x_min = center_x - half_black
			key.x_max = center_x + half_black
			key.z_min = -white_depth
			key.z_max = -white_depth + black_depth
			key.top_y = black_height
		layout.append(key)
	return layout


## Returns the key under a piano-local XZ point, or null if outside the keyboard.
## Black keys take priority within their footprint (they physically sit above the
## white keys); the exposed front part of the white keys is always reachable.
static func find_key_at(layout: Array[KeyGeometry], x: float, z: float) -> KeyGeometry:
	if layout.is_empty():
		return null
	var white_depth: float = _white_depth_of(layout)
	if z < -white_depth - EPSILON or z > EPSILON:
		return null
	for key in layout:
		if key.is_black and key.contains_xz(x, z):
			return key
	for key in layout:
		if not key.is_black and key.contains_x(x):
			return key
	return null


static func _white_depth_of(layout: Array[KeyGeometry]) -> float:
	var max_depth: float = 0.0
	for key in layout:
		if not key.is_black:
			max_depth = maxf(max_depth, -key.z_min)
	return max_depth


static func find_key_by_midi(layout: Array[KeyGeometry], midi_note: int) -> KeyGeometry:
	for key in layout:
		if key.midi_note == midi_note:
			return key
	return null


static func key_index_by_midi(layout: Array[KeyGeometry], midi_note: int) -> int:
	for i in range(layout.size()):
		if layout[i].midi_note == midi_note:
			return i
	return -1


## Transform of the keyboard root from piano-local space into the world-locked
## reference space. Never parent this to a camera or head node.
static func keyboard_transform(profile: PianoProfile) -> Transform3D:
	var euler_rad := Vector3(
		deg_to_rad(profile.anchor_rotation_deg.x),
		deg_to_rad(profile.anchor_rotation_deg.y),
		deg_to_rad(profile.anchor_rotation_deg.z)
	)
	var basis := Basis.from_euler(euler_rad, EULER_ORDER_YXZ)
	return Transform3D(basis, profile.anchor_position_m)


static func local_to_world(profile: PianoProfile, local_point: Vector3) -> Vector3:
	return keyboard_transform(profile) * local_point


static func world_to_local(profile: PianoProfile, world_point: Vector3) -> Vector3:
	return keyboard_transform(profile).affine_inverse() * world_point


## Clamps a piano-local point's XZ onto the keyboard bounds; useful for calibration UI.
static func clamp_to_keyboard(profile: PianoProfile, local_x: float, local_z: float) -> Vector2:
	var width: float = total_width_m(profile)
	var clamped_x: float = clampf(local_x, -width * 0.5, width * 0.5)
	var clamped_z: float = clampf(local_z, -profile.white_key_depth_m, 0.0)
	return Vector2(clamped_x, clamped_z)
