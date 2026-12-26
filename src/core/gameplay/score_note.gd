class_name ScoreNote
extends RefCounted
## One note of a musical timeline. Times are absolute microseconds on the gameplay
## timeline clock (not frame counts).

var id: int = 0
var midi_note: int = 60
var start_us: int = 0
var duration_us: int = 0
## Required hand/finger for guidance mode. UNKNOWN = not specified.
var hand_id: int = OPVRTypes.HandId.UNKNOWN
var finger_id: int = OPVRTypes.FingerId.UNKNOWN
## Expected MIDI velocity (0 = unspecified).
var velocity: int = 0


func end_us() -> int:
	return start_us + duration_us


func has_required_fingering() -> bool:
	return hand_id != OPVRTypes.HandId.UNKNOWN and finger_id != OPVRTypes.FingerId.UNKNOWN


func to_dict() -> Dictionary:
	return {
		"id": id,
		"midi_note": midi_note,
		"start_us": start_us,
		"duration_us": duration_us,
		"hand_id": hand_id,
		"finger_id": finger_id,
		"velocity": velocity,
	}


static func from_dict(data: Dictionary) -> ScoreNote:
	var note := ScoreNote.new()
	note.id = int(data.get("id", 0))
	note.midi_note = int(data.get("midi_note", 60))
	note.start_us = int(data.get("start_us", 0))
	note.duration_us = int(data.get("duration_us", 0))
	note.hand_id = int(data.get("hand_id", OPVRTypes.HandId.UNKNOWN))
	note.finger_id = int(data.get("finger_id", OPVRTypes.FingerId.UNKNOWN))
	note.velocity = int(data.get("velocity", 0))
	return note
