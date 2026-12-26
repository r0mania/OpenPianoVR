class_name MidiMessage
extends RefCounted
## One decoded MIDI 1.0 stream message (channel voice, system common, SysEx, realtime).

enum Kind {
	INVALID = 0,
	NOTE_OFF = 1,
	NOTE_ON = 2,
	POLY_AFTERTOUCH = 3,
	CONTROL_CHANGE = 4,
	PROGRAM_CHANGE = 5,
	CHANNEL_PRESSURE = 6,
	PITCH_BEND = 7,
	SYSEX = 8,
	SYSTEM_COMMON = 9,
	REALTIME = 10,
}

var kind: int = Kind.INVALID
## 0..15 for channel voice messages, -1 otherwise.
var channel: int = -1
var data1: int = 0
var data2: int = 0
var status: int = 0
var timestamp_us: int = 0
var payload: PackedByteArray = PackedByteArray()


## Note On with velocity 0 is a Note Off per the MIDI 1.0 specification.
func is_note_on() -> bool:
	return kind == Kind.NOTE_ON and data2 > 0


func is_note_off() -> bool:
	return kind == Kind.NOTE_OFF or (kind == Kind.NOTE_ON and data2 == 0)


## 14-bit pitch bend centred at 0 (-8192..+8191); 0 = centre.
func pitch_bend_centered() -> int:
	return (data1 | (data2 << 7)) - 8192


## 0..16383 raw pitch bend value; 8192 = centre.
func pitch_bend_raw() -> int:
	return data1 | (data2 << 7)


func kind_name() -> String:
	match kind:
		Kind.NOTE_OFF:
			return "NOTE_OFF"
		Kind.NOTE_ON:
			return "NOTE_ON"
		Kind.POLY_AFTERTOUCH:
			return "POLY_AFTERTOUCH"
		Kind.CONTROL_CHANGE:
			return "CONTROL_CHANGE"
		Kind.PROGRAM_CHANGE:
			return "PROGRAM_CHANGE"
		Kind.CHANNEL_PRESSURE:
			return "CHANNEL_PRESSURE"
		Kind.PITCH_BEND:
			return "PITCH_BEND"
		Kind.SYSEX:
			return "SYSEX"
		Kind.SYSTEM_COMMON:
			return "SYSTEM_COMMON"
		Kind.REALTIME:
			return "REALTIME"
		_:
			return "INVALID"


func describe() -> String:
	return (
		"%s status=0x%02X ch=%d d1=%d d2=%d t=%d"
		% [kind_name(), status, channel, data1, data2, timestamp_us]
	)
