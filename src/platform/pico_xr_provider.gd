class_name PicoXRProvider
extends PlatformProvider
## Capability descriptor for PICO 4 and PICO 4 Ultra. Never infer one model's
## capabilities from the other: camera and depth support differ.

const MODEL_PICO4 := "pico4"
const MODEL_PICO4_ULTRA := "pico4_ultra"

var device_model: String = MODEL_PICO4_ULTRA

func _init(p_device_model: String = MODEL_PICO4_ULTRA) -> void:
	device_model = p_device_model

static func pico4() -> PicoXRProvider:
	return PicoXRProvider.new(MODEL_PICO4)

static func pico4_ultra() -> PicoXRProvider:
	return PicoXRProvider.new(MODEL_PICO4_ULTRA)

func get_provider_id() -> String:
	return "pico_xr"

func get_capabilities() -> PlatformCapabilities:
	var caps := PlatformCapabilities.new()
	caps.provider_id = get_provider_id()
	caps.openxr_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.passthrough_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.microphone_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.audio_output_status = PlatformCapabilities.STATUS_OFFICIAL
	if device_model == MODEL_PICO4:
		caps.display_name = "PICO 4"
		caps.device_model = MODEL_PICO4
		caps.hand_tracking_status = PlatformCapabilities.STATUS_RESTRICTED
		caps.hand_tracking_extension = "XR_EXT_hand_tracking"
		caps.hand_tracking_notes = "Native hand tracking documented; 60 Hz not documented for PICO 4."
		caps.camera_api = "none"
		caps.camera_status = PlatformCapabilities.STATUS_NOT_AVAILABLE
		caps.camera_notes = "No documented app-level camera image API for PICO 4."
		caps.environment_depth_status = PlatformCapabilities.STATUS_NOT_AVAILABLE
		caps.spatial_anchors_status = PlatformCapabilities.STATUS_RESTRICTED
		caps.spatial_anchors_notes = "Platform spatial anchors documented, but not wrapped by Godot OpenXR Vendors 5.2.1."
	else:
		caps.display_name = "PICO 4 Ultra"
		caps.device_model = MODEL_PICO4_ULTRA
		caps.hand_tracking_status = PlatformCapabilities.STATUS_RESTRICTED
		caps.hand_tracking_extension = "XR_EXT_hand_tracking (+ XR_EXT_hand_interaction)"
		caps.hand_tracking_notes = "60 Hz hand tracking via PICO export flag; open crash report #525 on plugin 5.1.0 must be re-tested."
		caps.camera_api = "xr_pico_camera_image"
		caps.camera_status = PlatformCapabilities.STATUS_EXPERIMENTAL
		caps.camera_notes = "XR_PICO_camera_image (depends on XR_EXT_future), PICO OS 5.15.0+, CAMERA permission; not wrapped by Godot plugin."
		caps.environment_depth_status = PlatformCapabilities.STATUS_EXPERIMENTAL
		caps.spatial_anchors_status = PlatformCapabilities.STATUS_RESTRICTED
		caps.spatial_anchors_notes = "Platform spatial anchors documented, but not wrapped by Godot OpenXR Vendors 5.2.1."
	caps.usb_host_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	caps.usb_midi_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	caps.ble_midi_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	return caps
