extends TestCase
## Tests for AndroidMidiBackend (GDScript side of the Android MIDI plugin protocol)
## using a fake bridge. The native Kotlin plugin is not built/tested in this increment.


# Bridge protocol methods mirror the intended Kotlin plugin API names (camelCase).
# gdlint: disable=function-name
class FakeMidiBridge:
	extends RefCounted
	var devices: Array = []
	var open_id: String = ""
	var open_error: String = ""
	var open_override: Variant = null
	var queue: Array = []
	var refresh_calls: int = 0
	var open_calls: Array[String] = []
	var close_calls: int = 0
	var drain_calls: int = 0
	var diagnostics: Dictionary = {"bridge": "fake", "version": 1}

	func getDevices() -> Array:
		return devices.duplicate(true)

	func refreshDevices() -> Array:
		refresh_calls += 1
		return getDevices()

	func openInput(device_id: String) -> Variant:
		open_calls.append(device_id)
		if open_override != null:
			return open_override
		if not open_error.is_empty():
			return open_error
		open_id = device_id
		return ""

	func closeInput() -> void:
		close_calls += 1
		open_id = ""

	func isInputOpen() -> bool:
		return not open_id.is_empty()

	func drainPackets() -> Array:
		drain_calls += 1
		var out: Array = queue.duplicate(true)
		queue.clear()
		return out

	func getDiagnostics() -> Dictionary:
		return diagnostics.duplicate(true)


# gdlint: enable=function-name


func _usb_device() -> Dictionary:
	return {
		"id": "usb-1",
		"name": "Digital Piano",
		"manufacturer": "Example",
		"transport": "usb",
		"input_ports": 1,
		"output_ports": 1,
		"connected": true,
		"extra": {"usb_path": "/dev/bus/usb/001/002"},
	}


func _packet_bytes(values: Array) -> PackedByteArray:
	var packed := PackedByteArray()
	for value in values:
		packed.append(int(value) & 0xFF)
	return packed


func test_missing_bridge_degrades_gracefully() -> void:
	var backend := AndroidMidiBackend.new()
	assert_eq(backend.get_backend_name(), "android_midi")
	# No Android singleton exists on the desktop test host.
	assert_false(Engine.has_singleton(AndroidMidiBackend.SINGLETON_NAME))
	assert_eq(backend.refresh_devices().size(), 0)
	assert_eq(backend.get_devices().size(), 0)
	assert_eq(backend.open_device("usb-1"), ERR_UNAVAILABLE)
	assert_eq(backend.get_last_error(), "bridge_unavailable")
	assert_false(backend.is_device_open())
	assert_eq(backend.get_open_device_id(), "")
	assert_eq(backend.drain_raw_packets().size(), 0)
	assert_eq(backend.get_diagnostics(), {})
	backend.close_device()
	assert_eq(backend.open_device(""), ERR_INVALID_PARAMETER)
	assert_eq(backend.get_last_error(), "invalid_device_id")


