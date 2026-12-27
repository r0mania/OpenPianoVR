class_name AndroidMidiBackend
extends MidiBackend
## GDScript side of the Android MIDI transport (USB + BLE via android.media.midi).
##
## The native side is a Godot Android plugin (Kotlin, not built in this increment)
## registered as the engine singleton "OpenPianoVRMidi". This adapter talks to that
## bridge (or an injected test double) through a small, stable protocol; it performs
## NO MIDI parsing and simply exposes raw packets to MidiInputEngine.
##
## Bridge protocol (methods on the plugin/singleton; see docs/MIDI_RESEARCH.md):
##   getDevices() -> Array            [{id, name, manufacturer, transport, input_ports,
##                                      output_ports, connected}]
##   refreshDevices() -> Array        fresh scan (optional; falls back to getDevices)
##   openInput(device_id) -> String   "" on success, error text otherwise (or 0/OK int)
##   closeInput() -> void
##   isInputOpen() -> bool            (optional; local state used if absent)
##   drainPackets() -> Array          [{timestamp_us, bytes, device_id}] oldest first;
##                                      bytes as PackedByteArray (or Array[int])
##   getDiagnostics() -> Dictionary   (optional)
##
## Transport strings accepted: "usb", "ble"/"bluetooth_le", "virtual",
## "desktop"/"keyboard", else UNKNOWN. Timestamps are monotonic microseconds in the
## Time.get_ticks_usec() domain (Android System.nanoTime()/1000 is CLOCK_MONOTONIC,
## matching Godot's clock; verify on device). A timestamp <= 0 makes MidiInputEngine
## substitute its poll time.

const SINGLETON_NAME := "OpenPianoVRMidi"

var _bridge: Object = null
var _devices: Array[MidiDeviceDescriptor] = []
var _open_device_id: String = ""
var _last_error: String = ""


func _init(p_bridge: Object = null) -> void:
	_bridge = p_bridge


## Rebinds the backend to a different bridge (or null to re-resolve the singleton).
func bind_bridge(bridge: Object) -> void:
	close_device()
	_bridge = bridge
	_devices.clear()
	_open_device_id = ""
	_last_error = ""


func get_backend_name() -> String:
	return "android_midi"


func _resolve_bridge() -> Object:
	if _bridge != null:
		return _bridge
	if Engine.has_singleton(SINGLETON_NAME):
		var singleton: Object = Engine.get_singleton(SINGLETON_NAME)
		if singleton != null:
			_bridge = singleton
			return _bridge
	return null


func get_devices() -> Array[MidiDeviceDescriptor]:
	return _devices.duplicate()


func refresh_devices() -> Array[MidiDeviceDescriptor]:
	var bridge: Object = _resolve_bridge()
	if bridge == null:
		_devices.clear()
		return []
	var raw: Variant = null
	if bridge.has_method("refreshDevices"):
		raw = bridge.call("refreshDevices")
	elif bridge.has_method("getDevices"):
		raw = bridge.call("getDevices")
	_devices = parse_devices(raw)
	return _devices.duplicate()


## Converts raw bridge device dictionaries into normalized descriptors, skipping
## malformed entries. Public for tests and future diagnostics tooling.
static func parse_devices(raw: Variant) -> Array[MidiDeviceDescriptor]:
	var result: Array[MidiDeviceDescriptor] = []
	if not (raw is Array):
		return result
	for entry in raw:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = entry
		var device_id: String = str(data.get("id", "")).strip_edges()
		if device_id.is_empty():
			continue
		var name: String = str(data.get("name", "")).strip_edges()
		if name.is_empty():
			name = "Unknown MIDI device"
		var transport: int = transport_from_string(str(data.get("transport", "usb")))
		var descriptor: MidiDeviceDescriptor = MidiDeviceDescriptor.make(
			device_id, name, transport, int(data.get("input_ports", 1))
		)
		descriptor.manufacturer = str(data.get("manufacturer", ""))
		descriptor.output_ports = int(data.get("output_ports", 0))
		descriptor.connected = bool(data.get("connected", true))
		var extra: Variant = data.get("extra", null)
		if extra is Dictionary:
			descriptor.extra = (extra as Dictionary).duplicate(true)
		result.append(descriptor)
	return result


