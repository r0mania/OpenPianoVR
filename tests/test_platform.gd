extends TestCase
## Tests for platform capability descriptors (documentation mirrors the compatibility matrix;
## none of these values imply on-device verification).


func _check_status_vocabulary(caps: PlatformCapabilities) -> void:
	for status in [
		caps.openxr_status,
		caps.hand_tracking_status,
		caps.camera_status,
		caps.passthrough_status,
		caps.environment_depth_status,
		caps.spatial_anchors_status,
		caps.usb_host_status,
		caps.usb_midi_status,
		caps.ble_midi_status,
		caps.microphone_status,
		caps.audio_output_status,
	]:
		assert_has(PlatformCapabilities.ALL_STATUSES, status)
	assert_false(caps.app_verified_on_device, "no device has been tested yet")


func test_meta_quest_3_capabilities() -> void:
	var provider := MetaXRProvider.new()
	assert_eq(provider.get_provider_id(), "meta_xr")
	assert_eq(provider.get_reference_space(), "STAGE")
	assert_false(provider.is_native(), "descriptor only, no native wiring in this increment")
	var caps: PlatformCapabilities = provider.get_capabilities()
	_check_status_vocabulary(caps)
	assert_eq(caps.device_model, "quest3")
	assert_eq(caps.display_name, "Meta Quest 3")
	assert_eq(caps.openxr_status, PlatformCapabilities.STATUS_OFFICIAL)
	assert_eq(caps.hand_tracking_status, PlatformCapabilities.STATUS_OFFICIAL)
	assert_true(caps.hand_tracking_extension.contains("XR_EXT_hand_tracking"))
	assert_eq(caps.camera_api, "meta_passthrough_camera_api")
	assert_eq(caps.camera_status, PlatformCapabilities.STATUS_RESTRICTED)
	assert_eq(caps.usb_midi_status, PlatformCapabilities.STATUS_NOT_VERIFIED)
	assert_eq(caps.ble_midi_status, PlatformCapabilities.STATUS_NOT_VERIFIED)
	var serialized: Dictionary = caps.to_dict()
	assert_eq(serialized["provider_id"], "meta_xr")
	assert_eq(serialized["app_verified_on_device"], false)
	assert_has(serialized, "spatial_anchors_notes")


func test_pico_models_are_never_inferred_from_each_other() -> void:
	var pico4 := PicoXRProvider.pico4()
	var ultra := PicoXRProvider.pico4_ultra()
	var caps4: PlatformCapabilities = pico4.get_capabilities()
	var caps_ultra: PlatformCapabilities = ultra.get_capabilities()
	_check_status_vocabulary(caps4)
	_check_status_vocabulary(caps_ultra)
	assert_eq(pico4.get_provider_id(), "pico_xr")
	assert_eq(ultra.get_provider_id(), "pico_xr")
	assert_eq(caps4.device_model, "pico4")
	assert_eq(caps_ultra.device_model, "pico4_ultra")
	assert_ne(caps4.display_name, caps_ultra.display_name)
	# Camera access differs: PICO 4 has no documented app camera API, 4 Ultra has an experimental one.
	assert_eq(caps4.camera_api, "none")
	assert_eq(caps4.camera_status, PlatformCapabilities.STATUS_NOT_AVAILABLE)
	assert_eq(caps_ultra.camera_api, "xr_pico_camera_image")
	assert_eq(caps_ultra.camera_status, PlatformCapabilities.STATUS_EXPERIMENTAL)
	# Depth differs as well.
	assert_eq(caps4.environment_depth_status, PlatformCapabilities.STATUS_NOT_AVAILABLE)
	assert_eq(caps_ultra.environment_depth_status, PlatformCapabilities.STATUS_EXPERIMENTAL)
	# Hand tracking / MIDI remain unverified on hardware for both.
	assert_eq(caps4.hand_tracking_status, PlatformCapabilities.STATUS_RESTRICTED)
	assert_eq(caps_ultra.hand_tracking_status, PlatformCapabilities.STATUS_RESTRICTED)
	assert_eq(caps_ultra.usb_midi_status, PlatformCapabilities.STATUS_NOT_VERIFIED)
	assert_eq(caps4.usb_midi_status, PlatformCapabilities.STATUS_NOT_VERIFIED)
	assert_false(caps4.app_verified_on_device)
	assert_false(caps_ultra.app_verified_on_device)


func test_generic_openxr_provider_is_conservative() -> void:
	var provider := GenericOpenXRProvider.new()
	assert_eq(provider.get_provider_id(), "generic_openxr")
	assert_false(provider.is_native())
	var caps: PlatformCapabilities = provider.get_capabilities()
	_check_status_vocabulary(caps)
	assert_eq(caps.openxr_status, PlatformCapabilities.STATUS_OFFICIAL)
	assert_eq(caps.hand_tracking_status, PlatformCapabilities.STATUS_OFFICIAL)
	assert_eq(caps.camera_api, "none")
	assert_eq(caps.camera_status, PlatformCapabilities.STATUS_NOT_AVAILABLE)
	assert_eq(caps.usb_midi_status, PlatformCapabilities.STATUS_NOT_VERIFIED)
	assert_false(caps.app_verified_on_device)
	assert_true(PlatformCapabilities.ALL_STATUSES.has(PlatformCapabilities.STATUS_OFFICIAL))
	assert_eq(PlatformCapabilities.ALL_STATUSES.size(), 5)
