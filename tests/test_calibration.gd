extends TestCase
## Tests for PianoProfile, PianoCalibrationEngine and ProfileStore.


func _layout_for(low: int, high: int) -> Array[KeyGeometry]:
	return PianoCalibrationEngine.build_layout(
		PianoProfile.for_range("range-%d-%d" % [low, high], low, high)
	)


func test_default_88_key_profile_is_valid() -> void:
	var profile := PianoProfile.new()
	assert_eq(PianoCalibrationEngine.validate(profile).size(), 0, "default profile must validate")
	assert_eq(profile.key_count(), 88)
	assert_eq(PianoCalibrationEngine.count_white_keys(21, 108), 52)
	assert_eq(PianoCalibrationEngine.count_black_keys(21, 108), 36)
	assert_almost_eq(PianoCalibrationEngine.total_width_m(profile), 52 * 0.0235, 0.000001)


func test_supported_keyboard_sizes() -> void:
	var cases: Array = [
		[48, 72, 25, 15, 10],  # 25-key C3..C6
		[36, 84, 49, 29, 20],  # 49-key C2..C6
		[36, 96, 61, 36, 25],  # 61-key C2..C7
		[28, 103, 76, 45, 31],  # 76-key E1..G7
		[21, 108, 88, 52, 36],  # 88-key A0..C8
	]
	for item in cases:
		var low: int = item[0]
		var high: int = item[1]
		var profile := PianoProfile.for_range("kb-%d" % item[2], low, high)
		assert_eq(
			PianoCalibrationEngine.validate(profile).size(),
			0,
			"profile for %d keys must validate" % item[2]
		)
		assert_eq(profile.key_count(), item[2])
		var layout := PianoCalibrationEngine.build_layout(profile)
		assert_eq(layout.size(), item[2], "layout must contain every key")
		var whites: int = 0
		var blacks: int = 0
		for key in layout:
			if key.is_black:
				blacks += 1
			else:
				whites += 1
		assert_eq(whites, item[3], "white key count for %d-key" % item[2])
		assert_eq(blacks, item[4], "black key count for %d-key" % item[2])
		assert_eq(whites + blacks, layout.size())


func test_layout_is_ordered_and_contiguous() -> void:
	var profile := PianoProfile.new()
	var layout := PianoCalibrationEngine.build_layout(profile)
	assert_eq(layout.size(), 88)
	var total_width: float = PianoCalibrationEngine.total_width_m(profile)
	var white_width: float = profile.white_key_width_m
	var previous_midi: int = -1
	var white_index: int = 0
	for key in layout:
		assert_gt(float(key.midi_note), float(previous_midi), "layout must ascend in pitch")
		previous_midi = key.midi_note
		if not key.is_black:
			assert_eq(key.white_index, white_index)
			assert_almost_eq(key.x_min, -total_width * 0.5 + white_index * white_width, 0.000001)
			assert_almost_eq(key.x_max, key.x_min + white_width, 0.000001)
			assert_almost_eq(key.z_min, -profile.white_key_depth_m, 0.000001)
			assert_almost_eq(key.z_max, 0.0, 0.000001)
			assert_almost_eq(key.top_y, 0.0, 0.000001)
			white_index += 1
	assert_eq(white_index, 52)
	# White keys must be contiguous left to right.
	for i in range(1, layout.size()):
		if not layout[i].is_black and not layout[i - 1].is_black:
			assert_almost_eq(
				layout[i].x_min, layout[i - 1].x_max, 0.000001, "adjacent white keys must touch"
			)


func test_black_key_geometry() -> void:
	var profile := PianoProfile.new()
	var layout := PianoCalibrationEngine.build_layout(profile)
	var cs4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 61)  # C#4
	assert_not_null(cs4)
	assert_true(cs4.is_black)
	assert_eq(cs4.white_index, 23, "C#4 sits between white keys 23 (C4) and 24 (D4)")
	assert_almost_eq(cs4.top_y, 0.012, 0.000001)
	assert_almost_eq(cs4.z_min, -0.150, 0.000001)
	assert_almost_eq(cs4.z_max, -0.150 + 0.095, 0.000001)
	assert_almost_eq(cs4.width(), 0.0137, 0.000001)
	var c4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 60)
	var boundary_x: float = c4.x_max
	assert_almost_eq(cs4.center_x(), boundary_x - 0.10 * profile.white_key_width_m, 0.000001)
	# D#4 is offset right of the D/E boundary; G#4 sits centred; A#4 right.
	var ds4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 63)
	assert_almost_eq(ds4.center_x(), ds4.x_min + ds4.width() * 0.5, 0.000001)
	var gs4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 68)
	var g4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 67)
	assert_almost_eq(gs4.center_x(), g4.x_max, 0.000001, "G# centre sits on the G/A boundary")
	var as4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 70)
	var a4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 69)
	assert_almost_eq(as4.center_x(), a4.x_max + 0.13 * profile.white_key_width_m, 0.000001)
	# Every black key stays within the span of its neighbouring white keys.
	for key in layout:
		if key.is_black:
			var left_white: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(
				layout, key.midi_note - 1
			)
			var right_white: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(
				layout, key.midi_note + 1
			)
			assert_not_null(left_white)
			assert_not_null(right_white)
			assert_false(left_white.is_black or right_white.is_black)
			assert_gte(key.x_min, left_white.x_min - 0.000001)
			assert_lte(key.x_max, right_white.x_max + 0.000001)


