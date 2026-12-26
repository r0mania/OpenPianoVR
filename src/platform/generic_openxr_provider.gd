class_name GenericOpenXRProvider
extends PlatformProvider
## Fallback provider for OpenXR-capable devices without a vendor adapter.


func get_provider_id() -> String:
	return "generic_openxr"


func get_capabilities() -> PlatformCapabilities:
	var caps := PlatformCapabilities.new()
	caps.provider_id = get_provider_id()
	caps.display_name = "Generic OpenXR device"
	caps.device_model = "generic"
	caps.openxr_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.hand_tracking_status = PlatformCapabilities.STATUS_OFFICIAL
	caps.hand_tracking_extension = "XR_EXT_hand_tracking"
	caps.hand_tracking_notes = "Core OpenXR extension; runtime must expose XR_EXT_hand_tracking."
	caps.camera_api = "none"
	caps.camera_status = PlatformCapabilities.STATUS_NOT_AVAILABLE
	caps.passthrough_status = PlatformCapabilities.STATUS_NOT_VERIFIED
	return caps