func test_device_parsing_transports_and_defaults() -> void:
	var bridge := FakeMidiBridge.new()
	bridge.devices = [
		{
			"id": "usb-1",
			"name": "Digital Piano",
			"manufacturer": "Example",
			"transport": "usb",
			"input_ports": 1,
			"output_ports": 1,
			"connected": true,
			"extra": {"usb_path": "/dev/bus/usb/001/002"},
		},
		{"id": "ble-1", "name": "", "transport": "Bluetooth_LE", "input_ports": 1},
		{"id": "", "name": "missing id"},
		"not a dictionary",
		{"id": "virt-1", "name": "Virtual Port", "transport": "weird"},
		{"id": "kb-1", "name": "Desktop Keys", "transport": "keyboard"},
	]
	var backend := AndroidMidiBackend.new(bridge)
	var devices: Array[MidiDeviceDescriptor] = backend.refresh_devices()
	assert_eq(bridge.refresh_calls, 1)
	assert_eq(devices.size(), 4)
	var usb: MidiDeviceDescriptor = backend.get_devices()[0]
	assert_eq(usb.id, "usb-1")
	assert_eq(usb.name, "Digital Piano")
	assert_eq(usb.manufacturer, "Example")
	assert_eq(usb.transport, OPVRTypes.Transport.USB)
	assert_true(usb.is_usb)
	assert_false(usb.is_ble)
	assert_eq(usb.input_ports, 1)
	assert_eq(usb.output_ports, 1)
	assert_true(usb.connected)
	assert_eq(usb.extra.get("usb_path", ""), "/dev/bus/usb/001/002")
	var ble: MidiDeviceDescriptor = backend.get_devices()[1]
	assert_eq(ble.name, "Unknown MIDI device", "empty names get a readable default")
	assert_eq(ble.transport, OPVRTypes.Transport.BLUETOOTH_LE)
	assert_true(ble.is_ble)
	assert_eq(ble.output_ports, 0)
	assert_true(ble.connected)
	assert_true(ble.is_keyboard_like())
	var virt: MidiDeviceDescriptor = backend.get_devices()[2]
	assert_eq(virt.id, "virt-1")
	assert_eq(virt.transport, OPVRTypes.Transport.UNKNOWN)
	var kb: MidiDeviceDescriptor = backend.get_devices()[3]
	assert_eq(kb.transport, OPVRTypes.Transport.DESKTOP)
	# Returned arrays are copies.
	devices.clear()
	assert_eq(backend.get_devices().size(), 4)
	# Direct transport-string mapping and malformed input tolerance.
	assert_eq(AndroidMidiBackend.transport_from_string("USB"), OPVRTypes.Transport.USB)
	assert_eq(AndroidMidiBackend.transport_from_string(" ble "), OPVRTypes.Transport.BLUETOOTH_LE)
	assert_eq(
		AndroidMidiBackend.transport_from_string("bluetooth"), OPVRTypes.Transport.BLUETOOTH_LE
	)
	assert_eq(AndroidMidiBackend.transport_from_string("virtual"), OPVRTypes.Transport.VIRTUAL)
	assert_eq(AndroidMidiBackend.transport_from_string("desktop"), OPVRTypes.Transport.DESKTOP)
	assert_eq(AndroidMidiBackend.transport_from_string("mystery"), OPVRTypes.Transport.UNKNOWN)
	assert_eq(AndroidMidiBackend.parse_devices(null).size(), 0)
	assert_eq(AndroidMidiBackend.parse_devices({"id": "x"}).size(), 0)
	# Bridge without refreshDevices still works via getDevices().
	var legacy_bridge := FakeMidiBridge.new()
	legacy_bridge.devices = [_usb_device()]
	var legacy := AndroidMidiBackend.new(legacy_bridge)
	assert_eq(legacy.refresh_devices().size(), 1)


func test_open_close_errors_and_switching() -> void:
	var bridge := FakeMidiBridge.new()
	bridge.devices = [_usb_device(), {"id": "ble-1", "name": "BLE Keys", "transport": "ble"}]
	var backend := AndroidMidiBackend.new(bridge)
	backend.refresh_devices()
	# Bridge-reported failure text -> ERR_CANT_OPEN with the error preserved.
	bridge.open_error = "permission_denied"
	assert_eq(backend.open_device("usb-1"), ERR_CANT_OPEN)
	assert_eq(backend.get_last_error(), "permission_denied")
	assert_false(backend.is_device_open())
	assert_eq(backend.get_open_device_id(), "")
	bridge.open_error = ""
	assert_eq(backend.open_device("usb-1"), OK)
	assert_eq(backend.get_last_error(), "")
	assert_true(backend.is_device_open())
	assert_eq(backend.get_open_device_id(), "usb-1")
	assert_eq(bridge.open_id, "usb-1")
	# Switching devices closes the old input first.
	assert_eq(backend.open_device("ble-1"), OK)
	assert_eq(bridge.close_calls, 1)
	assert_eq(backend.get_open_device_id(), "ble-1")
	assert_eq(bridge.open_calls, ["usb-1", "usb-1", "ble-1"])
	# Integer return convention is accepted too (0 = OK, non-zero = error).
	bridge.open_override = 0
	assert_eq(backend.open_device("usb-1"), OK)
	assert_eq(backend.get_open_device_id(), "usb-1")
	bridge.open_override = -5
	assert_eq(backend.open_device("usb-1"), -5)
	assert_eq(backend.get_last_error(), "open_failed_-5")
	# Failed open leaves the backend closed? The previous open was closed before the attempt.
	assert_false(backend.is_device_open())
	bridge.open_override = null
	assert_eq(backend.open_device("usb-1"), OK)
	assert_true(backend.is_device_open())
	# Explicit close clears state and calls the bridge.
	var closes_before: int = bridge.close_calls
	backend.close_device()
	assert_eq(bridge.close_calls, closes_before + 1)
	assert_false(backend.is_device_open())
	assert_eq(backend.get_open_device_id(), "")
	# If the bridge closes the input itself (stream error), is_device_open reflects it
	# even before close_device is called.
	assert_eq(backend.open_device("usb-1"), OK)
	bridge.open_id = ""
	assert_false(backend.is_device_open(), "bridge-reported closed state wins")
	assert_eq(backend.drain_raw_packets().size(), 0)
	# Reopening after a self-close works (previous handle is closed first).
	assert_eq(backend.open_device("usb-1"), OK)
	assert_true(backend.is_device_open())


