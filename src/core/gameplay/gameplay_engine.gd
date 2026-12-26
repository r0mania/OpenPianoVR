class_name GameplayEngine
extends RefCounted
## Musical gameplay judge.
##
## Consumes the fused NoteDetection stream (never vendor or raw source events) and
## produces JudgementRecords + aggregate statistics.
##
## Scoring rules (provisional, documented in docs/TECHNICAL_REQUIREMENTS.md):
## - Timing grades: Perfect <= 45 ms, Great <= 90 ms, Good <= 140 ms, otherwise Miss.
## - Timing weights: Perfect 1.0, Great 0.7, Good 0.4, Miss 0.0.
## - Free fingering: any finger is accepted; finger_match = NOT_REQUIRED.
## - Finger guidance: matching hand+finger does not change timing credit; a known
##   wrong finger halves the note's weight and breaks the combo; unknown finger data
##   (e.g. MIDI without hand tracking) keeps timing credit and does not break combo.
## - Accuracy = sum(note weights) / number of judged notes (initially 0.0).
## - ESTIMATED onsets are judged provisionally when accept_estimated is true. A later
##   CONFIRMED event correlated to the provisional event upgrades the same record in
##   place (no double scoring) and statistics are recomputed. UNCERTAIN onsets are
##   never scored; MISS records are created by advance_to().

signal judgement_made(record: JudgementRecord)
signal extra_note(midi_note: int, timestamp_us: int)

const TIMING_WEIGHTS := {
	OPVRTypes.JudgementGrade.PERFECT: 1.0,
	OPVRTypes.JudgementGrade.GREAT: 0.7,
	OPVRTypes.JudgementGrade.GOOD: 0.4,
	OPVRTypes.JudgementGrade.MISS: 0.0,
}
const WRONG_FINGER_WEIGHT := 0.5

var perfect_window_us: int = 45000
var great_window_us: int = 90000
var good_window_us: int = 140000
var accept_estimated: bool = true
var fingering_mode: int = OPVRTypes.FingeringMode.FREE

var _timeline: MusicalTimeline = null
var _notes_by_id: Dictionary = {}
var _states: Dictionary = {}
var _records: Dictionary = {}
var _record_order: Array[int] = []
var _event_to_note: Dictionary = {}
var _next_sequence: int = 0
var _extra_note_count: int = 0
var _ignored_uncertain_count: int = 0
var _ignored_estimated_count: int = 0
var _stats: Dictionary = {}


func _init() -> void:
	_recompute_stats()


func setup(timeline: MusicalTimeline, p_fingering_mode: int = OPVRTypes.FingeringMode.FREE) -> void:
	_timeline = timeline
	fingering_mode = p_fingering_mode
	if _timeline != null:
		_timeline.finalize()
	reset()


func get_timeline() -> MusicalTimeline:
	return _timeline


func reset() -> void:
	_notes_by_id.clear()
	_states.clear()
	_records.clear()
	_record_order.clear()
	_event_to_note.clear()
	_next_sequence = 0
	_extra_note_count = 0
	_ignored_uncertain_count = 0
	_ignored_estimated_count = 0
	if _timeline != null:
		for note in _timeline.notes:
			_notes_by_id[note.id] = note
			_states[note.id] = "PENDING"
	_recompute_stats()


## Switches between FREE and GUIDANCE fingering modes and recomputes statistics
## for already-judged notes.
func set_fingering_mode(mode: int) -> void:
	if mode != OPVRTypes.FingeringMode.FREE and mode != OPVRTypes.FingeringMode.GUIDANCE:
		return
	fingering_mode = mode
	_recompute_stats()


func set_timing_windows(p_perfect_us: int, p_great_us: int, p_good_us: int) -> void:
	perfect_window_us = maxi(0, p_perfect_us)
	great_window_us = maxi(perfect_window_us, p_great_us)
	good_window_us = maxi(great_window_us, p_good_us)
	_recompute_stats()


# ---------------------------------------------------------------------------
# Detection intake
# ---------------------------------------------------------------------------


## Feeds one fused detection (from SensorFusionEngine or equivalent).
## Returns judgement records that were created or revised.
func process_detection(detection: NoteDetection) -> Array[JudgementRecord]:
	var out: Array[JudgementRecord] = []
	if detection == null or _timeline == null:
		return out
	if detection.midi_note < 0 or detection.midi_note > 127:
		return out
	if detection.status == OPVRTypes.DetectionStatus.INVALID:
		return out
	match detection.event_type:
		OPVRTypes.NoteEventType.NOTE_ON:
			_handle_note_on(detection, out)
		OPVRTypes.NoteEventType.FINGER_ASSIGNED:
			_handle_finger_assigned(detection, out)
		_:
			# Note Off, sustain, CC and pitch bend are not required for timing judgement.
			pass
	return out