func test_find_key_at_hit_testing() -> void:
	var profile := PianoProfile.new()
	var layout := PianoCalibrationEngine.build_layout(profile)
	var c4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 60)
	var cs4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 61)
	# Front part of the white key.
	var hit_front: KeyGeometry = PianoCalibrationEngine.find_key_at(layout, c4.center_x(), -0.03)
	assert_not_null(hit_front)
	assert_eq(hit_front.midi_note, 60)
	# Under the black key footprint in the back zone -> black key wins.
	var hit_back: KeyGeometry = PianoCalibrationEngine.find_key_at(layout, cs4.center_x(), -0.10)
	assert_not_null(hit_back)
	assert_eq(hit_back.midi_note, 61)
	# Same X but in the exposed front zone -> white key C4 (C# offset is left of the boundary).
	var hit_front_same_x: KeyGeometry = PianoCalibrationEngine.find_key_at(
		layout, cs4.center_x(), -0.03
	)
	assert_not_null(hit_front_same_x)
	assert_eq(hit_front_same_x.midi_note, 60)
	# Gap between C# and D# in the back zone falls through to the white key below.
	var ds4: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(layout, 63)
	var gap_x: float = (cs4.x_max + ds4.x_min) * 0.5
	assert_true(
		gap_x > cs4.x_max and gap_x < ds4.x_min, "test point must sit in the gap between black keys"
	)
	var gap_hit: KeyGeometry = PianoCalibrationEngine.find_key_at(layout, gap_x, -0.10)
	assert_not_null(gap_hit)
	assert_eq(gap_hit.midi_note, 62, "between C# and D# lies white key D4")
	# High D# back zone.
	var ds_hit: KeyGeometry = PianoCalibrationEngine.find_key_at(layout, ds4.center_x(), -0.12)
	assert_not_null(ds_hit)
	assert_eq(ds_hit.midi_note, 63)
	# Outside the keyboard.
	assert_null(PianoCalibrationEngine.find_key_at(layout, c4.center_x(), 0.02), "in front of keys")
	assert_null(PianoCalibrationEngine.find_key_at(layout, c4.center_x(), -0.20), "behind keys")
	assert_null(PianoCalibrationEngine.find_key_at(layout, -10.0, -0.05), "far left")
	assert_null(PianoCalibrationEngine.find_key_at(layout, 10.0, -0.05), "far right")


func test_transform_roundtrip() -> void:
	var profile := PianoProfile.new()
	profile.anchor_position_m = Vector3(0.25, 0.74, -0.48)
	profile.anchor_rotation_deg = Vector3(0.0, 17.5, 0.0)
	var local := Vector3(0.123, 0.012, -0.077)
	var world: Vector3 = PianoCalibrationEngine.local_to_world(profile, local)
	assert_gt(world.distance_to(local), 0.1, "transform must actually move the point")
	var back: Vector3 = PianoCalibrationEngine.world_to_local(profile, world)
	assert_almost_eq(back.x, local.x, 0.00001)
	assert_almost_eq(back.y, local.y, 0.00001)
	assert_almost_eq(back.z, local.z, 0.00001)
	var t: Transform3D = PianoCalibrationEngine.keyboard_transform(profile)
	assert_almost_eq(t.origin.x, 0.25, 0.000001)
	assert_almost_eq(t.origin.y, 0.74, 0.000001)
	assert_almost_eq(t.origin.z, -0.48, 0.000001)