func test_packet_conversion_and_drain_filtering() -> void:
	var bridge := FakeMidiBridge.new()
	bridge.devices = [_usb_device()]
	var backend := AndroidMidiBackend.new(bridge)
	backend.refresh_devices()
	# Not open: drain returns nothing and does not call the bridge.
	bridge.queue = [{"timestamp_us": 1, "bytes": _packet_bytes([0x90, 60, 100])}]
	assert_eq(backend.drain_raw_packets().size(), 0)
	assert_eq(bridge.drain_calls, 0)
	assert_eq(bridge.queue.size(), 1, "queue is untouched while closed")
	bridge.queue.clear()
	assert_eq(backend.open_device("usb-1"), OK)
	bridge.queue = [
		{"timestamp_us": 123456, "bytes": _packet_bytes([0x90, 60, 100]), "device_id": "usb-1"},
		{"timestamp_us": 222, "bytes": [0x80, 60, 0]},
		{"timestamp_us": -5, "bytes": _packet_bytes([0xB0, 64, 127]), "device_id": ""},
		{"timestamp_us": 10, "bytes": []},
		"bad entry",
		{"timestamp_us": 10, "bytes": "not bytes"},
		{"timestamp_us": 10},
		{"timestamp_us": 333, "bytes": [0xE0, 0x00, 0x40], "device_id": "other"},
	]
	var packets: Array[MidiRawPacket] = backend.drain_raw_packets()
	assert_eq(bridge.drain_calls, 1)
	assert_eq(bridge.queue.size(), 0, "bridge queue is drained")
	assert_eq(packets.size(), 4)
	assert_eq(packets[0].timestamp_us, 123456)
	assert_eq(packets[0].bytes, _packet_bytes([0x90, 60, 100]))
	assert_eq(packets[0].device_id, "usb-1")
	assert_eq(packets[1].timestamp_us, 222)
	assert_eq(packets[1].bytes, _packet_bytes([0x80, 60, 0]), "Array[int] bytes are converted")
	assert_eq(packets[1].device_id, "usb-1", "missing device id defaults to the open device")
	assert_eq(
		packets[2].timestamp_us, -5, "non-positive timestamps pass through; engine substitutes"
	)
	assert_eq(packets[2].bytes, _packet_bytes([0xB0, 64, 127]))
	assert_eq(packets[2].device_id, "usb-1")
	assert_eq(packets[3].device_id, "other", "explicit device ids are preserved")
	assert_eq(packets[3].bytes, _packet_bytes([0xE0, 0x00, 0x40]))
	assert_eq(backend.drain_raw_packets().size(), 0, "second drain is empty")


