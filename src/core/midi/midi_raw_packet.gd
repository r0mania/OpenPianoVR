class_name MidiRawPacket
extends RefCounted
## Raw bytes received from a MIDI transport, tagged with the monotonic receipt
## timestamp in microseconds. Backends must not pre-parse or interpret bytes.

var timestamp_us: int = 0
var bytes: PackedByteArray = PackedByteArray()
var device_id: String = ""


static func make(
	p_bytes: PackedByteArray, p_timestamp_us: int, p_device_id: String = ""
) -> MidiRawPacket:
	var packet := MidiRawPacket.new()
	packet.bytes = p_bytes
	packet.timestamp_us = p_timestamp_us
	packet.device_id = p_device_id
	return packet
