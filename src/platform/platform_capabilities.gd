class_name PlatformCapabilities
extends RefCounted
## Descriptive capability snapshot for one device/runtime profile.
##
## Values mirror docs/PLATFORM_COMPATIBILITY_MATRIX.md (research date 2026-12-26)
## and are DOCUMENTATION, not runtime detection. Native providers must still query
## the actual runtime/OS and all app-level behaviour requires on-device verification.
## Status strings use the matrix vocabulary:
##   "Officially supported" | "Supported with restrictions" | "Experimental" |
##   "Not available" | "Not yet verified"

const STATUS_OFFICIAL := "Officially supported"
const STATUS_RESTRICTED := "Supported with restrictions"
const STATUS_EXPERIMENTAL := "Experimental"
const STATUS_NOT_AVAILABLE := "Not available"
const STATUS_NOT_VERIFIED := "Not yet verified"
const ALL_STATUSES: Array[String] = [
	"Officially supported",
	"Supported with restrictions",
	"Experimental",
	"Not available",
	"Not yet verified",
]

var provider_id: String = "generic_openxr"
var display_name: String = "Generic OpenXR device"
var device_model: String = "generic"

var openxr_status: String = STATUS_NOT_VERIFIED
var hand_tracking_status: String = STATUS_NOT_VERIFIED
var hand_tracking_extension: String = "XR_EXT_hand_tracking"
var hand_tracking_notes: String = ""
var camera_api: String = "none"
var camera_status: String = STATUS_NOT_VERIFIED
var camera_notes: String = ""
var passthrough_status: String = STATUS_NOT_VERIFIED
var environment_depth_status: String = STATUS_NOT_VERIFIED
var spatial_anchors_status: String = STATUS_NOT_VERIFIED
var spatial_anchors_notes: String = ""
var usb_host_status: String = STATUS_NOT_VERIFIED
var usb_midi_status: String = STATUS_NOT_VERIFIED
var ble_midi_status: String = STATUS_NOT_VERIFIED
var microphone_status: String = STATUS_NOT_VERIFIED
var audio_output_status: String = STATUS_NOT_VERIFIED
## Device-level verification flag for the OpenPianoVR app. Always false until a
## real device test is recorded in docs/testing/hardware-test-log.md.
var app_verified_on_device: bool = false


func describe() -> String:
	return (
		"%s (%s): hand tracking = %s, camera = %s, USB MIDI = %s, BLE MIDI = %s"
		% [
			display_name,
			device_model,
			hand_tracking_status,
			camera_status,
			usb_midi_status,
			ble_midi_status
		]
	)


func to_dict() -> Dictionary:
	return {
		"provider_id": provider_id,
		"display_name": display_name,
		"device_model": device_model,
		"openxr_status": openxr_status,
		"hand_tracking_status": hand_tracking_status,
		"hand_tracking_extension": hand_tracking_extension,
		"camera_api": camera_api,
		"camera_status": camera_status,
		"passthrough_status": passthrough_status,
		"environment_depth_status": environment_depth_status,
		"spatial_anchors_status": spatial_anchors_status,
		"spatial_anchors_notes": spatial_anchors_notes,
		"usb_host_status": usb_host_status,
		"usb_midi_status": usb_midi_status,
		"ble_midi_status": ble_midi_status,
		"microphone_status": microphone_status,
		"audio_output_status": audio_output_status,
		"app_verified_on_device": app_verified_on_device,
	}
