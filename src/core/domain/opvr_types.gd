class_name OPVRTypes
extends RefCounted
## Shared enumerations, identifiers and naming helpers for the OpenPianoVR core.
##
## Conventions used across the core:
## - Timestamps are monotonic microseconds (`Time.get_ticks_usec()` domain) unless
##   a provider documents another clock. All engines accept timestamps explicitly so
##   they stay deterministic and testable.
## - Positions are in metres. "Piano-local" coordinates: origin at the centre of the
##   keyboard on the top surface of the white keys at their front edge, +X = right
##   (higher pitches), +Z = towards the player, keys extend towards -Z, +Y = up.
## - Finger numbering is 1..5 = thumb, index, middle, ring, little (see docs).
## - Every finger event carries a hand identifier as well as a finger identifier.

enum HandId {
	UNKNOWN = 0,
	LEFT = 1,
	RIGHT = 2,
}

enum FingerId {
	UNKNOWN = 0,
	THUMB = 1,
	INDEX = 2,
	MIDDLE = 3,
	RING = 4,
	LITTLE = 5,
}

enum DetectionSource {
	UNKNOWN = 0,
	MIDI = 1,
	HAND_CONTACT = 2,
	VISUAL_KEY = 3,
	AUDIO = 4,
	VIRTUAL_KEY = 5,
}

enum DetectionStatus {
	INVALID = 0,
	UNCERTAIN = 1,
	ESTIMATED = 2,
	CONFIRMED = 3,
}

enum NoteEventType {
	NOTE_ON = 1,
	NOTE_OFF = 2,
	FINGER_ASSIGNED = 3,
	SUSTAIN_ON = 4,
	SUSTAIN_OFF = 5,
	CONTROL_CHANGE = 6,
	PITCH_BEND = 7,
}

enum JudgementGrade {
	NONE = 0,
	PERFECT = 1,
	GREAT = 2,
	GOOD = 3,
	MISS = 4,
}

enum FingerMatch {
	NOT_REQUIRED = 0,
	CORRECT = 1,
	WRONG = 2,
	UNKNOWN = 3,
}

enum SoundMode {
	VIRTUAL_PIANO = 1,
	PHYSICAL_PIANO = 2,
	HYBRID = 3,
}

enum FingeringMode {
	FREE = 1,
	GUIDANCE = 2,
}

enum PlayEnvironment {
	MR_PHYSICAL = 1,
	VR_VIRTUAL = 2,
	HYBRID_VR = 3,
}

enum Transport {
	UNKNOWN = 0,
	USB = 1,
	BLUETOOTH_LE = 2,
	VIRTUAL = 3,
	DESKTOP = 4,
}

const MIDI_NOTE_MIN := 0
const MIDI_NOTE_MAX := 127
const MIDI_MIDDLE_C := 60
const DEFAULT_VELOCITY := 80

## Chord/judgement/benchmark constants that are referenced by more than one module.
const US_PER_MS := 1000
const US_PER_SECOND := 1000000


static func hand_name(hand_id: int) -> String:
	match hand_id:
		HandId.LEFT:
			return "LeftHand"
		HandId.RIGHT:
			return "RightHand"
		_:
			return "UnknownHand"


static func finger_name(finger_id: int) -> String:
	match finger_id:
		FingerId.THUMB:
			return "Thumb"
		FingerId.INDEX:
			return "Index"
		FingerId.MIDDLE:
			return "Middle"
		FingerId.RING:
			return "Ring"
		FingerId.LITTLE:
			return "Little"
		_:
			return "UnknownFinger"


## Canonical label required by the product spec, e.g. "RightHand + Finger3".
static func finger_label(hand_id: int, finger_id: int) -> String:
	if hand_id == HandId.UNKNOWN or finger_id == FingerId.UNKNOWN:
		return "UnknownHand + UnknownFinger"
	return "%s + Finger%d" % [hand_name(hand_id), finger_id]


static func source_name(source: int) -> String:
	match source:
		DetectionSource.MIDI:
			return "MIDI"
		DetectionSource.HAND_CONTACT:
			return "HAND_CONTACT"
		DetectionSource.VISUAL_KEY:
			return "VISUAL_KEY"
		DetectionSource.AUDIO:
			return "AUDIO"
		DetectionSource.VIRTUAL_KEY:
			return "VIRTUAL_KEY"
		_:
			return "UNKNOWN"


static func status_name(status: int) -> String:
	match status:
		DetectionStatus.CONFIRMED:
			return "CONFIRMED"
		DetectionStatus.ESTIMATED:
			return "ESTIMATED"
		DetectionStatus.UNCERTAIN:
			return "UNCERTAIN"
		_:
			return "INVALID"


static func event_type_name(event_type: int) -> String:
	match event_type:
		NoteEventType.NOTE_ON:
			return "NOTE_ON"
		NoteEventType.NOTE_OFF:
			return "NOTE_OFF"
		NoteEventType.FINGER_ASSIGNED:
			return "FINGER_ASSIGNED"
		NoteEventType.SUSTAIN_ON:
			return "SUSTAIN_ON"
		NoteEventType.SUSTAIN_OFF:
			return "SUSTAIN_OFF"
		NoteEventType.CONTROL_CHANGE:
			return "CONTROL_CHANGE"
		NoteEventType.PITCH_BEND:
			return "PITCH_BEND"
		_:
			return "UNKNOWN"


static func grade_name(grade: int) -> String:
	match grade:
		JudgementGrade.PERFECT:
			return "PERFECT"
		JudgementGrade.GREAT:
			return "GREAT"
		JudgementGrade.GOOD:
			return "GOOD"
		JudgementGrade.MISS:
			return "MISS"
		_:
			return "NONE"


static func finger_match_name(match_value: int) -> String:
	match match_value:
		FingerMatch.CORRECT:
			return "CORRECT"
		FingerMatch.WRONG:
			return "WRONG"
		FingerMatch.UNKNOWN:
			return "UNKNOWN"
		FingerMatch.NOT_REQUIRED:
			return "NOT_REQUIRED"
		_:
			return "NOT_REQUIRED"


static func transport_name(transport: int) -> String:
	match transport:
		Transport.USB:
			return "usb"
		Transport.BLUETOOTH_LE:
			return "ble"
		Transport.VIRTUAL:
			return "virtual"
		Transport.DESKTOP:
			return "desktop"
		_:
			return "unknown"


## True for the five black-key pitch classes (C#, D#, F#, G#, A#).
static func is_black_key(midi_note: int) -> bool:
	var pc: int = posmod(midi_note, 12)
	return pc == 1 or pc == 3 or pc == 6 or pc == 8 or pc == 10


static func is_white_key(midi_note: int) -> bool:
	return not is_black_key(midi_note)


## Equal temperament frequency for a MIDI note (A4 = 440 Hz).
static func midi_to_hz(midi_note: float) -> float:
	return 440.0 * pow(2.0, (midi_note - 69.0) / 12.0)
