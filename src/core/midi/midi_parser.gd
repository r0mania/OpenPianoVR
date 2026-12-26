class_name MidiParser
extends RefCounted
## Incremental, stateful MIDI 1.0 byte-stream parser.
##
## Handles:
## - Running status (channel voice messages).
## - Real-time bytes (0xF8..0xFF) interleaved anywhere, including inside SysEx.
## - SysEx (0xF0..0xF7) accumulation as payload bytes.
## - System common messages (0xF1..0xF6), which cancel running status.
## - Messages split across arbitrary packet boundaries.
## - Malformed/truncated input is recovered from without crashing.
##
## Out-of-range data bytes (>= 0x80 where a data byte is expected) start a new status
## instead of being appended to the current message, as required for robust recovery.

const MAX_SYSEX_BYTES := 16384

var dropped_data_bytes: int = 0
var truncated_sysex_count: int = 0

var _running_status: int = 0
var _data: PackedInt32Array = PackedInt32Array()
var _expected_data: int = 0
var _in_sysex: bool = false
var _sysex_data: PackedByteArray = PackedByteArray()
var _sysex_overflow: bool = false
## System common status currently collecting data bytes (0xF1, 0xF2, 0xF3), else 0.
var _system_status: int = 0
var _system_expected: int = 0


func reset() -> void:
	_running_status = 0
	_data.clear()
	_expected_data = 0
	_in_sysex = false
	_sysex_data.clear()
	_sysex_overflow = false
	_system_status = 0
	_system_expected = 0


func get_running_status() -> int:
	return _running_status


static func channel_data_length(status: int) -> int:
	if status < 0x80 or status > 0xEF:
		return 0
	var high: int = status & 0xF0
	if high == 0xC0 or high == 0xD0:
		return 1
	return 2


static func system_common_data_length(status: int) -> int:
	match status:
		0xF1:
			return 1
		0xF2:
			return 2
		0xF3:
			return 1
		0xF6:
			return 0
		_:
			return -1


func feed_bytes(bytes: PackedByteArray, base_timestamp_us: int = 0) -> Array[MidiMessage]:
	var out: Array[MidiMessage] = []
	for i in range(bytes.size()):
		var byte: int = bytes[i]
		# All bytes of one packet share the packet timestamp (the transport boundary
		# is the only timing information exposed for raw streams).
		_feed_byte_into(byte, base_timestamp_us, out)
	return out


func feed_byte(byte: int, timestamp_us: int = 0) -> Array[MidiMessage]:
	var out: Array[MidiMessage] = []
	_feed_byte_into(byte & 0xFF, timestamp_us, out)
	return out


func _feed_byte_into(byte: int, timestamp_us: int, out: Array[MidiMessage]) -> void:
	# Real-time messages may appear between any two bytes and never disturb parser state.
	if byte >= 0xF8:
		var rt := MidiMessage.new()
		rt.kind = MidiMessage.Kind.REALTIME
		rt.status = byte
		rt.channel = -1
		rt.timestamp_us = timestamp_us
		out.append(rt)
		return

	if _in_sysex:
		if byte == 0xF7:
			var sysex := MidiMessage.new()
			sysex.kind = MidiMessage.Kind.SYSEX
			sysex.status = 0xF0
			sysex.channel = -1
			sysex.timestamp_us = timestamp_us
			sysex.payload = _sysex_data.duplicate()
			out.append(sysex)
			_in_sysex = false
			_sysex_data.clear()
			_sysex_overflow = false
			return
		if byte >= 0x80:
			# Non-realtime status inside SysEx terminates the incomplete SysEx.
			truncated_sysex_count += 1
			_in_sysex = false
			_sysex_data.clear()
			_sysex_overflow = false
			# Fall through and process the new status byte.
		else:
			if _sysex_data.size() < MAX_SYSEX_BYTES:
				_sysex_data.append(byte)
			elif not _sysex_overflow:
				_sysex_overflow = true
			return

	if byte >= 0x80:
		_handle_status(byte, timestamp_us, out)
		return

	# Data byte (0x00..0x7F).
	if _system_status != 0:
		if _system_expected == 0:
			_emit_system_common(timestamp_us, out)
			return
		_data.append(byte)
		if _data.size() >= _system_expected:
			_emit_system_common(timestamp_us, out)
		return

	if _running_status == 0:
		dropped_data_bytes += 1
		return
	if _expected_data == 0:
		dropped_data_bytes += 1
		return
	_data.append(byte)
	if _data.size() >= _expected_data:
		out.append(_build_channel_message(_running_status, timestamp_us))
		_data.clear()


func _handle_status(status: int, timestamp_us: int, out: Array[MidiMessage]) -> void:
	if status >= 0x80 and status <= 0xEF:
		_running_status = status
		_expected_data = channel_data_length(status)
		_data.clear()
		_system_status = 0
		_system_expected = 0
		return
	if status == 0xF0:
		_running_status = 0
		_expected_data = 0
		_data.clear()
		_system_status = 0
		_system_expected = 0
		_in_sysex = true
		_sysex_data.clear()
		_sysex_overflow = false
		return
	if status == 0xF7:
		# End-of-exclusive outside SysEx carries no information; cancels running status.
		_running_status = 0
		_expected_data = 0
		_data.clear()
		return
	# System common 0xF1..0xF6 cancels running status.
	_running_status = 0
	_expected_data = 0
	_data.clear()
	var length: int = system_common_data_length(status)
	if length < 0:
		# Undefined 0xF4/0xF5: ignore.
		_system_status = 0
		_system_expected = 0
		return
	_system_status = status
	_system_expected = length
	if length == 0:
		_emit_system_common(timestamp_us, out)


func _emit_system_common(timestamp_us: int, out: Array[MidiMessage]) -> void:
	var msg := MidiMessage.new()
	msg.kind = MidiMessage.Kind.SYSTEM_COMMON
	msg.status = _system_status
	msg.channel = -1
	msg.timestamp_us = timestamp_us
	if _data.size() >= 1:
		msg.data1 = _data[0]
	if _data.size() >= 2:
		msg.data2 = _data[1]
	out.append(msg)
	_system_status = 0
	_system_expected = 0
	_data.clear()


func _build_channel_message(status: int, timestamp_us: int) -> MidiMessage:
	var msg := MidiMessage.new()
	msg.status = status
	msg.channel = status & 0x0F
	msg.timestamp_us = timestamp_us
	msg.data1 = _data[0] if _data.size() >= 1 else 0
	msg.data2 = _data[1] if _data.size() >= 2 else 0
	match status & 0xF0:
		0x80:
			msg.kind = MidiMessage.Kind.NOTE_OFF
		0x90:
			msg.kind = MidiMessage.Kind.NOTE_ON
		0xA0:
			msg.kind = MidiMessage.Kind.POLY_AFTERTOUCH
		0xB0:
			msg.kind = MidiMessage.Kind.CONTROL_CHANGE
		0xC0:
			msg.kind = MidiMessage.Kind.PROGRAM_CHANGE
		0xD0:
			msg.kind = MidiMessage.Kind.CHANNEL_PRESSURE
		0xE0:
			msg.kind = MidiMessage.Kind.PITCH_BEND
		_:
			msg.kind = MidiMessage.Kind.INVALID
	return msg
