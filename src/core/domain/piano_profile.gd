class_name PianoProfile
extends Resource
## Saved calibration profile for a physical or virtual keyboard.
## Everything needed to reconstruct the keyboard geometry is stored here so profiles
## are portable, versioned and independent from any headset vendor.

const SCHEMA_VERSION := 1
const DEFAULT_BLACK_KEY_OFFSETS: Array[float] = [-0.10, 0.10, -0.13, 0.0, 0.13]

@export var schema_version: int = SCHEMA_VERSION
@export var id: String = ""
@export var display_name: String = "Standard 88-key piano"
@export var low_midi: int = 21
@export var high_midi: int = 108

## Keyboard physical dimensions in metres (defaults follow a standard acoustic piano).
@export var white_key_width_m: float = 0.0235
@export var white_key_depth_m: float = 0.150
@export var black_key_width_m: float = 0.0137
@export var black_key_depth_m: float = 0.095
@export var black_key_height_m: float = 0.012

## Lateral offset of each black key as a fraction of white-key width, applied to the
## boundary between its neighbouring white keys. Order: C#, D#, F#, G#, A#.
@export var black_key_offsets: Array[float] = [-0.10, 0.10, -0.13, 0.0, 0.13]

## Placement of the keyboard origin relative to the world-locked reference space
## (e.g. STAGE/LOCAL_FLOOR floor origin). Origin = centre of keyboard, top surface of
## white keys at their front edge.
@export var anchor_position_m: Vector3 = Vector3(0.0, 0.78, -0.50)
@export var anchor_rotation_deg: Vector3 = Vector3.ZERO


func key_count() -> int:
	return high_midi - low_midi + 1


func duplicate_profile() -> PianoProfile:
	var copy := PianoProfile.new()
	copy.schema_version = schema_version
	copy.id = id
	copy.display_name = display_name
	copy.low_midi = low_midi
	copy.high_midi = high_midi
	copy.white_key_width_m = white_key_width_m
	copy.white_key_depth_m = white_key_depth_m
	copy.black_key_width_m = black_key_width_m
	copy.black_key_depth_m = black_key_depth_m
	copy.black_key_height_m = black_key_height_m
	copy.black_key_offsets = black_key_offsets.duplicate()
	copy.anchor_position_m = anchor_position_m
	copy.anchor_rotation_deg = anchor_rotation_deg
	return copy


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"id": id,
		"display_name": display_name,
		"low_midi": low_midi,
		"high_midi": high_midi,
		"white_key_width_m": white_key_width_m,
		"white_key_depth_m": white_key_depth_m,
		"black_key_width_m": black_key_width_m,
		"black_key_depth_m": black_key_depth_m,
		"black_key_height_m": black_key_height_m,
		"black_key_offsets": black_key_offsets.duplicate(),
		"anchor_position_m": [anchor_position_m.x, anchor_position_m.y, anchor_position_m.z],
		"anchor_rotation_deg":
		[anchor_rotation_deg.x, anchor_rotation_deg.y, anchor_rotation_deg.z],
	}


## Rebuilds a profile from an untyped dictionary (JSON-safe). Missing fields keep
## their defaults; unknown fields are ignored for forward compatibility.
static func from_dict(data: Dictionary) -> PianoProfile:
	var profile := PianoProfile.new()
	if data.has("schema_version"):
		profile.schema_version = int(data["schema_version"])
	if data.has("id"):
		profile.id = str(data["id"])
	if data.has("display_name"):
		profile.display_name = str(data["display_name"])
	if data.has("low_midi"):
		profile.low_midi = int(data["low_midi"])
	if data.has("high_midi"):
		profile.high_midi = int(data["high_midi"])
	if data.has("white_key_width_m"):
		profile.white_key_width_m = float(data["white_key_width_m"])
	if data.has("white_key_depth_m"):
		profile.white_key_depth_m = float(data["white_key_depth_m"])
	if data.has("black_key_width_m"):
		profile.black_key_width_m = float(data["black_key_width_m"])
	if data.has("black_key_depth_m"):
		profile.black_key_depth_m = float(data["black_key_depth_m"])
	if data.has("black_key_height_m"):
		profile.black_key_height_m = float(data["black_key_height_m"])
	if data.has("black_key_offsets"):
		var raw_offsets: Array = data["black_key_offsets"]
		var parsed: Array[float] = []
		for value in raw_offsets:
			parsed.append(float(value))
		profile.black_key_offsets = parsed
	if data.has("anchor_position_m"):
		profile.anchor_position_m = _vec3_from_json(
			data["anchor_position_m"], profile.anchor_position_m
		)
	if data.has("anchor_rotation_deg"):
		profile.anchor_rotation_deg = _vec3_from_json(
			data["anchor_rotation_deg"], profile.anchor_rotation_deg
		)
	return profile


static func _vec3_from_json(value: Variant, fallback: Vector3) -> Vector3:
	if value is Array and value.size() == 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback


## Builds a profile for a keyboard range (e.g. 61-key C2..C7 = 36..96).
static func for_range(p_name: String, p_low_midi: int, p_high_midi: int) -> PianoProfile:
	var profile := PianoProfile.new()
	profile.id = p_name.to_lower().replace(" ", "-")
	profile.display_name = p_name
	profile.low_midi = p_low_midi
	profile.high_midi = p_high_midi
	return profile
