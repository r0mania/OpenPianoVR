class_name HandTrackingProvider
extends RefCounted
## Abstract source of normalized hand tracking frames.
##
## Concrete providers wrap a native runtime (e.g. OpenXR hand tracking via Godot
## XRNode3D/skeleton or vendor extensions) or a simulator. They must return
## NormalizedHand joints already converted into piano-local metres and fill
## HandFrame.timestamp_us with the sample timestamp in microseconds.
##
## Providers must not emit invented finger movements when tracking is lost:
## return an untracked hand (tracked = false) or omit it from the frame.


func get_provider_name() -> String:
	return "base"


## True when the underlying tracking source is currently usable.
func is_available() -> bool:
	return false


## Returns the latest frame. `timestamp_us` is the poll/request timestamp; a provider
## that samples asynchronously should stamp the frame with the actual sample time.
func poll(timestamp_us: int) -> HandFrame:
	var frame := HandFrame.new()
	frame.timestamp_us = timestamp_us
	return frame


## Clears provider-side state (e.g. on song restart or tracking subsystem reset).
func reset() -> void:
	pass
