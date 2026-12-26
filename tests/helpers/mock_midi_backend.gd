class_name MockMidiBackend
extends MidiBackend
## Test double for MidiBackend with controllable devices, open errors, hot-plug
## simulation and raw packet injection.

var devices: Array[MidiDeviceDescriptor] = []
var open_id: String = ""
var open_error: int = OK
var last_error: String = ""
var open_calls: int = 0
var close_calls: int = 0
var fail_open_for: Dictionary = {}

var _packets: Array[MidiRawPacket] = []


func get_backend_name() -> String:
	return "mock"


func get_devices() -> Array[MidiDeviceDescriptor]:
	return devices.duplicate()


func refresh_devices() -> Array[MidiDeviceDescriptor]:
	return devices.duplicate()


func open_device(device_id: String) -> int:
	open_calls += 1
	if fail_open_for.has(device_id):
		last_error = str(fail_open_for[device_id])
		return ERR_CANT_OPEN
	if open_error != OK:
		last_error = "mock_open_error"
		return open_error
	var found: bool = false
	for device in devices:
		if device.id == device_id:
			found = true
			break
	if not found:
		last_error = "not_found"
		return ERR_DOES_NOT_EXIST
	open_id = device_id
	last_error = ""
	return OK


func close_device() -> void:
	close_calls += 1
	open_id = ""


func is_device_open() -> bool:
	return not open_id.is_empty()


func get_open_device_id() -> String:
	return open_id


func drain_raw_packets() -> Array[MidiRawPacket]:
	var out: Array[MidiRawPacket] = _packets.duplicate()
	_packets.clear()
	return out


func get_last_error() -> String:
	return last_error


# --- Test helpers ---


func add_device(
	device_id: String, device_name: String, transport: int = OPVRTypes.Transport.USB
) -> MidiDeviceDescriptor:
	var device := MidiDeviceDescriptor.make(device_id, device_name, transport)
	devices.append(device)
	return device


func remove_device(device_id: String) -> void:
	for i in range(devices.size()):
		if devices[i].id == device_id:
			devices.remove_at(i)
			break
	if open_id == device_id:
		open_id = ""


## Simulates a hot-unplug: device disappears and the backend closes its port.
func unplug(device_id: String) -> void:
	remove_device(device_id)


func push_packet(bytes: Array, timestamp_us: int, device_id: String = "") -> void:
	var packed := PackedByteArray()
	for value in bytes:
		packed.append(int(value))
	_packets.append(MidiRawPacket.make(packed, timestamp_us, device_id))


func push_packet_bytes(bytes: PackedByteArray, timestamp_us: int, device_id: String = "") -> void:
	_packets.append(MidiRawPacket.make(bytes, timestamp_us, device_id))
