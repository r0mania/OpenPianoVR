class_name SensorFusionEngine
extends RefCounted
## Combines note detections from all recognition sources into an explicit, auditable
## event stream for gameplay and audio.
##
## Rules:
## 1. MIDI is authoritative whenever available. A MIDI Note On is always CONFIRMED.
##    It correlates with a pending hand-contact estimate for the same note inside the
##    correlation window, inherits its finger/hand, and supersedes the estimate.
## 2. A non-MIDI source can never self-confirm. Its onset is emitted as ESTIMATED
##    (or UNCERTAIN) immediately, without waiting for MIDI (low latency for no-MIDI play).
## 3. When an independent second source (VISUAL_KEY, AUDIO, ...) reports the same note
##    inside the correlation window, the note is promoted to CONFIRMED and a new event
##    with correlates_with_id pointing at the provisional event is emitted.
## 4. If a hand-contact estimate arrives shortly after a confirmed onset that lacks a
##    finger, a FINGER_ASSIGNED event is emitted instead of a duplicate note.
## 5. Releases never create phantom notes. A non-MIDI release is ignored while the
##    same note is held by a MIDI voice (MIDI is authoritative for key activation).
##
## All output events receive a monotonically increasing event_id.

# --- Policy (all times in microseconds) ---
## Window for correlating two onset detections for the same note.
var correlation_window_us: int = 120000
## Window after a confirmed onset (without finger) in which finger data is attached.
var finger_attach_window_us: int = 180000
## Number of independent, sufficiently confident non-MIDI sources needed to confirm.
var min_non_midi_sources_for_confirmation: int = 2
var allow_non_midi_confirmation: bool = true
## Minimum confidence for a detection to count as corroborating evidence.
var min_corroboration_confidence: float = 0.3

var _next_event_id: int = 1
## midi_note -> active MIDI voice dictionary
var _midi_voices: Dictionary = {}
## midi_note -> active provisional non-MIDI voice dictionary
var _provisional: Dictionary = {}


func reset() -> void:
	_next_event_id = 1
	_midi_voices.clear()
	_provisional.clear()


func get_provisional_count() -> int:
	return _provisional.size()


func get_midi_voice_count() -> int:
	return _midi_voices.size()


func is_midi_voice_active(midi_note: int) -> bool:
	return _midi_voices.has(midi_note)


func is_provisional_active(midi_note: int) -> bool:
	return _provisional.has(midi_note)


func _allocate_event_id() -> int:
	var value: int = _next_event_id
	_next_event_id += 1
	return value


func ingest_many(detections: Array) -> Array[NoteDetection]:
	var out: Array[NoteDetection] = []
	for detection in detections:
		if detection is NoteDetection:
			out.append_array(ingest(detection))
	return out


## Ingests one detection. Returns zero or more resolved output events.
func ingest(det: NoteDetection) -> Array[NoteDetection]:
	var out: Array[NoteDetection] = []
	if det == null:
		return out
	if det.midi_note < 0 or det.midi_note > 127:
		return out
	if det.status == OPVRTypes.DetectionStatus.INVALID:
		return out
	match det.event_type:
		OPVRTypes.NoteEventType.NOTE_ON:
			_on_note_on(det, out)
		OPVRTypes.NoteEventType.NOTE_OFF:
			_on_note_off(det, out)
		_:
			var passthrough: NoteDetection = det.clone()
			passthrough.event_id = _allocate_event_id()
			out.append(passthrough)
	return out


# ---------------------------------------------------------------------------
# Note On
# ---------------------------------------------------------------------------


func _on_note_on(det: NoteDetection, out: Array[NoteDetection]) -> void:
	if det.source == OPVRTypes.DetectionSource.MIDI:
		_on_midi_note_on(det, out)
	else:
		_on_non_midi_note_on(det, out)


