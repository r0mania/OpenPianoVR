class_name MusicalTimeline
extends RefCounted
## Ordered collection of ScoreNotes on an absolute microsecond timeline.

var title: String = ""
var notes: Array[ScoreNote] = []


func add_note(note: ScoreNote) -> void:
	notes.append(note)


## Sorts notes by start time then pitch and assigns stable ids where missing.
## Ids are unique within the timeline.
func finalize() -> void:
	for note in notes:
		if note.duration_us < 0:
			note.duration_us = 0
	notes.sort_custom(
		func(a: ScoreNote, b: ScoreNote) -> bool:
			if a.start_us == b.start_us:
				if a.midi_note == b.midi_note:
					return a.id < b.id
				return a.midi_note < b.midi_note
			return a.start_us < b.start_us
	)
	var used_ids: Dictionary = {}
	for note in notes:
		if note.id <= 0 or used_ids.has(note.id):
			var max_id: int = 0
			for existing in used_ids.keys():
				max_id = maxi(max_id, int(existing))
			note.id = max_id + 1
		used_ids[note.id] = true


func note_count() -> int:
	return notes.size()


func duration_us() -> int:
	var end: int = 0
	for note in notes:
		end = maxi(end, note.end_us())
	return end


func get_note(note_id: int) -> ScoreNote:
	for note in notes:
		if note.id == note_id:
			return note
	return null


func notes_starting_between(from_us: int, to_us: int) -> Array[ScoreNote]:
	var result: Array[ScoreNote] = []
	for note in notes:
		if note.start_us >= from_us and note.start_us <= to_us:
			result.append(note)
	return result


func get_midi_range() -> Vector2i:
	if notes.is_empty():
		return Vector2i(0, 0)
	var low: int = 127
	var high: int = 0
	for note in notes:
		low = mini(low, note.midi_note)
		high = maxi(high, note.midi_note)
	return Vector2i(low, high)


## Builds a timeline from dictionaries:
## { "midi_note": int, "start_us": int, "duration_us": int,
##   "hand_id": int (optional), "finger_id": int (optional), "velocity": int (optional) }
static func from_note_list(entries: Array, p_title: String = "") -> MusicalTimeline:
	var timeline := MusicalTimeline.new()
	timeline.title = p_title
	for entry in entries:
		if entry is Dictionary:
			timeline.add_note(ScoreNote.from_dict(entry))
	timeline.finalize()
	return timeline


func to_dict() -> Dictionary:
	var note_dicts: Array = []
	for note in notes:
		note_dicts.append(note.to_dict())
	return {"title": title, "notes": note_dicts}


static func from_dict(data: Dictionary) -> MusicalTimeline:
	var timeline := MusicalTimeline.new()
	timeline.title = str(data.get("title", ""))
	var raw_notes: Variant = data.get("notes", [])
	if raw_notes is Array:
		for entry in raw_notes:
			if entry is Dictionary:
				timeline.add_note(ScoreNote.from_dict(entry))
	timeline.finalize()
	return timeline


## Returns validation warnings for timeline consistency (empty = clean).
func validate() -> PackedStringArray:
	var warnings := PackedStringArray()
	var ids: Dictionary = {}
	for note in notes:
		if note.midi_note < 0 or note.midi_note > 127:
			warnings.append("Note %d has invalid MIDI pitch %d." % [note.id, note.midi_note])
		if note.duration_us < 0:
			warnings.append("Note %d has negative duration." % note.id)
		if ids.has(note.id):
			warnings.append("Duplicate note id %d." % note.id)
		ids[note.id] = true
	return warnings
