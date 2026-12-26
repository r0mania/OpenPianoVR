class_name MidiInputEngine
extends RefCounted
## Transport-independent MIDI input engine.
##
## Responsibilities: device discovery, selection, connection lifecycle, hot-plug
## detection, optional automatic reconnection, raw-byte decoding via MidiParser, and
## normalised event emission (Note On/Off with velocity, sustain pedal, control
## changes, pitch bend, channel). MIDI events are authoritative: they are always
## emitted as CONFIRMED NoteDetection events.
##
## One input device is active at a time. All timestamps are monotonic microseconds
## and passed in explicitly by the caller/backend so behaviour is deterministic.

signal note_on(detection: NoteDetection)
signal note_off(detection: NoteDetection)
signal sustain_changed(channel: int, pressed: bool, timestamp_us: int)
signal control_change(channel: int, control: int, value: int, timestamp_us: int)
signal pitch_bend_changed(channel: int, value_14bit: int, timestamp_us: int)
signal devices_changed(devices: Array)
signal device_attached(device: MidiDeviceDescriptor)
signal device_detached(device_id: String)
signal device_opened(device: MidiDeviceDescriptor)
signal device_closed(device_id: String, reason: String)
signal raw_message(message: MidiMessage)

const RECONNECT_INTERVAL_US := 500000

var auto_reconnect: bool = true

var _backend: MidiBackend = null
var _parser: MidiParser = MidiParser.new()
var _devices: Array[MidiDeviceDescriptor] = []
var _known_ids: Dictionary = {}
var _selected_device_id: String = ""
var _connected_device_id: String = ""
var _want_connected: bool = false
var _last_open_attempt_us: int = -1000000000
var _last_open_error: String = ""

var _active_notes: Dictionary = {}
var _sustain: Dictionary = {}
var _pitch_bend: Dictionary = {}
var _control_values: Dictionary = {}


func _init(p_backend: MidiBackend = null) -> void:
	if p_backend != null:
		bind_backend(p_backend)


func bind_backend(backend: MidiBackend) -> void:
	_backend = backend
	_devices.clear()
	_known_ids.clear()
	_selected_device_id = ""
	_connected_device_id = ""
	_want_connected = false
	_last_open_attempt_us = -1000000000
	_last_open_error = ""
	_parser.reset()
	_clear_playing_state()


func get_backend() -> MidiBackend:
	return _backend


# ---------------------------------------------------------------------------
# Discovery & connection
# ---------------------------------------------------------------------------


func get_devices() -> Array[MidiDeviceDescriptor]:
	return _devices.duplicate()


func get_device(device_id: String) -> MidiDeviceDescriptor:
	for device in _devices:
		if device.id == device_id:
			return device
	return null


func get_selected_device_id() -> String:
	return _selected_device_id


func is_device_connected() -> bool:
	return _connected_device_id != ""


func get_connected_device() -> MidiDeviceDescriptor:
	if _connected_device_id.is_empty():
		return null
	return get_device(_connected_device_id)


func get_last_error() -> String:
	return _last_open_error


## Selects a device by id without opening it. Returns false if it is not present.
func select_device(device_id: String) -> bool:
	refresh_devices()
	if get_device(device_id) == null:
		return false
	_selected_device_id = device_id
	return true


## Refreshes the device list from the backend and emits hot-plug signals as needed.
## Does not open devices or drain packets.
func refresh_devices() -> void:
	if _backend == null:
		return
	var fresh: Array[MidiDeviceDescriptor] = _backend.refresh_devices()
	var new_known: Dictionary = {}
	var changed: bool = false
	for device in fresh:
		new_known[device.id] = true
		if not _known_ids.has(device.id):
			changed = true
			device_attached.emit(device)
	for old_id in _known_ids.keys():
		if not new_known.has(old_id):
			changed = true
			device_detached.emit(old_id)
	if changed or fresh.size() != _devices.size():
		if _device_signature(fresh) != _device_signature(_devices):
			changed = true
	_devices = fresh
	_known_ids = new_known
	if changed:
		devices_changed.emit(_devices.duplicate())


static func _device_signature(devices: Array[MidiDeviceDescriptor]) -> String:
	var parts := PackedStringArray()
	for device in devices:
		parts.append(
			"%s|%s|%d|%s" % [device.id, device.name, device.transport, str(device.connected)]
		)
	return ",".join(parts)


## Refreshes, selects and opens a device. Returns true if the device is open.
func connect_device(device_id: String, now_us: int = 0) -> bool:
	if _backend == null:
		return false
	refresh_devices()
	var descriptor: MidiDeviceDescriptor = get_device(device_id)
	if descriptor == null:
		_last_open_error = "device_not_found"
		return false
	if _connected_device_id == device_id and _backend.is_device_open():
		_selected_device_id = device_id
		_want_connected = true
		return true
	if _connected_device_id != "":
		_close_connected(now_us, "switching_device", false)
	_selected_device_id = device_id
	_want_connected = true
	return _try_open(device_id, now_us)