func _on_midi_note_on(det: NoteDetection, out: Array[NoteDetection]) -> void:
	var note: int = det.midi_note
	var confirmed: NoteDetection = det.clone()
	confirmed.source = OPVRTypes.DetectionSource.MIDI
	confirmed.status = OPVRTypes.DetectionStatus.CONFIRMED
	confirmed.confidence = 1.0
	confirmed.event_type = OPVRTypes.NoteEventType.NOTE_ON
	confirmed.corroborating_sources = [OPVRTypes.DetectionSource.MIDI]
	var voice: Dictionary = {
		"on_event_id": 0,
		"on_timestamp_us": det.timestamp_us,
		"velocity": det.velocity,
		"finger_assigned": false,
		"hand_id": OPVRTypes.HandId.UNKNOWN,
		"finger_id": OPVRTypes.FingerId.UNKNOWN,
		"finger_confidence": 0.0,
		"finger_source": OPVRTypes.DetectionSource.UNKNOWN,
	}

	if _provisional.has(note):
		var prov: Dictionary = _provisional[note]
		var delta: int = det.timestamp_us - int(prov["timestamp_us"])
		if absi(delta) <= correlation_window_us:
			var all_sources: Array[int] = _merge_sources(
				prov["sources"], [OPVRTypes.DetectionSource.MIDI]
			)
			confirmed.correlates_with_id = int(prov["event_id"])
			confirmed.corroborating_sources = all_sources
			if (
				int(prov["hand_id"]) != OPVRTypes.HandId.UNKNOWN
				and int(prov["finger_id"]) != OPVRTypes.FingerId.UNKNOWN
			):
				confirmed.hand_id = int(prov["hand_id"])
				confirmed.finger_id = int(prov["finger_id"])
				confirmed.finger_confidence = float(prov["finger_confidence"])
				voice["finger_assigned"] = true
				voice["hand_id"] = confirmed.hand_id
				voice["finger_id"] = confirmed.finger_id
				voice["finger_confidence"] = confirmed.finger_confidence
				voice["finger_source"] = int(prov["finger_source"])
			confirmed.reason = "midi_confirmed"
		else:
			# Stale provisional for the same note: absorb it silently.
			confirmed.reason = "midi_note_on"
		_provisional.erase(note)
	else:
		confirmed.reason = "midi_note_on"

	confirmed.event_id = _allocate_event_id()
	voice["on_event_id"] = confirmed.event_id
	if _midi_voices.has(note):
		# A retrigger without an observed Note Off: keep the newest voice.
		_midi_voices.erase(note)
	_midi_voices[note] = voice
	out.append(confirmed)


func _on_non_midi_note_on(det: NoteDetection, out: Array[NoteDetection]) -> void:
	var note: int = det.midi_note
	var has_finger: bool = det.has_finger()

	# A MIDI voice is already holding this note.
	if _midi_voices.has(note):
		var voice: Dictionary = _midi_voices[note]
		if has_finger and not bool(voice["finger_assigned"]):
			var delta: int = det.timestamp_us - int(voice["on_timestamp_us"])
			if absi(delta) <= finger_attach_window_us:
				var assign := NoteDetection.new()
				assign.event_id = _allocate_event_id()
				assign.correlates_with_id = int(voice["on_event_id"])
				assign.timestamp_us = det.timestamp_us
				assign.midi_note = note
				assign.velocity = int(voice["velocity"])
				assign.event_type = OPVRTypes.NoteEventType.FINGER_ASSIGNED
				assign.source = det.source
				assign.status = OPVRTypes.DetectionStatus.CONFIRMED
				assign.confidence = det.confidence
				assign.hand_id = det.hand_id
				assign.finger_id = det.finger_id
				assign.finger_confidence = det.finger_confidence
				assign.key_index = det.key_index
				assign.source_id = det.source_id
				assign.reason = "finger_attached_to_midi"
				assign.corroborating_sources = _merge_sources(
					[OPVRTypes.DetectionSource.MIDI], [det.source]
				)
				voice["finger_assigned"] = true
				voice["hand_id"] = det.hand_id
				voice["finger_id"] = det.finger_id
				voice["finger_confidence"] = det.finger_confidence
				voice["finger_source"] = det.source
				out.append(assign)
		return

	# Merge into an existing provisional voice or create a new one.
	if _provisional.has(note):
		var prov: Dictionary = _provisional[note]
		var delta_us: int = det.timestamp_us - int(prov["timestamp_us"])
		if absi(delta_us) <= correlation_window_us:
			_merge_into_provisional(prov, det, out)
			return
		# The previous provisional note was never released and is stale: drop it and
		# treat this detection as a fresh onset.
		_provisional.erase(note)

	var initial_status: int = _non_midi_status(det)
	var initial_sources: Array[int] = [det.source]
	var initial_qualified: Array[int] = []
	if _qualifies_for_corroboration(det) and initial_status != OPVRTypes.DetectionStatus.UNCERTAIN:
		initial_qualified.append(det.source)
	var created: Dictionary = {
		"event_id": 0,
		"status": initial_status,
		"confidence": det.confidence,
		"timestamp_us": det.timestamp_us,
		"sources": initial_sources,
		"qualified_sources": initial_qualified,
		"hand_id": det.hand_id if has_finger else OPVRTypes.HandId.UNKNOWN,
		"finger_id": det.finger_id if has_finger else OPVRTypes.FingerId.UNKNOWN,
		"finger_confidence": det.finger_confidence if has_finger else 0.0,
		"finger_source": det.source if has_finger else OPVRTypes.DetectionSource.UNKNOWN,
		"key_index": det.key_index,
	}
	var output: NoteDetection = det.clone()
	output.event_id = _allocate_event_id()
	output.status = initial_status
	output.correlates_with_id = 0
	output.corroborating_sources = _merge_sources([det.source], [])
	if output.confidence <= 0.0:
		output.confidence = maxf(0.05, det.finger_confidence)
	created["event_id"] = output.event_id
	_provisional[note] = created
	out.append(output)


