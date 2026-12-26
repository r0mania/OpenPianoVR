class_name JudgementRecord
extends RefCounted
## Judgement of one timeline note. Created when the note is hit (provisionally or
## confirmed) or missed. Revised in place when later evidence (confirmation, finger
## attachment) arrives; `revision` increments on each update.

var note_id: int = 0
var midi_note: int = 0
var grade: int = OPVRTypes.JudgementGrade.NONE
var timing_error_us: int = 0
var finger_match: int = OPVRTypes.FingerMatch.NOT_REQUIRED
var hand_id: int = OPVRTypes.HandId.UNKNOWN
var finger_id: int = OPVRTypes.FingerId.UNKNOWN
var finger_confidence: float = 0.0
var detection_status: int = OPVRTypes.DetectionStatus.UNCERTAIN
var detection_source: int = OPVRTypes.DetectionSource.UNKNOWN
var confirmed: bool = false
var provisional: bool = false
var source_event_id: int = 0
var judged_at_us: int = 0
var sequence: int = 0
var revision: int = 1
var required_hand_id: int = OPVRTypes.HandId.UNKNOWN
var required_finger_id: int = OPVRTypes.FingerId.UNKNOWN
var timing_weight: float = 0.0
var finger_weight: float = 0.0
var weight: float = 0.0
var velocity: int = 0


func is_miss() -> bool:
	return grade == OPVRTypes.JudgementGrade.MISS


func is_hit() -> bool:
	return grade != OPVRTypes.JudgementGrade.NONE and grade != OPVRTypes.JudgementGrade.MISS


func describe() -> String:
	return (
		"note=%d midi=%d %s err=%+.1fms finger=%s(%s) %s rev=%d"
		% [
			note_id,
			midi_note,
			OPVRTypes.grade_name(grade),
			float(timing_error_us) / 1000.0,
			OPVRTypes.finger_label(hand_id, finger_id),
			OPVRTypes.finger_match_name(finger_match),
			OPVRTypes.status_name(detection_status),
			revision
		]
	)


func to_dict() -> Dictionary:
	return {
		"note_id": note_id,
		"midi_note": midi_note,
		"grade": OPVRTypes.grade_name(grade),
		"timing_error_ms": snappedf(float(timing_error_us) / 1000.0, 0.01),
		"finger_match": OPVRTypes.finger_match_name(finger_match),
		"hand_id": hand_id,
		"finger_id": finger_id,
		"status": OPVRTypes.status_name(detection_status),
		"source": OPVRTypes.source_name(detection_source),
		"confirmed": confirmed,
		"provisional": provisional,
		"revision": revision,
		"weight": snappedf(weight, 0.0001),
	}