## Explicitly selects (if present) and connects. Convenience alias.
func select_and_connect(device_id: String, now_us: int = 0) -> bool:
	return connect_device(device_id, now_us)


func disconnect_device(now_us: int, reason: String = "user_disconnect") -> void:
	_want_connected = false
	if _connected_device_id != "":
		_close_connected(now_us, reason, true)
	_last_open_error = ""


## Polls the backend: refreshes hot-plug state, handles reconnection and drains
## incoming raw packets into the parser. Call once per frame/tick.
func poll(now_us: int) -> void:
	if _backend == null:
		return
	refresh_devices()
	if (
		_connected_device_id != ""
		and (not _backend.is_device_open() or get_device(_connected_device_id) == null)
	):
		var close_reason: String = (
			"device_detached" if get_device(_connected_device_id) == null else "backend_closed"
		)
		_close_connected(now_us, close_reason, false)
	if _connected_device_id == "" and _want_connected and auto_reconnect:
		if get_device(_selected_device_id) != null:
			if now_us - _last_open_attempt_us >= RECONNECT_INTERVAL_US:
				_try_open(_selected_device_id, now_us)
	if _connected_device_id == "":
		return
	var packets: Array[MidiRawPacket] = _backend.drain_raw_packets()
	for packet in packets:
		if packet == null:
			continue
		if not packet.device_id.is_empty() and packet.device_id != _connected_device_id:
			continue
		var ts: int = packet.timestamp_us if packet.timestamp_us > 0 else now_us
		ingest_raw_bytes(packet.bytes, ts)


func _try_open(device_id: String, now_us: int) -> bool:
	_last_open_attempt_us = now_us
	var err: int = _backend.open_device(device_id)
	if err != OK:
		_last_open_error = _backend.get_last_error()
		if _last_open_error.is_empty():
			_last_open_error = "open_failed_%d" % err
		return false
	_connected_device_id = device_id
	_parser.reset()
	_clear_playing_state()
	_last_open_error = ""
	var descriptor: MidiDeviceDescriptor = get_device(device_id)
	if descriptor != null:
		descriptor.connected = true
	device_opened.emit(descriptor)
	return true


func _close_connected(now_us: int, reason: String, explicit: bool) -> void:
	var closing_id: String = _connected_device_id
	if closing_id.is_empty():
		return
	_release_all_notes(now_us, reason)
	_clear_sustain_and_controllers(now_us)
	_connected_device_id = ""
	if _backend != null:
		_backend.close_device()
	if explicit:
		_want_connected = false
	_parser.reset()
	device_closed.emit(closing_id, reason)


# ---------------------------------------------------------------------------
# Raw input and MIDI message handling
# ---------------------------------------------------------------------------


## Feeds raw MIDI bytes (from any transport, simulator or test) into the engine.
## The bytes pass through the exact same parser path as hardware packets.
func ingest_raw_bytes(bytes: PackedByteArray, timestamp_us: int) -> void:
	var messages: Array[MidiMessage] = _parser.feed_bytes(bytes, timestamp_us)
	for msg in messages:
		raw_message.emit(msg)
		_handle_message(msg)


func _handle_message(msg: MidiMessage) -> void:
	var ts: int = msg.timestamp_us
	match msg.kind:
		MidiMessage.Kind.NOTE_ON:
			if msg.data2 > 0:
				_handle_note_on(msg.channel, msg.data1, msg.data2, ts)
			else:
				_handle_note_off(msg.channel, msg.data1, ts)
		MidiMessage.Kind.NOTE_OFF:
			_handle_note_off(msg.channel, msg.data1, ts)
		MidiMessage.Kind.CONTROL_CHANGE:
			_handle_control_change(msg.channel, msg.data1, msg.data2, ts)
		MidiMessage.Kind.PITCH_BEND:
			var value_14bit: int = msg.data1 | (msg.data2 << 7)
			_pitch_bend[msg.channel] = value_14bit
			pitch_bend_changed.emit(msg.channel, value_14bit, ts)
		MidiMessage.Kind.PROGRAM_CHANGE, MidiMessage.Kind.CHANNEL_PRESSURE, MidiMessage.Kind.POLY_AFTERTOUCH:
			# Decoded and exposed through raw_message; no dedicated signal required yet.
			pass
		_:
			pass


func _note_key(channel: int, midi_note: int) -> String:
	return "%d:%d" % [channel, midi_note]