func _merge_into_provisional(
	prov: Dictionary, det: NoteDetection, out: Array[NoteDetection]
) -> void:
	var note: int = det.midi_note
	var sources: Array[int] = prov["sources"]
	var qualified: Array[int] = prov["qualified_sources"]
	var is_new_source: bool = not sources.has(det.source)
	var detection_qualified: bool = (
		_qualifies_for_corroboration(det)
		and _non_midi_status(det) != OPVRTypes.DetectionStatus.UNCERTAIN
	)
	prov["confidence"] = maxf(float(prov["confidence"]), det.confidence)
	if is_new_source:
		sources.append(det.source)
		if detection_qualified and not qualified.has(det.source):
			qualified.append(det.source)

	# Merge finger data (keep the higher-confidence finger; fill unknown fingers).
	var finger_changed: bool = false
	if det.has_finger():
		if int(prov["finger_id"]) == OPVRTypes.FingerId.UNKNOWN:
			prov["hand_id"] = det.hand_id
			prov["finger_id"] = det.finger_id
			prov["finger_confidence"] = det.finger_confidence
			prov["finger_source"] = det.source
			finger_changed = true
		elif det.finger_confidence > float(prov["finger_confidence"]) + 0.05:
			prov["hand_id"] = det.hand_id
			prov["finger_id"] = det.finger_id
			prov["finger_confidence"] = det.finger_confidence
			prov["finger_source"] = det.source
			finger_changed = true

	var previous_status: int = int(prov["status"])
	var can_confirm: bool = (
		allow_non_midi_confirmation
		and (int(prov["qualified_sources"].size()) >= min_non_midi_sources_for_confirmation)
	)
	if can_confirm and previous_status != OPVRTypes.DetectionStatus.CONFIRMED:
		var confirmed: NoteDetection = det.clone()
		confirmed.event_id = _allocate_event_id()
		confirmed.correlates_with_id = int(prov["event_id"])
		confirmed.event_type = OPVRTypes.NoteEventType.NOTE_ON
		confirmed.status = OPVRTypes.DetectionStatus.CONFIRMED
		confirmed.source = det.source
		confirmed.midi_note = note
		confirmed.timestamp_us = det.timestamp_us
		confirmed.confidence = clampf(float(prov["confidence"]) + 0.05, 0.0, 0.99)
		confirmed.hand_id = int(prov["hand_id"])
		confirmed.finger_id = int(prov["finger_id"])
		confirmed.finger_confidence = float(prov["finger_confidence"])
		confirmed.key_index = (
			int(prov["key_index"]) if int(prov["key_index"]) >= 0 else det.key_index
		)
		confirmed.corroborating_sources = _merge_sources(prov["qualified_sources"], [])
		confirmed.reason = "non_midi_corroboration"
		prov["event_id"] = confirmed.event_id
		prov["status"] = OPVRTypes.DetectionStatus.CONFIRMED
		prov["timestamp_us"] = det.timestamp_us
		out.append(confirmed)
		return

	if finger_changed:
		# Same provisional note, newly learned finger: emit an explicit attachment.
		var assign := NoteDetection.new()
		assign.event_id = _allocate_event_id()
		assign.correlates_with_id = int(prov["event_id"])
		assign.timestamp_us = det.timestamp_us
		assign.midi_note = note
		assign.event_type = OPVRTypes.NoteEventType.FINGER_ASSIGNED
		assign.source = det.source
		assign.status = previous_status
		assign.confidence = det.finger_confidence
		assign.hand_id = int(prov["hand_id"])
		assign.finger_id = int(prov["finger_id"])
		assign.finger_confidence = float(prov["finger_confidence"])
		assign.key_index = int(prov["key_index"])
		assign.reason = "finger_attached_to_estimate"
		assign.corroborating_sources = _merge_sources(sources, [])
		out.append(assign)


