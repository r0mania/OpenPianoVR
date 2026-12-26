class_name DemoScore
extends RefCounted
## Built-in demo sequence for the vertical slice: the opening of "Ode to Joy"
## (Beethoven, 1824 - public domain) harmonised with simple left-hand bass notes.
## All notes are inside C3..C6 (25-key minimum layout). Fingerings are the score's
## guidance fingerings (right hand C-position, left hand bass).

const RIGHT: int = OPVRTypes.HandId.RIGHT
const LEFT: int = OPVRTypes.HandId.LEFT
const BEAT_US := 500000
const SONG_START_US := 4000000


static func build_timeline() -> MusicalTimeline:
	var entries: Array = []
	# [midi_note, finger_id] on a 0.5 s beat grid starting at 4.0 s.
	var melody: Array = [
		[64, 3],
		[64, 3],
		[65, 4],
		[67, 5],  # E E F G
		[67, 5],
		[65, 4],
		[64, 3],
		[62, 2],  # G F E D
		[60, 1],
		[60, 1],
		[62, 2],
		[64, 3],  # C C D E
		[64, 3],
		[62, 2],
		[62, 2],
		[60, 1],  # E D D C
	]
	for i in range(melody.size()):
		(
			entries
			. append(
				{
					"midi_note": int(melody[i][0]),
					"start_us": SONG_START_US + i * BEAT_US,
					"duration_us": 420000,
					"hand_id": RIGHT,
					"finger_id": int(melody[i][1]),
					"velocity": 84,
				}
			)
		)
	# Left-hand bass: [midi_note, finger_id, start_seconds]
	var bass: Array = [
		[48, 5, 4.0],  # C3
		[55, 1, 5.0],  # G3
		[48, 5, 6.0],
		[55, 1, 7.0],
		[48, 5, 8.0],
		[53, 4, 9.0],  # F3
		[55, 1, 10.0],
		[48, 5, 11.0],
	]
	for item in bass:
		(
			entries
			. append(
				{
					"midi_note": int(item[0]),
					"start_us": int(round(float(item[2]) * 1000000.0)),
					"duration_us": 850000,
					"hand_id": LEFT,
					"finger_id": int(item[1]),
					"velocity": 70,
				}
			)
		)
	return MusicalTimeline.from_note_list(entries, "Ode to Joy (demo excerpt, public domain)")