func _handle_note_on(channel: int, midi_note: int, velocity: int, timestamp_us: int) -> void:
	var key: String = _note_key(channel, midi_note)
	if _active_notes.has(key):
		# Repeated Note On without Note Off: release the previous instance first so
		# downstream consumers never see two overlapping Note Ons for one key.
		_emit_note_off(channel, midi_note, timestamp_us, "midi_retrigger")
	_active_notes[key] = {
		"channel": channel,
		"note": midi_note,
		"velocity": velocity,
		"on_us": timestamp_us,
	}
	note_on.emit(
		_make_detection(
			OPVRTypes.NoteEventType.NOTE_ON,
			midi_note,
			velocity,
			channel,
			timestamp_us,
			"midi_note_on"
		)
	)


func _handle_note_off(
	channel: int, midi_note: int, timestamp_us: int, reason: String = "midi_note_off"
) -> void:
	var key: String = _note_key(channel, midi_note)
	if not _active_notes.has(key):
		return
	_active_notes.erase(key)
	_emit_note_off(channel, midi_note, timestamp_us, reason)


func _emit_note_off(channel: int, midi_note: int, timestamp_us: int, reason: String) -> void:
	note_off.emit(
		_make_detection(
			OPVRTypes.NoteEventType.NOTE_OFF, midi_note, 0, channel, timestamp_us, reason
		)
	)


func _make_detection(
	event_type: int, midi_note: int, velocity: int, channel: int, timestamp_us: int, reason: String
) -> NoteDetection:
	var det := NoteDetection.new()
	det.event_type = event_type
	det.timestamp_us = timestamp_us
	det.midi_note = midi_note
	det.velocity = velocity
	det.source = OPVRTypes.DetectionSource.MIDI
	det.status = OPVRTypes.DetectionStatus.CONFIRMED
	det.confidence = 1.0
	det.source_id = _connected_device_id
	det.reason = "%s:ch%d" % [reason, channel]
	return det


func _handle_control_change(channel: int, control: int, value: int, timestamp_us: int) -> void:
	_control_values[_note_key(channel, control)] = value
	control_change.emit(channel, control, value, timestamp_us)
	match control:
		64:
			var pressed: bool = value >= 64
			var previous: bool = _sustain.get(channel, false)
			_sustain[channel] = pressed
			if pressed != previous:
				sustain_changed.emit(channel, pressed, timestamp_us)
		120, 123:
			# All Sound Off / All Notes Off.
			var reason: String = "cc120_all_sound_off" if control == 120 else "cc123_all_notes_off"
			_release_notes_on_channel(channel, timestamp_us, reason)
		121:
			# Reset All Controllers.
			_reset_controllers_on_channel(channel, timestamp_us)


func _reset_controllers_on_channel(channel: int, timestamp_us: int) -> void:
	if _sustain.get(channel, false):
		_sustain[channel] = false
		sustain_changed.emit(channel, false, timestamp_us)
	if _pitch_bend.get(channel, 8192) != 8192:
		_pitch_bend[channel] = 8192
		pitch_bend_changed.emit(channel, 8192, timestamp_us)


func _active_keys_sorted(channel_filter: int = -1) -> Array[String]:
	var keys: Array[String] = []
	for key in _active_notes.keys():
		var info: Dictionary = _active_notes[key]
		if channel_filter < 0 or int(info["channel"]) == channel_filter:
			keys.append(str(key))
	keys.sort()
	return keys


func _release_notes_on_channel(channel: int, timestamp_us: int, reason: String) -> void:
	for key in _active_keys_sorted(channel):
		var info: Dictionary = _active_notes[key]
		_active_notes.erase(key)
		_emit_note_off(int(info["channel"]), int(info["note"]), timestamp_us, reason)


func _release_all_notes(timestamp_us: int, reason: String) -> void:
	for key in _active_keys_sorted():
		var info: Dictionary = _active_notes[key]
		_active_notes.erase(key)
		_emit_note_off(int(info["channel"]), int(info["note"]), timestamp_us, reason)


func _clear_sustain_and_controllers(timestamp_us: int) -> void:
	for channel in _sustain.keys():
		if _sustain[channel]:
			_sustain[channel] = false
			sustain_changed.emit(int(channel), false, timestamp_us)
	_pitch_bend.clear()
	_control_values.clear()


func _clear_playing_state() -> void:
	_active_notes.clear()
	_sustain.clear()
	_pitch_bend.clear()
	_control_values.clear()


# ---------------------------------------------------------------------------
# State queries
# ---------------------------------------------------------------------------


func get_active_note_count() -> int:
	return _active_notes.size()


func get_active_notes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in _active_keys_sorted():
		result.append(_active_notes[key].duplicate())
	return result


func get_sustain(channel: int = 0) -> bool:
	return bool(_sustain.get(channel, false))


func get_pitch_bend(channel: int = 0) -> int:
	return int(_pitch_bend.get(channel, 8192))


func get_control_value(channel: int, control: int) -> int:
	return int(_control_values.get(_note_key(channel, control), 0))


func get_parser() -> MidiParser:
	return _parser
