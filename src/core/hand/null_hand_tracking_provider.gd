class_name NullHandTrackingProvider
extends HandTrackingProvider
## Provider used when no hand tracking source is attached (desktop/headless tests,
## or fallback when native tracking is unavailable). Always reports no tracked hands.


func get_provider_name() -> String:
	return "null"