static func transport_from_string(raw: String) -> int:
	match raw.strip_edges().to_lower():
		"usb":
			return OPVRTypes.Transport.USB
		"ble", "bluetooth", "bluetooth_le", "bluetooth-le", "bluetoothle":
			return OPVRTypes.Transport.BLUETOOTH_LE
		"virtual":
			return OPVRTypes.Transport.VIRTUAL
		"desktop", "keyboard":
			return OPVRTypes.Transport.DESKTOP
		_:
			return OPVRTypes.Transport.UNKNOWN


func open_device(device_id: String) -> int:
	if device_id.is_empty():
		_last_error = "invalid_device_id"
		return ERR_INVALID_PARAMETER
	var bridge: Object = _resolve_bridge()
	if bridge == null:
		_last_error = "bridge_unavailable"
		return ERR_UNAVAILABLE
	if not bridge.has_method("openInput"):
		_last_error = "bridge_missing_openInput"
		return ERR_UNAVAILABLE
	if not _open_device_id.is_empty():
		close_device()
	var response: Variant = bridge.call("openInput", device_id)
	if response is int:
		if int(response) != OK:
			_last_error = "open_failed_%d" % int(response)
			return int(response)
	elif response is String:
		if not (response as String).is_empty():
			_last_error = response as String
			return ERR_CANT_OPEN
	else:
		_last_error = "unexpected_open_response"
		return ERR_CANT_OPEN
	_open_device_id = device_id
	_last_error = ""
	return OK


func close_device() -> void:
	if _bridge != null and _bridge.has_method("closeInput"):
		_bridge.call("closeInput")
	_open_device_id = ""


func is_device_open() -> bool:
	if _open_device_id.is_empty():
		return false
	if _bridge == null:
		return false
	if _bridge.has_method("isInputOpen"):
		return bool(_bridge.call("isInputOpen"))
	return true


func get_open_device_id() -> String:
	return _open_device_id


func drain_raw_packets() -> Array[MidiRawPacket]:
	var out: Array[MidiRawPacket] = []
	if _open_device_id.is_empty() or not is_device_open():
		return out
	if _bridge == null or not _bridge.has_method("drainPackets"):
		return out
	var raw: Variant = _bridge.call("drainPackets")
	if not (raw is Array):
		return out
	for entry in raw:
		if not (entry is Dictionary):
			continue
		var packet: MidiRawPacket = _packet_from_dict(entry)
		if packet != null:
			out.append(packet)
	return out


func _packet_from_dict(data: Dictionary) -> MidiRawPacket:
	var bytes_value: Variant = data.get("bytes", null)
	var packed := PackedByteArray()
	if bytes_value is PackedByteArray:
		packed = bytes_value
	elif bytes_value is Array:
		for value in bytes_value:
			if value is bool:
				packed.append(1 if value else 0)
			elif value is int or value is float:
				packed.append(int(value) & 0xFF)
			else:
				return null
	else:
		return null
	if packed.is_empty():
		return null
	var packet_device: String = str(data.get("device_id", ""))
	if packet_device.is_empty():
		packet_device = _open_device_id
	return MidiRawPacket.make(packed, int(data.get("timestamp_us", 0)), packet_device)


func get_last_error() -> String:
	return _last_error


func get_diagnostics() -> Dictionary:
	if _bridge != null and _bridge.has_method("getDiagnostics"):
		var info: Variant = _bridge.call("getDiagnostics")
		if info is Dictionary:
			return (info as Dictionary).duplicate(true)
	return {}
