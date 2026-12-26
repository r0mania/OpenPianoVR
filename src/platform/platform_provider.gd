class_name PlatformProvider
extends RefCounted
## Platform adapter contract. Gameplay and recognition code must only talk to
## providers through normalized interfaces (never vendor classes directly).
##
## In this increment providers are capability descriptors only. Native wiring
## (OpenXR vendor loaders, hand tracking, camera images, MIDI plugin) is added in
## later increments and must keep this contract stable.


func get_provider_id() -> String:
	return "base"


func get_capabilities() -> PlatformCapabilities:
	return PlatformCapabilities.new()


## World-locking reference space requested from the XR runtime.
## "STAGE" is preferred; "LOCAL_FLOOR" is the fallback on runtimes without STAGE.
func get_reference_space() -> String:
	return "STAGE"


## True only when this provider is backed by a live native/runtime implementation.
func is_native() -> bool:
	return false