func _handle_note_on(det: NoteDetection, out: Array[JudgementRecord]) -> void:
	match det.status:
		OPVRTypes.DetectionStatus.CONFIRMED:
			_handle_confirmed_on(det, out)
		OPVRTypes.DetectionStatus.ESTIMATED:
			if not accept_estimated:
				_ignored_estimated_count += 1
				_recompute_stats()
				return
			_handle_estimated_on(det, out)
		_:
			# UNCERTAIN onsets never score.
			_ignored_uncertain_count += 1
			_recompute_stats()


func _handle_confirmed_on(det: NoteDetection, out: Array[JudgementRecord]) -> void:
	if det.correlates_with_id != 0 and _event_to_note.has(det.correlates_with_id):
		var mapped_id: int = int(_event_to_note[det.correlates_with_id])
		if mapped_id >= 0 and _records.has(mapped_id):
			var existing: JudgementRecord = _records[mapped_id]
			if existing.is_miss():
				# A miss that was already finalized cannot be revived by a late event;
				# fall through and treat as a fresh onset (will usually be an extra note).
				pass
			else:
				_revise_with_confirmation(existing, det)
				if det.event_id != 0:
					_event_to_note[det.event_id] = mapped_id
				out.append(existing)
				judgement_made.emit(existing)
				return
	_judge_fresh(det, out)


func _handle_estimated_on(det: NoteDetection, out: Array[JudgementRecord]) -> void:
	_judge_fresh(det, out)


func _judge_fresh(det: NoteDetection, out: Array[JudgementRecord]) -> void:
	var note: ScoreNote = _find_pending_candidate(det.midi_note, det.timestamp_us)
	if note == null:
		_extra_note_count += 1
		if det.event_id != 0:
			_event_to_note[det.event_id] = -1
		_recompute_stats()
		extra_note.emit(det.midi_note, det.timestamp_us)
		return
	var rec: JudgementRecord = _create_hit_record(note, det)
	out.append(rec)
	_recompute_stats()
	judgement_made.emit(rec)


func _find_pending_candidate(midi_note: int, timestamp_us: int) -> ScoreNote:
	var best: ScoreNote = null
	var best_abs: int = good_window_us + 1
	for note in _timeline.notes:
		if note.midi_note != midi_note:
			continue
		if str(_states.get(note.id, "")) != "PENDING":
			continue
		var error_us: int = timestamp_us - note.start_us
		var abs_error: int = absi(error_us)
		if abs_error > good_window_us:
			continue
		if abs_error < best_abs:
			best = note
			best_abs = abs_error
		elif abs_error == best_abs and best != null and note.start_us < best.start_us:
			best = note
	return best


func _create_hit_record(note: ScoreNote, det: NoteDetection) -> JudgementRecord:
	var rec := JudgementRecord.new()
	rec.note_id = note.id
	rec.midi_note = note.midi_note
	rec.timing_error_us = det.timestamp_us - note.start_us
	rec.grade = _grade_for_error(rec.timing_error_us)
	if rec.grade == OPVRTypes.JudgementGrade.NONE:
		rec.grade = OPVRTypes.JudgementGrade.GOOD
	rec.required_hand_id = note.hand_id
	rec.required_finger_id = note.finger_id
	rec.hand_id = det.hand_id
	rec.finger_id = det.finger_id
	rec.finger_confidence = det.finger_confidence
	rec.detection_status = det.status
	rec.detection_source = det.source
	rec.confirmed = det.status == OPVRTypes.DetectionStatus.CONFIRMED
	rec.provisional = det.status == OPVRTypes.DetectionStatus.ESTIMATED
	rec.source_event_id = det.event_id
	rec.judged_at_us = det.timestamp_us
	rec.velocity = det.velocity
	rec.sequence = _next_sequence
	_next_sequence += 1
	_states[note.id] = "JUDGED"
	_records[note.id] = rec
	_record_order.append(note.id)
	if det.event_id != 0:
		_event_to_note[det.event_id] = note.id
	return rec