func test_engine_integration_notes_self_close_hotplug_and_reconnect() -> void:
	var bridge := FakeMidiBridge.new()
	bridge.devices = [_usb_device()]
	var backend := AndroidMidiBackend.new(bridge)
	var engine := MidiInputEngine.new(backend)
	var note_ons: Array[NoteDetection] = []
	var note_offs: Array[NoteDetection] = []
	var log: Array[String] = []
	engine.note_on.connect(func(det: NoteDetection) -> void: note_ons.append(det))
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.device_attached.connect(
		func(dev: MidiDeviceDescriptor) -> void: log.append("attached:" + dev.id)
	)
	engine.device_opened.connect(
		func(dev: MidiDeviceDescriptor) -> void: log.append("opened:" + dev.id)
	)
	engine.device_detached.connect(
		func(device_id: String) -> void: log.append("detached:" + device_id)
	)
	engine.device_closed.connect(
		func(device_id: String, reason: String) -> void:
			log.append("closed:%s:%s" % [device_id, reason])
	)
	engine.refresh_devices()
	assert_eq(engine.get_devices().size(), 1)
	assert_has(log, "attached:usb-1")
	assert_true(engine.connect_device("usb-1", 0))
	assert_has(log, "opened:usb-1")
	# Raw MIDI bytes flow from the bridge through the real parser into confirmed events.
	bridge.queue = [
		{
			"timestamp_us": 2000,
			"bytes": _packet_bytes([0x90, 60, 100, 64, 90]),
			"device_id": "usb-1"
		}
	]
	engine.poll(3000)
	assert_eq(note_ons.size(), 2)
	assert_eq(note_ons[0].midi_note, 60)
	assert_eq(note_ons[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(note_ons[0].source_id, "usb-1")
	assert_eq(note_ons[0].timestamp_us, 2000)
	assert_eq(note_ons[1].midi_note, 64)
	assert_eq(engine.get_active_note_count(), 2)
	bridge.queue = [{"timestamp_us": 2500, "bytes": _packet_bytes([0x80, 60, 0])}]
	engine.poll(2600)
	assert_eq(note_offs.size(), 1)
	assert_eq(note_offs[0].midi_note, 60)
	assert_eq(engine.get_active_note_count(), 1)
	# Bridge reports the stream closed (e.g. USB error) without the device disappearing:
	# the engine releases held notes, closes, and reconnects after the cooldown.
	bridge.open_id = ""
	engine.poll(2000)
	assert_false(engine.is_device_connected())
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 2)
	assert_eq(note_offs[1].midi_note, 64)
	assert_eq(note_offs[1].timestamp_us, 2000)
	assert_true(note_offs[1].reason.begins_with("backend_closed"))
	assert_has(log, "closed:usb-1:backend_closed")
	engine.poll(400000)  # cooldown (500 ms) not yet elapsed since the open at t=0
	assert_false(engine.is_device_connected())
	engine.poll(500000)  # cooldown elapsed -> auto-reconnect
	assert_true(engine.is_device_connected())
	bridge.queue = [{"timestamp_us": 500100, "bytes": _packet_bytes([0x90, 67, 80])}]
	engine.poll(500200)
	assert_eq(note_ons.size(), 3)
	assert_eq(note_ons[2].midi_note, 67)
	assert_eq(engine.get_active_note_count(), 1)
	# Hot unplug: device vanishes while a note is held.
	bridge.devices.clear()
	bridge.open_id = ""
	engine.poll(600000)
	assert_false(engine.is_device_connected())
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 3)
	assert_eq(note_offs[2].midi_note, 67)
	assert_eq(note_offs[2].timestamp_us, 600000)
	assert_true(note_offs[2].reason.begins_with("device_detached"))
	assert_has(log, "detached:usb-1")
	assert_has(log, "closed:usb-1:device_detached")
	# Replug: device returns; reconnect after the cooldown from the last open attempt.
	bridge.devices = [_usb_device()]
	engine.poll(800000)
	assert_false(engine.is_device_connected(), "cooldown not elapsed (last attempt at 500 ms)")
	engine.poll(1100000)
	assert_true(engine.is_device_connected())
	bridge.queue = [{"timestamp_us": 1100100, "bytes": _packet_bytes([0x90, 72, 70])}]
	engine.poll(1100200)
	assert_eq(engine.get_active_note_count(), 1)
	assert_eq(note_ons[3].midi_note, 72)
	assert_eq(note_ons[3].source_id, "usb-1")


func test_diagnostics_and_rebinding() -> void:
	var bridge_a := FakeMidiBridge.new()
	bridge_a.devices = [_usb_device()]
	var backend := AndroidMidiBackend.new(bridge_a)
	assert_eq(backend.get_diagnostics(), {"bridge": "fake", "version": 1})
	backend.refresh_devices()
	assert_eq(backend.open_device("usb-1"), OK)
	assert_true(backend.is_device_open())
	var bridge_b := FakeMidiBridge.new()
	bridge_b.devices = [{"id": "ble-9", "name": "BLE Piano", "transport": "ble"}]
	bridge_b.diagnostics = {"bridge": "fake-b"}
	backend.bind_bridge(bridge_b)
	assert_eq(bridge_a.close_calls, 1, "rebinding closes the previous bridge input")
	assert_false(backend.is_device_open())
	assert_eq(backend.get_devices().size(), 0)
	assert_eq(backend.refresh_devices().size(), 1)
	assert_eq(backend.get_devices()[0].id, "ble-9")
	assert_eq(backend.open_device("ble-9"), OK)
	assert_eq(backend.get_diagnostics(), {"bridge": "fake-b"})
	# Rebinding to null clears state and (on desktop) finds no Android singleton.
	backend.bind_bridge(null)
	assert_false(backend.is_device_open())
	assert_eq(bridge_b.close_calls, 1)
	assert_eq(backend.refresh_devices().size(), 0)
	assert_eq(backend.open_device("ble-9"), ERR_UNAVAILABLE)
