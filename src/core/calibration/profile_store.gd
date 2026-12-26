class_name ProfileStore
extends RefCounted
## Persists calibration profiles as JSON files under a directory.
## Multiple profiles can be stored; file names are derived from sanitised profile ids.

const DEFAULT_DIR := "user://piano_profiles"
const EXTENSION := ".opvr-piano.json"

var base_dir: String


func _init(p_base_dir: String = DEFAULT_DIR) -> void:
	base_dir = p_base_dir


static func sanitize_id(raw_id: String) -> String:
	var cleaned: String = ""
	for i in range(raw_id.length()):
		var c: String = raw_id.substr(i, 1).to_lower()
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "-" or c == "_":
			cleaned += c
		elif c == " ":
			cleaned += "-"
	return cleaned.strip_edges()


func profile_path(profile_id: String) -> String:
	return "%s/%s%s" % [base_dir, profile_id, EXTENSION]


func _ensure_dir() -> int:
	if DirAccess.dir_exists_absolute(base_dir):
		return OK
	return DirAccess.make_dir_recursive_absolute(base_dir)


func save_profile(profile: PianoProfile) -> int:
	if profile == null:
		return ERR_INVALID_PARAMETER
	var safe_id: String = sanitize_id(profile.id)
	if safe_id.is_empty():
		return ERR_INVALID_PARAMETER
	var errors: PackedStringArray = PianoCalibrationEngine.validate(profile)
	if not errors.is_empty():
		push_warning("Refusing to save invalid piano profile: %s" % "; ".join(errors))
		return ERR_INVALID_DATA
	var err: int = _ensure_dir()
	if err != OK:
		return err
	profile.id = safe_id
	var file := FileAccess.open(profile_path(safe_id), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(profile.to_dict(), "\t"))
	file.close()
	return OK


func load_profile(profile_id: String) -> PianoProfile:
	var safe_id: String = sanitize_id(profile_id)
	if safe_id.is_empty():
		return null
	var path: String = profile_path(safe_id)
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return null
	var profile: PianoProfile = PianoProfile.from_dict(parsed)
	if profile.id.is_empty():
		profile.id = safe_id
	return profile


func list_profile_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	if not DirAccess.dir_exists_absolute(base_dir):
		return ids
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return ids
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(EXTENSION):
			ids.append(entry.substr(0, entry.length() - EXTENSION.length()))
		entry = dir.get_next()
	dir.list_dir_end()
	ids.sort()
	return ids


func delete_profile(profile_id: String) -> int:
	var safe_id: String = sanitize_id(profile_id)
	if safe_id.is_empty():
		return ERR_INVALID_PARAMETER
	var path: String = profile_path(safe_id)
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	return DirAccess.remove_absolute(path)