func _revise_with_confirmation(rec: JudgementRecord, det: NoteDetection) -> void:
	var note: ScoreNote = _notes_by_id.get(rec.note_id, null)
	if note != null:
		var error_us: int = det.timestamp_us - note.start_us
		var grade: int = _grade_for_error(error_us)
		if grade != OPVRTypes.JudgementGrade.NONE:
			rec.timing_error_us = error_us
			rec.grade = grade
	rec.detection_status = OPVRTypes.DetectionStatus.CONFIRMED
	rec.detection_source = det.source
	rec.confirmed = true
	rec.provisional = false
	rec.velocity = det.velocity if det.velocity > 0 else rec.velocity
	if det.has_finger():
		rec.hand_id = det.hand_id
		rec.finger_id = det.finger_id
		rec.finger_confidence = det.finger_confidence
	rec.revision += 1
	_recompute_stats()


func _handle_finger_assigned(det: NoteDetection, out: Array[JudgementRecord]) -> void:
	if det.correlates_with_id == 0 or not _event_to_note.has(det.correlates_with_id):
		return
	var note_id: int = int(_event_to_note[det.correlates_with_id])
	if note_id < 0 or not _records.has(note_id):
		return
	var rec: JudgementRecord = _records[note_id]
	if det.event_id != 0:
		_event_to_note[det.event_id] = note_id
	if rec.is_miss() or not det.has_finger():
		return
	rec.hand_id = det.hand_id
	rec.finger_id = det.finger_id
	rec.finger_confidence = det.finger_confidence
	rec.revision += 1
	_recompute_stats()
	out.append(rec)
	judgement_made.emit(rec)


func _grade_for_error(error_us: int) -> int:
	var abs_error: int = absi(error_us)
	if abs_error <= perfect_window_us:
		return OPVRTypes.JudgementGrade.PERFECT
	if abs_error <= great_window_us:
		return OPVRTypes.JudgementGrade.GREAT
	if abs_error <= good_window_us:
		return OPVRTypes.JudgementGrade.GOOD
	return OPVRTypes.JudgementGrade.NONE


## Marks every still-pending note whose Good window has elapsed as MISS.
## Returns newly created MISS records.
func advance_to(now_us: int) -> Array[JudgementRecord]:
	var out: Array[JudgementRecord] = []
	if _timeline == null:
		return out
	for note in _timeline.notes:
		if str(_states.get(note.id, "")) != "PENDING":
			continue
		if now_us <= note.start_us + good_window_us:
			continue
		var rec := JudgementRecord.new()
		rec.note_id = note.id
		rec.midi_note = note.midi_note
		rec.grade = OPVRTypes.JudgementGrade.MISS
		rec.timing_error_us = 0
		rec.required_hand_id = note.hand_id
		rec.required_finger_id = note.finger_id
		rec.finger_match = OPVRTypes.FingerMatch.NOT_REQUIRED
		rec.detection_status = OPVRTypes.DetectionStatus.INVALID
		rec.detection_source = OPVRTypes.DetectionSource.UNKNOWN
		rec.confirmed = true
		rec.provisional = false
		rec.judged_at_us = note.start_us + good_window_us
		rec.sequence = _next_sequence
		_next_sequence += 1
		_states[note.id] = "MISSED"
		_records[note.id] = rec
		_record_order.append(note.id)
		out.append(rec)
		judgement_made.emit(rec)
	if not out.is_empty():
		_recompute_stats()
	return out


# ---------------------------------------------------------------------------
# Derived state
# ---------------------------------------------------------------------------


func _apply_finger_match(rec: JudgementRecord) -> void:
	if rec.is_miss():
		rec.finger_match = OPVRTypes.FingerMatch.NOT_REQUIRED
		return
	var has_requirement: bool = (
		rec.required_hand_id != OPVRTypes.HandId.UNKNOWN
		and rec.required_finger_id != OPVRTypes.FingerId.UNKNOWN
	)
	if fingering_mode == OPVRTypes.FingeringMode.FREE or not has_requirement:
		rec.finger_match = OPVRTypes.FingerMatch.NOT_REQUIRED
	elif rec.hand_id == OPVRTypes.HandId.UNKNOWN or rec.finger_id == OPVRTypes.FingerId.UNKNOWN:
		rec.finger_match = OPVRTypes.FingerMatch.UNKNOWN
	elif rec.hand_id == rec.required_hand_id and rec.finger_id == rec.required_finger_id:
		rec.finger_match = OPVRTypes.FingerMatch.CORRECT
	else:
		rec.finger_match = OPVRTypes.FingerMatch.WRONG