func test_validation_rejects_bad_profiles() -> void:
	var cases: Array = []
	var p1 := PianoProfile.new()
	p1.low_midi = 70
	p1.high_midi = 60
	cases.append([p1, "low_midi"])
	var p2 := PianoProfile.new()
	p2.low_midi = 37  # C#2, black key
	p2.high_midi = 96
	cases.append([p2, "white key"])
	var p3 := PianoProfile.new()
	p3.low_midi = 20  # below A0
	cases.append([p3, "88-key"])
	var p4 := PianoProfile.new()
	p4.black_key_width_m = p4.white_key_width_m
	cases.append([p4, "black_key_width_m"])
	var p5 := PianoProfile.new()
	p5.black_key_offsets = [0.1, 0.2]
	cases.append([p5, "5 values"])
	var p6 := PianoProfile.new()
	p6.black_key_offsets = [0.0, 0.0, 0.0, 0.0, 0.9]
	cases.append([p6, "-0.5..0.5"])
	var p7 := PianoProfile.new()
	p7.white_key_depth_m = 0.0
	cases.append([p7, "white_key_depth_m"])
	var p8 := PianoProfile.new()
	p8.schema_version = 99
	cases.append([p8, "schema_version"])
	for item in cases:
		var errors: PackedStringArray = PianoCalibrationEngine.validate(item[0])
		assert_gt(float(errors.size()), 0.0, "profile should be invalid")
		var joined: String = "; ".join(errors)
		assert_true(
			joined.contains(item[1]), "expected error mentioning '%s', got: %s" % [item[1], joined]
		)
		assert_true(
			PianoCalibrationEngine.build_layout(item[0]).is_empty(),
			"invalid profile must yield empty layout"
		)
	assert_gt(float(PianoCalibrationEngine.validate(null).size()), 0.0)


func test_profile_serialization_roundtrip() -> void:
	var original := PianoProfile.for_range("My Stage Piano", 36, 96)
	original.id = "my-stage-piano"
	original.white_key_width_m = 0.0225
	original.anchor_position_m = Vector3(0.11, 0.80, -0.52)
	original.anchor_rotation_deg = Vector3(0.0, 5.0, 0.0)
	original.black_key_offsets = [-0.11, 0.09, -0.12, 0.01, 0.14]
	var json_text: String = JSON.stringify(original.to_dict())
	var parsed: Variant = JSON.parse_string(json_text)
	assert_true(parsed is Dictionary)
	var restored: PianoProfile = PianoProfile.from_dict(parsed)
	assert_eq(restored.schema_version, original.schema_version)
	assert_eq(restored.id, original.id)
	assert_eq(restored.display_name, original.display_name)
	assert_eq(restored.low_midi, 36)
	assert_eq(restored.high_midi, 96)
	assert_almost_eq(restored.white_key_width_m, 0.0225, 0.0000001)
	assert_almost_eq(restored.anchor_position_m.x, 0.11, 0.0000001)
	assert_almost_eq(restored.anchor_position_m.y, 0.80, 0.0000001)
	assert_almost_eq(restored.anchor_position_m.z, -0.52, 0.0000001)
	assert_almost_eq(restored.anchor_rotation_deg.y, 5.0, 0.0000001)
	assert_eq(restored.black_key_offsets.size(), 5)
	assert_almost_eq(restored.black_key_offsets[4], 0.14, 0.0000001)
	var empty_restore: PianoProfile = PianoProfile.from_dict({})
	assert_eq(empty_restore.low_midi, 21, "missing fields fall back to defaults")
	assert_eq(empty_restore.display_name, "Standard 88-key piano")


func test_profile_store_lifecycle() -> void:
	var base_dir: String = "user://test_profiles_%d" % Time.get_ticks_usec()
	var store := ProfileStore.new(base_dir)
	assert_eq(store.list_profile_ids().size(), 0)
	var profile := PianoProfile.for_range("Practice Upright", 36, 96)
	profile.id = "Practice Upright #1!"
	assert_eq(ProfileStore.sanitize_id(profile.id), "practice-upright-1")
	assert_eq(store.save_profile(profile), OK)
	assert_eq(profile.id, "practice-upright-1", "save normalises the id")
	assert_eq(store.list_profile_ids(), PackedStringArray(["practice-upright-1"]))
	var loaded: PianoProfile = store.load_profile("practice-upright-1")
	assert_not_null(loaded)
	assert_eq(loaded.display_name, "Practice Upright")
	assert_eq(loaded.low_midi, 36)
	assert_eq(loaded.high_midi, 96)
	# Second profile.
	var second := PianoProfile.new()
	second.id = "grand-88"
	second.display_name = "Grand 88"
	assert_eq(store.save_profile(second), OK)
	assert_eq(store.list_profile_ids().size(), 2)
	# Invalid profile is refused.
	var invalid := PianoProfile.new()
	invalid.id = "broken"
	invalid.low_midi = 80
	invalid.high_midi = 60
	assert_eq(store.save_profile(invalid), ERR_INVALID_DATA)
	assert_null(store.load_profile("broken"))
	assert_null(store.load_profile("does-not-exist"))
	# Empty id refused.
	var empty_id := PianoProfile.new()
	empty_id.id = "!!!"
	assert_eq(store.save_profile(empty_id), ERR_INVALID_PARAMETER)
	# Delete.
	assert_eq(store.delete_profile("grand-88"), OK)
	assert_eq(store.delete_profile("grand-88"), ERR_FILE_NOT_FOUND)
	assert_eq(store.list_profile_ids(), PackedStringArray(["practice-upright-1"]))
	# Cleanup.
	DirAccess.remove_absolute(store.profile_path("practice-upright-1"))
	DirAccess.remove_absolute(base_dir)
