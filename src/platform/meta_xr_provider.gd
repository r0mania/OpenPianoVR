class_name MetaXRProvider
extends PlatformProvider
## Capability descriptor for Meta Quest 3 (Horizon OS). See docs/PLATFORM_COMPATIBILITY_MATRIX.md.
## Note: the Meta vendor components of Godot OpenXR Vendors carry Meta SDK terms;
## see docs/LICENSE_AUDIT.md before shipping a Meta-targeted build.


func get_provider_id() -> String:
	return "meta_xr"


func get_capabilities() -> PlatformCapabilities:
	var caps := PlatformCapabilities.new()
	caps.provider_id = get_provider_id()
	caps.display_name = "Meta Quest 3"
	caps.device_model = "quest3"
	caps.openxr_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.hand_tracking_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.hand_tracking_extension = "XR_EXT_hand_tracking + XR_FB_* (vendors plugin)"
	caps.hand_tracking_notes = "26 joints; fast-motion mode trades speed for jitter; accuracy unverified."
	caps.camera_api = "meta_passthrough_camera_api"
	caps.camera_status = PlatformCapabilities.STATUS_RESTRICTED
	caps.camera_notes = "Horizon OS v74+; Camera2-based; requires a custom Android plugin."
	caps.passthrough_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.environment_depth_status = PlatformCapabilities.STATUS_RESTRICTED
	caps.spatial_anchors_status = PlatformCapabilities.STATUS_RESTRICTED
	caps.usb_host_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	caps.usb_midi_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	caps.ble_midi_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	caps.microphone_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.audio_output_status = PlatformCapabilities.STATUS_OFFICIAL
	return caps
