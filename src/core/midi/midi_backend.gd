class_name MidiBackend
extends RefCounted
## Abstract transport adapter for MIDI input. Concrete backends wrap a platform API
## (Android `android.media.midi` via a Godot Android plugin, BLE MIDI, desktop test
## keyboard, or a mock for unit tests). Backends only enumerate/open devices and
## deliver raw bytes; all protocol decoding lives in MidiParser / MidiInputEngine.
##
## Error convention for open_device(): OK (0) on success, negative Error code otherwise.


func get_backend_name() -> String:
	return "base"


## Returns the currently known devices. Implementations should refresh from the OS
## (or cache refreshed by the platform callback) and never require a connection.
func get_devices() -> Array[MidiDeviceDescriptor]:
	return []


## Requests a fresh device scan. Returns the updated list.
func refresh_devices() -> Array[MidiDeviceDescriptor]:
	return get_devices()


## Opens the input port of a device. Only one device is open at a time.
func open_device(_device_id: String) -> int:
	return ERR_UNAVAILABLE


func close_device() -> void:
	pass


func is_device_open() -> bool:
	return false


func get_open_device_id() -> String:
	return ""


## Returns and clears raw packets received since the last call, in receipt order.
func drain_raw_packets() -> Array[MidiRawPacket]:
	return []


func get_last_error() -> String:
	return ""


## Optional transport-specific diagnostics (e.g. BLE connection interval, USB speed).
func get_diagnostics() -> Dictionary:
	return {}
