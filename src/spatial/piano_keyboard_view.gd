class_name PianoKeyboardView
extends Node3D
## Procedural 3D keyboard built from a PianoProfile layout. Lives under PianoRoot
## (world-locked). Geometry positions come straight from PianoCalibrationEngine;
## only a sub-millimetre visual gap is applied to white key meshes so key
## separations read clearly, while hit-testing keeps using the exact layout.

const COLOR_WHITE := Color(0.95, 0.94, 0.90)
const COLOR_BLACK := Color(0.035, 0.04, 0.055)
const COLOR_FRAME := Color(0.075, 0.085, 0.11)
const COLOR_FALLBOARD := Color(0.045, 0.05, 0.065)
const COLOR_ACTIVE_BY_HAND := {
	0: Color(0.25, 0.9, 0.85),
	1: Color(0.25, 0.55, 1.0),  # left hand
	2: Color(1.0, 0.62, 0.22),  # right hand
}
const WHITE_VISUAL_GAP_M := 0.0008
const BLACK_VISUAL_GAP_M := 0.0004
const DEFAULT_HIGHLIGHT_COLOR := Color(0.25, 0.9, 0.85)

var _profile: PianoProfile = null
var _layout: Array[KeyGeometry] = []
var _key_nodes: Dictionary = {}
var _key_geometry: Dictionary = {}
var _white_material: StandardMaterial3D
var _black_material: StandardMaterial3D
var _frame_material: StandardMaterial3D
var _active_material_cache: Dictionary = {}
var _highlights: Dictionary = {}


func build(profile: PianoProfile, layout: Array[KeyGeometry]) -> void:
	_clear()
	_profile = profile
	_layout = layout
	_ensure_materials()
	if profile == null or layout.is_empty():
		return
	# Keyboard bed (frame) and back fallboard are decorative, world-locked with keys.
	var total_width: float = PianoCalibrationEngine.total_width_m(profile)
	var white_depth: float = profile.white_key_depth_m
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(total_width + 0.05, 0.05, white_depth + 0.06)
	var frame_instance := MeshInstance3D.new()
	frame_instance.name = "KeyboardFrame"
	frame_instance.mesh = frame_mesh
	frame_instance.material_override = _frame_material
	frame_instance.position = Vector3(0.0, -0.03 - 0.025, -white_depth * 0.5 + 0.03)
	frame_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(frame_instance)
	var fallboard_mesh := BoxMesh.new()
	fallboard_mesh.size = Vector3(total_width + 0.05, 0.14, 0.03)
	var fallboard := MeshInstance3D.new()
	fallboard.name = "Fallboard"
	fallboard.mesh = fallboard_mesh
	fallboard.material_override = _frame_material
	fallboard.position = Vector3(0.0, 0.07, -white_depth - 0.015)
	fallboard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fallboard)

	for key in layout:
		var node := MeshInstance3D.new()
		node.name = "Key_%d" % key.midi_note
		var box := BoxMesh.new()
		if key.is_black:
			var height: float = key.top_y + 0.012
			box.size = Vector3(maxf(0.001, key.width() - BLACK_VISUAL_GAP_M), height, key.depth())
			node.position = Vector3(key.center_x(), key.top_y - height * 0.5, key.center_z())
			node.material_override = _black_material
			node.set_meta("base_material", _black_material)
		else:
			var thickness: float = 0.03
			box.size = Vector3(
				maxf(0.001, key.width() - WHITE_VISUAL_GAP_M), thickness, key.depth()
			)
			node.position = Vector3(key.center_x(), -thickness * 0.5, key.center_z())
			node.material_override = _white_material
			node.set_meta("base_material", _white_material)
		node.mesh = box
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_key_nodes[key.midi_note] = node
		_key_geometry[key.midi_note] = key
	_highlights.clear()


func _clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_key_nodes.clear()
	_key_geometry.clear()
	_highlights.clear()


func _ensure_materials() -> void:
	if _white_material != null:
		return
	_white_material = StandardMaterial3D.new()
	_white_material.albedo_color = COLOR_WHITE
	_white_material.roughness = 0.38
	_white_material.metallic = 0.0
	_black_material = StandardMaterial3D.new()
	_black_material.albedo_color = COLOR_BLACK
	_black_material.roughness = 0.3
	_black_material.metallic = 0.0
	_frame_material = StandardMaterial3D.new()
	_frame_material.albedo_color = COLOR_FRAME
	_frame_material.roughness = 0.6


func _active_material_for(color: Color) -> StandardMaterial3D:
	var cache_key: String = color.to_html(false)
	if not _active_material_cache.has(cache_key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.25
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.4
		_active_material_cache[cache_key] = material
	return _active_material_cache[cache_key]


func get_key_count() -> int:
	return _key_nodes.size()


func get_key_node(midi_note: int) -> MeshInstance3D:
	return _key_nodes.get(midi_note, null)


func get_key_geometry(midi_note: int) -> KeyGeometry:
	return _key_geometry.get(midi_note, null)


func get_profile() -> PianoProfile:
	return _profile


func is_highlighted(midi_note: int) -> bool:
	return _highlights.has(midi_note)


func set_highlight(midi_note: int, color: Color = DEFAULT_HIGHLIGHT_COLOR) -> void:
	if not _key_nodes.has(midi_note):
		return
	_highlights[midi_note] = color
	(_key_nodes[midi_note] as MeshInstance3D).material_override = _active_material_for(color)


func clear_highlight(midi_note: int) -> void:
	if not _key_nodes.has(midi_note):
		return
	_highlights.erase(midi_note)
	var node: MeshInstance3D = _key_nodes[midi_note]
	node.material_override = node.get_meta("base_material")


func clear_highlights() -> void:
	for midi_note in _highlights.keys():
		clear_highlight(int(midi_note))
	_highlights.clear()


## Reconciles highlights with a dictionary of { midi_note: Color }.
func apply_highlights(active: Dictionary) -> void:
	for midi_note in _highlights.keys():
		if not active.has(midi_note):
			clear_highlight(int(midi_note))
	for midi_note in active.keys():
		set_highlight(int(midi_note), active[midi_note])


func get_highlighted_notes() -> Array[int]:
	var notes: Array[int] = []
	for midi_note in _highlights.keys():
		notes.append(int(midi_note))
	notes.sort()
	return notes