func _recompute_stats() -> void:
	var perfect_count: int = 0
	var great_count: int = 0
	var good_count: int = 0
	var miss_count: int = 0
	var wrong_finger_count: int = 0
	var provisional_count: int = 0
	var confirmed_hit_count: int = 0
	var pending_count: int = 0
	var weight_sum: float = 0.0
	var ordered: Array[JudgementRecord] = []

	for note_id in _record_order:
		var rec: JudgementRecord = _records[note_id]
		ordered.append(rec)
		_apply_finger_match(rec)
		var timing_weight: float = 0.0
		match rec.grade:
			OPVRTypes.JudgementGrade.PERFECT:
				timing_weight = TIMING_WEIGHTS[OPVRTypes.JudgementGrade.PERFECT]
				perfect_count += 1
			OPVRTypes.JudgementGrade.GREAT:
				timing_weight = TIMING_WEIGHTS[OPVRTypes.JudgementGrade.GREAT]
				great_count += 1
			OPVRTypes.JudgementGrade.GOOD:
				timing_weight = TIMING_WEIGHTS[OPVRTypes.JudgementGrade.GOOD]
				good_count += 1
			OPVRTypes.JudgementGrade.MISS:
				timing_weight = 0.0
				miss_count += 1
			_:
				timing_weight = 0.0
		var finger_weight: float = 1.0
		if (
			fingering_mode == OPVRTypes.FingeringMode.GUIDANCE
			and rec.finger_match == OPVRTypes.FingerMatch.WRONG
		):
			finger_weight = WRONG_FINGER_WEIGHT
		rec.timing_weight = timing_weight
		rec.finger_weight = finger_weight
		rec.weight = timing_weight * finger_weight
		weight_sum += rec.weight
		if rec.is_hit():
			if rec.finger_match == OPVRTypes.FingerMatch.WRONG:
				wrong_finger_count += 1
			if rec.provisional and not rec.confirmed:
				provisional_count += 1
			if rec.confirmed:
				confirmed_hit_count += 1

	for note_id in _states.keys():
		if str(_states[note_id]) == "PENDING":
			pending_count += 1

	# Combo follows hit order (judged_at_us, then sequence).
	ordered.sort_custom(
		func(a: JudgementRecord, b: JudgementRecord) -> bool:
			if a.judged_at_us == b.judged_at_us:
				return a.sequence < b.sequence
			return a.judged_at_us < b.judged_at_us
	)
	var combo: int = 0
	var max_combo: int = 0
	for rec in ordered:
		var breaks_combo: bool = (
			rec.is_miss()
			or (
				fingering_mode == OPVRTypes.FingeringMode.GUIDANCE
				and rec.finger_match == OPVRTypes.FingerMatch.WRONG
			)
		)
		if breaks_combo:
			combo = 0
		else:
			combo += 1
			max_combo = maxi(max_combo, combo)

	var judged_count: int = ordered.size()
	_stats = {
		"judged_count": judged_count,
		"pending_count": pending_count,
		"total_notes": _states.size(),
		"combo": combo,
		"max_combo": max_combo,
		"accuracy": (weight_sum / float(judged_count)) if judged_count > 0 else 0.0,
		"total_score": int(round(weight_sum * 100.0)),
		"perfect_count": perfect_count,
		"great_count": great_count,
		"good_count": good_count,
		"miss_count": miss_count,
		"wrong_finger_count": wrong_finger_count,
		"provisional_count": provisional_count,
		"confirmed_hit_count": confirmed_hit_count,
		"extra_note_count": _extra_note_count,
		"ignored_uncertain_count": _ignored_uncertain_count,
		"ignored_estimated_count": _ignored_estimated_count,
	}


func get_stats() -> Dictionary:
	return _stats.duplicate(true)


func get_record(note_id: int) -> JudgementRecord:
	return _records.get(note_id, null)


func get_records_in_order() -> Array[JudgementRecord]:
	var result: Array[JudgementRecord] = []
	for note_id in _record_order:
		result.append(_records[note_id])
	return result


func get_pending_note_ids() -> Array[int]:
	var result: Array[int] = []
	for note_id in _states.keys():
		if str(_states[note_id]) == "PENDING":
			result.append(int(note_id))
	result.sort()
	return result


func is_note_judged(note_id: int) -> bool:
	return _records.has(note_id)