func _on_note_off(det: NoteDetection, out: Array[NoteDetection]) -> void:
	var note: int = det.midi_note
	if det.source == OPVRTypes.DetectionSource.MIDI:
		if not _midi_voices.has(note):
			return
		var voice: Dictionary = _midi_voices[note]
		var released: NoteDetection = det.clone()
		released.event_id = _allocate_event_id()
		released.source = OPVRTypes.DetectionSource.MIDI
		released.status = OPVRTypes.DetectionStatus.CONFIRMED
		released.confidence = 1.0
		released.event_type = OPVRTypes.NoteEventType.NOTE_OFF
		released.velocity = 0
		released.correlates_with_id = int(voice["on_event_id"])
		released.hand_id = int(voice["hand_id"])
		released.finger_id = int(voice["finger_id"])
		released.finger_confidence = float(voice["finger_confidence"])
		var sources: Array[int] = [OPVRTypes.DetectionSource.MIDI]
		if (
			bool(voice["finger_assigned"])
			and int(voice["finger_source"]) != OPVRTypes.DetectionSource.UNKNOWN
		):
			sources = _merge_sources(sources, [int(voice["finger_source"])])
		released.corroborating_sources = sources
		released.reason = det.reason if not det.reason.is_empty() else "midi_note_off"
		_midi_voices.erase(note)
		_provisional.erase(note)
		out.append(released)
		return

	# Non-MIDI release.
	if _midi_voices.has(note):
		# MIDI is authoritative for the held note; ignore hand/audio releases.
		return
	if not _provisional.has(note):
		return
	var prov: Dictionary = _provisional[note]
	var sources: Array[int] = prov["sources"]
	if not sources.has(det.source):
		return
	var release := det.clone()
	release.event_id = _allocate_event_id()
	release.event_type = OPVRTypes.NoteEventType.NOTE_OFF
	release.correlates_with_id = int(prov["event_id"])
	release.hand_id = int(prov["hand_id"])
	release.finger_id = int(prov["finger_id"])
	release.finger_confidence = float(prov["finger_confidence"])
	release.key_index = int(prov["key_index"]) if int(prov["key_index"]) >= 0 else det.key_index
	release.velocity = 0
	release.corroborating_sources = _merge_sources(prov["qualified_sources"], [])
	if det.status == OPVRTypes.DetectionStatus.UNCERTAIN:
		release.status = OPVRTypes.DetectionStatus.UNCERTAIN
	elif int(prov["status"]) == OPVRTypes.DetectionStatus.CONFIRMED:
		release.status = OPVRTypes.DetectionStatus.CONFIRMED
	elif (
		det.status == OPVRTypes.DetectionStatus.ESTIMATED
		or det.status == OPVRTypes.DetectionStatus.CONFIRMED
	):
		release.status = OPVRTypes.DetectionStatus.ESTIMATED
	else:
		release.status = det.status
	_provisional.erase(note)
	out.append(release)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


func _non_midi_status(det: NoteDetection) -> int:
	# Non-MIDI sources cannot self-confirm; cap incoming status at ESTIMATED.
	if det.status == OPVRTypes.DetectionStatus.UNCERTAIN:
		return OPVRTypes.DetectionStatus.UNCERTAIN
	return OPVRTypes.DetectionStatus.ESTIMATED


func _qualifies_for_corroboration(det: NoteDetection) -> bool:
	if det.confidence < min_corroboration_confidence:
		return false
	if det.source == OPVRTypes.DetectionSource.UNKNOWN:
		return false
	return true


static func _merge_sources(a: Array, b: Array) -> Array[int]:
	var result: Array[int] = []
	for value in a:
		var source: int = int(value)
		if not result.has(source):
			result.append(source)
	for value in b:
		var source: int = int(value)
		if not result.has(source):
			result.append(source)
	return result
