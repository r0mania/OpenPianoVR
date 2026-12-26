class_name NoteDetection
extends RefCounted
## Normalised note/finger/tracking event exchanged between recognition sources,
## sensor fusion and gameplay.
##
## `status` is deliberately explicit:
##   CONFIRMED - authoritative (e.g. MIDI) or corroborated by independent sources.
##   ESTIMATED - produced by a single non-authoritative source such as hand contact.
##   UNCERTAIN - tracking degraded / release inferred from tracking loss.
##   INVALID   - rejected event, never scored.
## Consumers must never silently promote ESTIMATED to CONFIRMED.

var event_id: int = 0
## When non-zero, this event is a confirmation/upgrade/refinement of an earlier event.
var correlates_with_id: int = 0
var timestamp_us: int = 0
var midi_note: int = -1
var velocity: int = 0
var event_type: int = OPVRTypes.NoteEventType.NOTE_ON
var source: int = OPVRTypes.DetectionSource.UNKNOWN
var status: int = OPVRTypes.DetectionStatus.UNCERTAIN
var confidence: float = 0.0
var hand_id: int = OPVRTypes.HandId.UNKNOWN
var finger_id: int = OPVRTypes.FingerId.UNKNOWN
var finger_confidence: float = 0.0
## Index of the key in the active calibration layout, or -1 if unknown.
var key_index: int = -1
## Provider-specific origin (device id, camera id, ...).
var source_id: String = ""
## Machine-readable reason, e.g. "tracking_lost" or "midi_note_on".
var reason: String = ""
## Additional independent sources that contributed to this event.
var corroborating_sources: Array[int] = []


func is_note_on() -> bool:
	return event_type == OPVRTypes.NoteEventType.NOTE_ON


func is_note_off() -> bool:
	return event_type == OPVRTypes.NoteEventType.NOTE_OFF


func is_confirmed() -> bool:
	return status == OPVRTypes.DetectionStatus.CONFIRMED


func has_finger() -> bool:
	return hand_id != OPVRTypes.HandId.UNKNOWN and finger_id != OPVRTypes.FingerId.UNKNOWN


func clone() -> NoteDetection:
	var copy := NoteDetection.new()
	copy.event_id = event_id
	copy.correlates_with_id = correlates_with_id
	copy.timestamp_us = timestamp_us
	copy.midi_note = midi_note
	copy.velocity = velocity
	copy.event_type = event_type
	copy.source = source
	copy.status = status
	copy.confidence = confidence
	copy.hand_id = hand_id
	copy.finger_id = finger_id
	copy.finger_confidence = finger_confidence
	copy.key_index = key_index
	copy.source_id = source_id
	copy.reason = reason
	copy.corroborating_sources = corroborating_sources.duplicate()
	return copy


func describe() -> String:
	return (
		"%s note=%d vel=%d src=%s status=%s conf=%.2f finger=%s t=%d"
		% [
			OPVRTypes.event_type_name(event_type),
			midi_note,
			velocity,
			OPVRTypes.source_name(source),
			OPVRTypes.status_name(status),
			confidence,
			OPVRTypes.finger_label(hand_id, finger_id),
			timestamp_us,
		]
	)


func to_dict() -> Dictionary:
	return {
		"event_id": event_id,
		"correlates_with_id": correlates_with_id,
		"timestamp_us": timestamp_us,
		"midi_note": midi_note,
		"velocity": velocity,
		"event_type": OPVRTypes.event_type_name(event_type),
		"source": OPVRTypes.source_name(source),
		"status": OPVRTypes.status_name(status),
		"confidence": snappedf(confidence, 0.0001),
		"hand_id": hand_id,
		"finger_id": finger_id,
		"finger_confidence": snappedf(finger_confidence, 0.0001),
		"key_index": key_index,
		"reason": reason,
	}
