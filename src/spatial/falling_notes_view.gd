class_name FallingNotesView
extends Node3D
## World-locked falling-note cascade living under PianoRoot (piano-local space).
##
## Each note is a box aligned with its calibrated key:
## - X: key centre, width proportional to key width.
## - Z: white notes hover over the exposed front of white keys; black notes sit
##   directly above the black-key footprint.
## - Y: the bottom edge reaches hit_line_y exactly at note.start_us and falls at a
##   constant speed = fall_height_m / approach_time.
## The cascade never follows the camera; alignment is recomputed only from the
## musical clock and the calibrated key layout.

const COLOR_BY_HAND := {
	0: Color(0.25, 0.9, 0.85),
	1: Color(0.25, 0.55, 1.0),
	2: Color(1.0, 0.62, 0.22),
}
const WHITE_NOTE_Z := -0.055

var approach_time_us: int = 2500000
var fall_height_m: float = 0.55
var hit_line_y: float = 0.035
var note_depth_m: float = 0.012
var note_width_ratio: float = 0.84
var black_note_width_ratio: float = 0.96
var min_note_length_m: float = 0.035
var max_note_length_m: float = 0.45
var post_release_grace_us: int = 120000
var spawn_prepare_us: int = 50000

var _layout: Array[KeyGeometry] = []
var _timeline: MusicalTimeline = null
var _entries: Array[Dictionary] = []
var _material_cache: Dictionary = {}
var _unit_box: BoxMesh = null
var _skipped_note_count: int = 0


func set_timeline(timeline: MusicalTimeline, layout: Array[KeyGeometry]) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_entries.clear()
	_timeline = timeline
	_layout = layout
	_skipped_note_count = 0
	if timeline == null or layout.is_empty():
		return
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var speed_mps: float = (
		fall_height_m / (float(approach_time_us) / float(OPVRTypes.US_PER_SECOND))
	)
	for note in timeline.notes:
		var key: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(_layout, note.midi_note)
		if key == null:
			_skipped_note_count += 1
			continue
		var node := MeshInstance3D.new()
		node.name = "Note_%d" % note.id
		node.mesh = _unit_box
		node.material_override = _material_for_hand(note.hand_id)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		var width: float = (
			key.width() * (black_note_width_ratio if key.is_black else note_width_ratio)
		)
		var length_m: float = clampf(
			float(note.duration_us) / float(OPVRTypes.US_PER_SECOND) * speed_mps,
			min_note_length_m,
			max_note_length_m
		)
		var z: float = key.center_z() if key.is_black else WHITE_NOTE_Z
		var entry: Dictionary = {
			"note": note,
			"node": node,
			"x": key.center_x(),
			"z": z,
			"width": width,
			"length": length_m,
			"speed_mps": speed_mps,
			"is_black": key.is_black,
		}
		_entries.append(entry)
		node.scale = Vector3(width, length_m, note_depth_m)
		node.position = Vector3(key.center_x(), hit_line_y + length_m * 0.5, z)


func _material_for_hand(hand_id: int) -> StandardMaterial3D:
	var color: Color = COLOR_BY_HAND.get(hand_id, COLOR_BY_HAND[0])
	var cache_key: String = color.to_html(false)
	if not _material_cache.has(cache_key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material_cache[cache_key] = material
	return _material_cache[cache_key]


func get_entry_count() -> int:
	return _entries.size()


func get_skipped_note_count() -> int:
	return _skipped_note_count


func get_note_node(note_id: int) -> MeshInstance3D:
	for entry in _entries:
		if (entry["note"] as ScoreNote).id == note_id:
			return entry["node"]
	return null


## The Y coordinate of a note's bottom edge at time `now_us` (piano-local metres).
func bottom_y_for_entry(entry: Dictionary, now_us: int) -> float:
	var note: ScoreNote = entry["note"]
	return (
		hit_line_y
		+ float(note.start_us - now_us) / float(OPVRTypes.US_PER_SECOND) * float(entry["speed_mps"])
	)


## Updates every note's transform/visibility for the current musical time.
func update_time(now_us: int) -> void:
	for entry in _entries:
		var note: ScoreNote = entry["note"]
		var node: MeshInstance3D = entry["node"]
		var spawn_us: int = note.start_us - approach_time_us - spawn_prepare_us
		var hide_us: int = note.end_us() + post_release_grace_us
		if now_us < spawn_us or now_us > hide_us:
			node.visible = false
			continue
		node.visible = true
		var bottom_y: float = bottom_y_for_entry(entry, now_us)
		node.position = Vector3(
			float(entry["x"]), bottom_y + float(entry["length"]) * 0.5, float(entry["z"])
		)


func get_visible_note_count(now_us: int) -> int:
	var count: int = 0
	for entry in _entries:
		var note: ScoreNote = entry["note"]
		var spawn_us: int = note.start_us - approach_time_us - spawn_prepare_us
		var hide_us: int = note.end_us() + post_release_grace_us
		if now_us >= spawn_us and now_us <= hide_us:
			count += 1
	return count
