class_name Metronome
extends RefCounted
## Pure beat-grid generator for practice tempo cues.
##
## The grid is anchored at `grid_origin_us` (beat 0). Beat `index` occurs at
## origin + round(index * 60_000_000 / bpm) microseconds. Beat 0, beats_per_bar,
## 2*beats_per_bar, ... are accented (bar downbeats). The class is stateless with
## respect to playback: callers query ranges with `beats_between()`, which makes it
## trivial to combine with looping or speed changes.

const MIN_BPM := 20.0
const MAX_BPM := 320.0
const US_PER_MINUTE := 60000000.0

var bpm: float = 120.0
var beats_per_bar: int = 4
## Song-time position of beat index 0 (microseconds).
var grid_origin_us: int = 0
var enabled: bool = true


func _init(p_bpm: float = 120.0, p_beats_per_bar: int = 4, p_origin_us: int = 0) -> void:
	set_bpm(p_bpm)
	beats_per_bar = clampi(p_beats_per_bar, 1, 32)
	grid_origin_us = p_origin_us


func set_bpm(value: float) -> void:
	if is_nan(value) or is_inf(value):
		return
	bpm = clampf(value, MIN_BPM, MAX_BPM)


func beat_interval_us() -> float:
	return US_PER_MINUTE / bpm


## Returns beats whose song time lies in (from_exclusive_us, to_inclusive_us].
## Each entry: { index, bar_index, beat_in_bar, time_us, accent }.
func beats_between(from_exclusive_us: int, to_inclusive_us: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not enabled or to_inclusive_us <= from_exclusive_us:
		return out
	var interval: float = beat_interval_us()
	var rel_from: float = float(from_exclusive_us - grid_origin_us)
	var rel_to: float = float(to_inclusive_us - grid_origin_us)
	var first_index: int = int(floorf(rel_from / interval)) + 1
	var last_index: int = int(floorf(rel_to / interval))
	if first_index < 0:
		first_index = 0
	var bar_length: int = maxi(1, beats_per_bar)
	for index in range(first_index, last_index + 1):
		var time_us: int = grid_origin_us + int(round(float(index) * interval))
		if time_us <= from_exclusive_us or time_us > to_inclusive_us:
			continue
		(
			out
			. append(
				{
					"index": index,
					"bar_index": int(float(index) / float(bar_length)),
					"beat_in_bar": index % bar_length,
					"time_us": time_us,
					"accent": (index % bar_length) == 0,
				}
			)
		)
	return out
