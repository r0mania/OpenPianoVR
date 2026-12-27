extends SceneTree
## Simulation-based MIDI vs hand-contact parity benchmark (headless, deterministic).
##
## Run:  godot --headless --xr-mode off --path . --script res://tools/parity_benchmark.gd [-- --check] [-- --json]
##
## This harness drives the REAL core engines (MidiParser + MidiInputEngine,
## PianoContactRecognitionEngine, SensorFusionEngine, GameplayEngine) with synthetic
## performances of one 46-note score (including black keys). It is a SIMULATION benchmark for regression and
## pipeline parity only. It is NOT hardware validation and must never be quoted as
## measured Quest 3 / PICO 4 Ultra hand-tracking accuracy or latency.
##
## Modes:
##   midi_only      raw MIDI bytes at (human offset + 3 ms transport) -> F1 1.0 expected
##   hand_contact   synthetic 60 Hz fingertip trajectories (clean) -> contact -> fusion
##   hand_noisy     same + 1-1.5 mm Gaussian tracking jitter, 3% dropped frames and one
##                  67 ms tracking blackout (within the 80 ms occlusion grace window)
##   hand_stress    same + 2.5-3 mm jitter, 8% dropped frames and one 117 ms blackout
##                  (exceeds the 80 ms grace: demonstrates uncertain release + re-press)
##   midi_plus_hand MIDI bytes + clean hand trajectory through one fusion instance
##                  (tests confirmation correlation and finger attachment)
##
## Metrics follow docs/TECHNICAL_REQUIREMENTS.md §5 / PIANO_RECOGNITION_RESEARCH.md:
## onset F1@±50 ms (from fused canonical onsets vs score), timing bias/MAE/P95,
## finger top-1 (guidance mode with required finger = simulated finger), chord exact,
## false activations per 100 notes, extras/misses.

const FRAME_US := 16667  # 60 Hz-like simulation frame
const SIM_END_US := 20000000
const MIDI_LATENCY_US := 3000
const HUMAN_JITTER_SIGMA_US := 10000.0
const HUMAN_JITTER_CLAMP_US := 30000
const MATCH_WINDOW_US := 50000
const CHORD_EXTRA_WINDOW_US := 80000
const APPROACH_US := 80000
const LIFT_US := 40000
const HOVER_M := 0.035
const CONTACT_M := 0.0015
const RELEASE_M := 0.060
const FINGER_L: int = OPVRTypes.HandId.LEFT
const FINGER_R: int = OPVRTypes.HandId.RIGHT

## Synthetic tracking-noise profiles. The blackout begins at ~9.35 s, during the first
## held chord (C major, 9.0-9.8 s); frame index 561 * 16667 us.
const TRACKING_CLEAN := {
	"jitter_x_m": 0.0, "jitter_y_m": 0.0, "drop_rate": 0.0, "blackout_frames": 0
}
const TRACKING_NOISY := {
	"jitter_x_m": 0.0010, "jitter_y_m": 0.0015, "drop_rate": 0.03, "blackout_frames": 4
}
const TRACKING_STRESS := {
	"jitter_x_m": 0.0025, "jitter_y_m": 0.0030, "drop_rate": 0.08, "blackout_frames": 7
}
const BLACKOUT_START_FRAME := 561

var _profile: PianoProfile
var _layout: Array[KeyGeometry]


func _init() -> void:
	_profile = PianoProfile.new()
	_layout = PianoCalibrationEngine.build_layout(_profile)
	var timeline: MusicalTimeline = _build_timeline()
	var perf: Dictionary = _build_performance_times(timeline)
	var results: Array[Dictionary] = []
	results.append(_run_midi_only(timeline, perf))
	results.append(
		_run_hand_only(
			timeline, perf, TRACKING_CLEAN, "Hand contact clean (60 Hz synthetic fingertips)"
		)
	)
	results.append(
		_run_hand_only(
			timeline,
			perf,
			TRACKING_NOISY,
			"Hand contact noisy (jitter, 3% drops, 67 ms blackout in grace)"
		)
	)
	results.append(
		_run_hand_only(
			timeline,
			perf,
			TRACKING_STRESS,
			"Hand contact stress (jitter, 8% drops, 117 ms blackout beyond grace)"
		)
	)
	results.append(_run_combined(timeline, perf))
	print(_format_report(timeline, results))
	var check: bool = OS.get_cmdline_user_args().has("--check")
	if check:
		var failed: int = _check_thresholds(results)
		if failed > 0:
			print("PARITY BENCHMARK CHECK: FAILED (%d threshold violation(s))" % failed)
			quit(1)
			return
		print("PARITY BENCHMARK CHECK: PASS")
	quit(0)


# ---------------------------------------------------------------------------
# Benchmark score (46 notes): scale, fast passage, chords, repeated notes, LH chords,
# black-key passage
# ---------------------------------------------------------------------------


func _entry(midi: int, start_s: float, dur_s: float, hand: int, finger: int) -> Dictionary:
	return {
		"midi_note": midi,
		"start_us": int(round(start_s * 1000000.0)),
		"duration_us": int(round(dur_s * 1000000.0)),
		"hand_id": hand,
		"finger_id": finger,
		"velocity": 84,
	}


func _build_timeline() -> MusicalTimeline:
	var e: Array = []
	# A. Right-hand ascending C major scale, 0.5 s spacing (8 notes).
	var a_scale: Array = [
		[60, 2.0, 1],
		[62, 2.5, 2],
		[64, 3.0, 3],
		[65, 3.5, 4],
		[67, 4.0, 5],
		[69, 4.5, 1],
		[71, 5.0, 2],
		[72, 5.5, 3],
	]
	for item in a_scale:
		e.append(_entry(item[0], item[1], 0.35, FINGER_R, item[2]))
	# B. Fast descending passage, 0.25 s spacing (8 notes, 120 BPM eighths).
	var b_fast: Array = [
		[72, 6.25, 3],
		[71, 6.5, 2],
		[69, 6.75, 1],
		[67, 7.0, 2],
		[65, 7.25, 3],
		[64, 7.5, 2],
		[62, 7.75, 1],
		[60, 8.0, 2],
	]
	for item in b_fast:
		e.append(_entry(item[0], item[1], 0.2, FINGER_R, item[2]))
	# C. Chords with left-hand bass (0.8 s, 1.25 s spacing).
	#    C major: C4 E4 G4 + C3
	e.append(_entry(60, 9.0, 0.8, FINGER_R, 1))
	e.append(_entry(64, 9.0, 0.8, FINGER_R, 3))
	e.append(_entry(67, 9.0, 0.8, FINGER_R, 5))
	e.append(_entry(48, 9.0, 0.8, FINGER_L, 5))
	#    F major: F4 A4 C5 + F3
	e.append(_entry(65, 10.25, 0.8, FINGER_R, 1))
	e.append(_entry(69, 10.25, 0.8, FINGER_R, 3))
	e.append(_entry(72, 10.25, 0.8, FINGER_R, 5))
	e.append(_entry(53, 10.25, 0.8, FINGER_L, 4))
	#    G major: G4 B4 D5 + G3
	e.append(_entry(67, 11.5, 0.8, FINGER_R, 1))
	e.append(_entry(71, 11.5, 0.8, FINGER_R, 3))
	e.append(_entry(74, 11.5, 0.8, FINGER_R, 5))
	e.append(_entry(55, 11.5, 0.8, FINGER_L, 1))
	#    C major 4-note: C4 E4 G4 C5 + C3
	e.append(_entry(60, 12.75, 0.8, FINGER_R, 1))
	e.append(_entry(64, 12.75, 0.8, FINGER_R, 2))
	e.append(_entry(67, 12.75, 0.8, FINGER_R, 4))
	e.append(_entry(72, 12.75, 0.8, FINGER_R, 5))
	e.append(_entry(48, 12.75, 0.8, FINGER_L, 5))
	# D. Repeated C4 notes, 0.25 s spacing, alternating fingers (4 notes).
	var d_repeat: Array = [[14.0, 3], [14.25, 2], [14.5, 3], [14.75, 2]]
	for item in d_repeat:
		e.append(_entry(60, item[0], 0.18, FINGER_R, item[1]))
	# E. Left-hand two-note chords (4 notes).
	e.append(_entry(48, 15.5, 0.8, FINGER_L, 5))
	e.append(_entry(55, 15.5, 0.8, FINGER_L, 1))
	e.append(_entry(50, 16.5, 0.8, FINGER_L, 4))
	e.append(_entry(57, 16.5, 0.8, FINGER_L, 2))
	# F. Black-key passage (C#4 D#4 F#4 G#4 A#4), 0.25 s spacing (5 notes).
	var f_black: Array = [
		[61, 17.5, 2], [63, 17.75, 3], [66, 18.0, 4], [68, 18.25, 5], [70, 18.5, 4]
	]
	for item in f_black:
		e.append(_entry(item[0], item[1], 0.2, FINGER_R, item[2]))
	var timeline: MusicalTimeline = MusicalTimeline.from_note_list(e, "simulated parity benchmark")
	return timeline


## Deterministic human timing offsets per note (same for every mode), in microseconds.
func _build_performance_times(timeline: MusicalTimeline) -> Dictionary:
	var perf_on: Dictionary = {}
	var perf_off: Dictionary = {}
	for note in timeline.notes:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261227 + note.id * 7919
		var offset: float = clampf(
			rng.randfn(0.0, HUMAN_JITTER_SIGMA_US),
			-float(HUMAN_JITTER_CLAMP_US),
			float(HUMAN_JITTER_CLAMP_US)
		)
		perf_on[note.id] = note.start_us + int(round(offset))
		perf_off[note.id] = int(perf_on[note.id]) + note.duration_us
	return {"on": perf_on, "off": perf_off}


# ---------------------------------------------------------------------------
# Mode 1: MIDI bytes only
# ---------------------------------------------------------------------------


func _run_midi_only(timeline: MusicalTimeline, perf: Dictionary) -> Dictionary:
	var engine := MidiInputEngine.new()
	var fusion := SensorFusionEngine.new()
	var gameplay := GameplayEngine.new()
	gameplay.setup(timeline, OPVRTypes.FingeringMode.GUIDANCE)
	var fused_events: Array[NoteDetection] = []
	var on_cb := func(det: NoteDetection) -> void:
		_route_detection(det, fusion, gameplay, fused_events)
	engine.note_on.connect(on_cb)
	engine.note_off.connect(on_cb)
	var midi_events: Array[Dictionary] = _build_midi_events(timeline, perf)
	var next_event: int = 0
	var total_frames: int = _frame_count()
	for fi in range(total_frames):
		var t: int = fi * FRAME_US
		while next_event < midi_events.size() and int(midi_events[next_event]["time_us"]) <= t:
			var ev: Dictionary = midi_events[next_event]
			next_event += 1
			engine.ingest_raw_bytes(ev["bytes"] as PackedByteArray, int(ev["time_us"]))
		gameplay.advance_to(t)
	return _evaluate(
		"MIDI bytes only (ideal +3 ms latency, human jitter)",
		timeline,
		gameplay,
		fused_events,
		false
	)


func _build_midi_events(timeline: MusicalTimeline, perf: Dictionary) -> Array[Dictionary]:
	var perf_on: Dictionary = perf["on"]
	var perf_off: Dictionary = perf["off"]
	var events: Array[Dictionary] = []
	for note in timeline.notes:
		var on_t: int = int(perf_on[note.id]) + MIDI_LATENCY_US
		var off_t: int = int(perf_off[note.id]) + MIDI_LATENCY_US
		events.append({"time_us": on_t, "bytes": PackedByteArray([0x90, note.midi_note, 90])})
		events.append({"time_us": off_t, "bytes": PackedByteArray([0x80, note.midi_note, 0])})
	events.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["time_us"]) == int(b["time_us"]):
				return (
					int((a["bytes"] as PackedByteArray)[0])
					< int((b["bytes"] as PackedByteArray)[0])
				)
			return int(a["time_us"]) < int(b["time_us"])
	)
	return events


# ---------------------------------------------------------------------------
# Mode 2/3: Synthetic hand-contact trajectories
# ---------------------------------------------------------------------------


func _run_hand_only(
	timeline: MusicalTimeline, perf: Dictionary, tracking: Dictionary, title: String
) -> Dictionary:
	var contact := PianoContactRecognitionEngine.new()
	contact.configure(_profile, _layout)
	var fusion := SensorFusionEngine.new()
	var gameplay := GameplayEngine.new()
	gameplay.setup(timeline, OPVRTypes.FingeringMode.GUIDANCE)
	var fused_events: Array[NoteDetection] = []
	var noisy: bool = float(tracking["drop_rate"]) > 0.0 or int(tracking["blackout_frames"]) > 0
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 998877
	var total_frames: int = _frame_count()
	var blackout_frames: int = int(tracking["blackout_frames"])
	for fi in range(total_frames):
		var t: int = fi * FRAME_US
		var frame: HandFrame
		if noisy:
			var in_blackout: bool = (
				blackout_frames > 0
				and fi >= BLACKOUT_START_FRAME
				and fi < BLACKOUT_START_FRAME + blackout_frames
			)
			var dropped: bool = in_blackout or noise_rng.randf() < float(tracking["drop_rate"])
			if dropped:
				frame = HandFrame.new()
				frame.timestamp_us = t
			else:
				frame = _build_hand_frame(timeline, perf, t, noise_rng, tracking)
		else:
			frame = _build_hand_frame(timeline, perf, t, null, tracking)
		var contact_events: Array[NoteDetection] = contact.evaluate(frame, t)
		var fused: Array[NoteDetection] = fusion.ingest_many(contact_events)
		for ev in fused:
			fused_events.append(ev)
			gameplay.process_detection(ev)
		gameplay.advance_to(t)
	return _evaluate(title, timeline, gameplay, fused_events, true)


func _clearance_at(note: ScoreNote, perf: Dictionary, t: int) -> float:
	var on_t: int = int((perf["on"] as Dictionary)[note.id])
	var off_t: int = int((perf["off"] as Dictionary)[note.id])
	var approach_start: int = on_t - APPROACH_US
	if t < approach_start:
		return -1.0
	if t < on_t:
		return lerpf(HOVER_M, CONTACT_M, float(t - approach_start) / float(APPROACH_US))
	if t < off_t:
		return CONTACT_M
	if t < off_t + LIFT_US:
		return lerpf(CONTACT_M, RELEASE_M, float(t - off_t) / float(LIFT_US))
	return -1.0


func _build_hand_frame(
	timeline: MusicalTimeline,
	perf: Dictionary,
	t: int,
	noise_rng: RandomNumberGenerator,
	tracking: Dictionary = TRACKING_CLEAN
) -> HandFrame:
	var frame := HandFrame.new()
	frame.timestamp_us = t
	var hands: Dictionary = {}
	for note in timeline.notes:
		var clearance: float = _clearance_at(note, perf, t)
		if clearance < 0.0:
			continue
		var key: KeyGeometry = PianoCalibrationEngine.find_key_by_midi(_layout, note.midi_note)
		var z: float = key.center_z() if key.is_black else -0.04
		var tip := Vector3(key.center_x(), key.top_y + clearance, z)
		if noise_rng != null:
			tip.x += noise_rng.randfn(0.0, float(tracking["jitter_x_m"]))
			tip.y += noise_rng.randfn(0.0, float(tracking["jitter_y_m"]))
		if not hands.has(note.hand_id):
			var hand := NormalizedHand.new(note.hand_id, t)
			hand.tracked = true
			hands[note.hand_id] = hand
		(hands[note.hand_id] as NormalizedHand).set_fingertip(note.finger_id, tip)
	for hand_key in hands.keys():
		frame.set_hand(hands[hand_key])
	return frame


# ---------------------------------------------------------------------------
# Mode 4: MIDI + clean hand contact through one fusion instance
# ---------------------------------------------------------------------------


func _run_combined(timeline: MusicalTimeline, perf: Dictionary) -> Dictionary:
	var contact := PianoContactRecognitionEngine.new()
	contact.configure(_profile, _layout)
	var engine := MidiInputEngine.new()
	var fusion := SensorFusionEngine.new()
	var gameplay := GameplayEngine.new()
	gameplay.setup(timeline, OPVRTypes.FingeringMode.GUIDANCE)
	var fused_events: Array[NoteDetection] = []
	var on_cb := func(det: NoteDetection) -> void:
		_route_detection(det, fusion, gameplay, fused_events)
	engine.note_on.connect(on_cb)
	engine.note_off.connect(on_cb)
	var midi_events: Array[Dictionary] = _build_midi_events(timeline, perf)
	var next_event: int = 0
	var total_frames: int = _frame_count()
	for fi in range(total_frames):
		var t: int = fi * FRAME_US
		while next_event < midi_events.size() and int(midi_events[next_event]["time_us"]) <= t:
			var ev: Dictionary = midi_events[next_event]
			next_event += 1
			engine.ingest_raw_bytes(ev["bytes"] as PackedByteArray, int(ev["time_us"]))
		var frame: HandFrame = _build_hand_frame(timeline, perf, t, null, TRACKING_CLEAN)
		var contact_events: Array[NoteDetection] = contact.evaluate(frame, t)
		var fused: Array[NoteDetection] = fusion.ingest_many(contact_events)
		for out_ev in fused:
			fused_events.append(out_ev)
			gameplay.process_detection(out_ev)
		gameplay.advance_to(t)
	return _evaluate(
		"MIDI + hand contact (one fusion: confirmation + finger attach)",
		timeline,
		gameplay,
		fused_events,
		true
	)


func _frame_count() -> int:
	return int(ceil(float(SIM_END_US) / float(FRAME_US))) + 1


func _route_detection(
	det: NoteDetection,
	fusion: SensorFusionEngine,
	gameplay: GameplayEngine,
	fused_events: Array[NoteDetection]
) -> void:
	var fused: Array[NoteDetection] = fusion.ingest(det)
	for ev in fused:
		fused_events.append(ev)
		gameplay.process_detection(ev)


# ---------------------------------------------------------------------------
# Metrics
# ---------------------------------------------------------------------------


func _evaluate(
	title: String,
	timeline: MusicalTimeline,
	gameplay: GameplayEngine,
	fused_events: Array[NoteDetection],
	has_finger_data: bool
) -> Dictionary:
	# Canonical predicted onsets: merge confirmation upgrades into the first event of a chain.
	var canonical: Array[Dictionary] = []
	var by_event_id: Dictionary = {}
	for ev in fused_events:
		if ev.event_type != OPVRTypes.NoteEventType.NOTE_ON:
			continue
		if ev.correlates_with_id != 0 and by_event_id.has(ev.correlates_with_id):
			var index: int = int(by_event_id[ev.correlates_with_id])
			canonical[index]["timestamp_us"] = ev.timestamp_us
			if ev.event_id != 0:
				by_event_id[ev.event_id] = index
		else:
			canonical.append({"midi_note": ev.midi_note, "timestamp_us": ev.timestamp_us})
			if ev.event_id != 0:
				by_event_id[ev.event_id] = canonical.size() - 1

	var used: Array[bool] = []
	used.resize(canonical.size())
	used.fill(false)
	var matched_note_ids: Dictionary = {}
	var match_errors: Array[int] = []
	for note in timeline.notes:
		var best_index: int = -1
		var best_abs: int = MATCH_WINDOW_US + 1
		for i in range(canonical.size()):
			if used[i] or int(canonical[i]["midi_note"]) != note.midi_note:
				continue
			var error_us: int = int(canonical[i]["timestamp_us"]) - note.start_us
			var abs_error: int = absi(error_us)
			if abs_error <= MATCH_WINDOW_US and abs_error < best_abs:
				best_abs = abs_error
				best_index = i
		if best_index >= 0:
			used[best_index] = true
			matched_note_ids[note.id] = true
			match_errors.append(int(canonical[best_index]["timestamp_us"]) - note.start_us)

	var true_positive: int = matched_note_ids.size()
	var false_positive: int = canonical.size() - true_positive
	var false_negative: int = timeline.note_count() - true_positive
	if OS.get_cmdline_user_args().has("--verbose") and (false_positive > 0 or false_negative > 0):
		var extras_text: Array[String] = []
		for i in range(canonical.size()):
			if not used[i]:
				extras_text.append(
					(
						"midi %d @ %.3f s"
						% [
							int(canonical[i]["midi_note"]),
							float(int(canonical[i]["timestamp_us"])) / 1000000.0
						]
					)
				)
		var missed_text: Array[String] = []
		for note in timeline.notes:
			if not matched_note_ids.has(note.id):
				missed_text.append(
					"midi %d @ %.3f s" % [note.midi_note, float(note.start_us) / 1000000.0]
				)
		print(
			(
				"[verbose] %s -> extras: [%s] missed: [%s]"
				% [title, ", ".join(extras_text), ", ".join(missed_text)]
			)
		)
	var precision: float = float(true_positive) / float(maxi(1, true_positive + false_positive))
	var recall: float = float(true_positive) / float(maxi(1, timeline.note_count()))
	var f1: float = (
		(2.0 * precision * recall / (precision + recall)) if (precision + recall) > 0.0 else 0.0
	)

	# Gameplay records: timing errors, finger accuracy.
	var stats: Dictionary = gameplay.get_stats()
	var hit_errors: Array[int] = []
	var correct: int = 0
	var wrong: int = 0
	var unknown: int = 0
	for rec in gameplay.get_records_in_order():
		if not rec.is_hit():
			continue
		hit_errors.append(rec.timing_error_us)
		match rec.finger_match:
			OPVRTypes.FingerMatch.CORRECT:
				correct += 1
			OPVRTypes.FingerMatch.WRONG:
				wrong += 1
			OPVRTypes.FingerMatch.UNKNOWN:
				unknown += 1
	var hits: int = hit_errors.size()
	var bias_ms: float = 0.0
	var mae_ms: float = 0.0
	var p95_ms: float = 0.0
	if hits > 0:
		var sum_error: float = 0.0
		var sum_abs: float = 0.0
		var abs_sorted: Array[int] = []
		for err in hit_errors:
			sum_error += float(err)
			sum_abs += float(absf(float(err)))
			abs_sorted.append(absi(err))
		abs_sorted.sort()
		var p95_index: int = clampi(int(ceil(0.95 * float(hits))) - 1, 0, hits - 1)
		bias_ms = sum_error / float(hits) / 1000.0
		mae_ms = sum_abs / float(hits) / 1000.0
		p95_ms = float(abs_sorted[p95_index]) / 1000.0

	# Chord exact: every reference chord group fully matched and no unmatched onset inside it.
	var groups: Dictionary = {}
	for note in timeline.notes:
		var key: String = str(note.start_us)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(note)
	var chord_total: int = 0
	var chord_exact: int = 0
	for key in groups.keys():
		var group: Array = groups[key]
		if group.size() < 2:
			continue
		chord_total += 1
		var group_midis: Array[int] = []
		var all_matched: bool = true
		var group_start: int = int((group[0] as ScoreNote).start_us)
		var group_end: int = 0
		for g in group:
			var gn: ScoreNote = g
			group_midis.append(gn.midi_note)
			group_end = maxi(group_end, gn.end_us())
			if not matched_note_ids.has(gn.id):
				all_matched = false
		var stray: bool = false
		for i in range(canonical.size()):
			if used[i]:
				continue
			var ts: int = int(canonical[i]["timestamp_us"])
			if (
				ts >= group_start - CHORD_EXTRA_WINDOW_US
				and ts <= group_start + CHORD_EXTRA_WINDOW_US
			):
				if not group_midis.has(int(canonical[i]["midi_note"])):
					stray = true
			# Also count an unmatched canonical inside the chord's sounding window with a pitch in the group as a miss/stray.
		if all_matched and not stray:
			chord_exact += 1

	var finger_accuracy_text: String = "n/a"
	if has_finger_data and hits > 0:
		finger_accuracy_text = (
			"%.1f%% (%dC/%dW/%dU)" % [100.0 * float(correct) / float(hits), correct, wrong, unknown]
		)

	return {
		"title": title,
		"notes": timeline.note_count(),
		"hits": hits,
		"misses": int(stats["miss_count"]),
		"extras": int(stats["extra_note_count"]),
		"tp": true_positive,
		"fp": false_positive,
		"fn": false_negative,
		"precision": precision,
		"recall": recall,
		"f1": f1,
		"bias_ms": bias_ms,
		"mae_ms": mae_ms,
		"p95_ms": p95_ms,
		"finger_text": finger_accuracy_text,
		"finger_correct": correct,
		"finger_wrong": wrong,
		"finger_unknown": unknown,
		"chord_total": chord_total,
		"chord_exact": chord_exact,
		"fallback_chord": chord_total - chord_exact,
	}


func _format_report(timeline: MusicalTimeline, results: Array[Dictionary]) -> String:
	var lines: Array[String] = []
	lines.append("OpenPianoVR simulation parity benchmark (NOT hardware measurement)")
	(
		lines
		. append(
			(
				"Score: %s - %d notes, %.2f s; simulation %d Hz frames, jitter sigma %.0f ms (clamped +/-%.0f ms), MIDI transport +%.0f ms"
				% [
					timeline.title,
					timeline.note_count(),
					float(timeline.duration_us()) / 1000000.0,
					int(round(1000000.0 / float(FRAME_US))),
					HUMAN_JITTER_SIGMA_US / 1000.0,
					float(HUMAN_JITTER_CLAMP_US) / 1000.0,
					float(MIDI_LATENCY_US) / 1000.0,
				]
			)
		)
	)
	lines.append("")
	(
		lines
		. append(
			"| Mode | Notes | Hits | Miss | Extras | F1@50ms (P/R) | Timing bias | MAE | P95 | Finger top-1 (C/W/U) | Chord exact |"
		)
	)
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|")
	for r in results:
		(
			lines
			. append(
				(
					"| %s | %d | %d | %d | %d | %.3f (%.3f/%.3f) | %+.1f ms | %.1f ms | %.1f ms | %s | %d/%d |"
					% [
						r["title"],
						r["notes"],
						r["hits"],
						r["misses"],
						r["extras"],
						r["f1"],
						r["precision"],
						r["recall"],
						r["bias_ms"],
						r["mae_ms"],
						r["p95_ms"],
						r["finger_text"],
						r["chord_exact"],
						r["chord_total"],
					]
				)
			)
		)
	lines.append("")
	var false_rates: Array[String] = []
	for r in results:
		false_rates.append("%.2f" % (100.0 * float(r["extras"]) / float(maxi(1, int(r["notes"])))))
	lines.append("False activations per 100 notes: " + ", ".join(false_rates))
	var reminder: String = (
		"Reminder: synthetic 60 Hz trajectories and ideal transport are assumptions, "
		+ "not measured device performance."
	)
	lines.append(reminder)
	return "\n".join(lines)


func _check_thresholds(results: Array[Dictionary]) -> int:
	var failures: int = 0
	var midi: Dictionary = results[0]
	if float(midi["f1"]) < 0.999 or int(midi["misses"]) != 0 or int(midi["extras"]) != 0:
		print(
			(
				"CHECK FAIL: MIDI-only must be lossless (F1 %.3f, misses %d, extras %d)"
				% [midi["f1"], midi["misses"], midi["extras"]]
			)
		)
		failures += 1
	if absf(float(midi["bias_ms"]) - 3.0) > 1.0:
		print("CHECK FAIL: MIDI-only timing bias should be ~+3 ms, got %+.2f ms" % midi["bias_ms"])
		failures += 1
	var clean: Dictionary = results[1]
	if float(clean["f1"]) < 0.95 or float(clean["recall"]) < 0.95:
		print(
			(
				"CHECK FAIL: clean hand contact F1/recall below 0.95 (%.3f / %.3f)"
				% [clean["f1"], clean["recall"]]
			)
		)
		failures += 1
	if int(clean["finger_correct"]) < int(clean["hits"]) or int(clean["hits"]) == 0:
		print("CHECK FAIL: clean hand contact finger top-1 must be 100%% of hits")
		failures += 1
	if int(clean["chord_exact"]) != int(clean["chord_total"]):
		print("CHECK FAIL: clean hand contact should match all chords")
		failures += 1
	var noisy: Dictionary = results[2]
	if float(noisy["f1"]) < 0.85 or float(noisy["recall"]) < 0.85:
		print(
			(
				"CHECK FAIL: noisy hand contact F1/recall below 0.85 (%.3f / %.3f)"
				% [noisy["f1"], noisy["recall"]]
			)
		)
		failures += 1
	if int(noisy["hits"]) == 0 or float(noisy["finger_correct"]) / float(noisy["hits"]) < 0.9:
		print("CHECK FAIL: noisy hand contact finger accuracy below 90%%")
		failures += 1
	var stress: Dictionary = results[3]
	if float(stress["recall"]) < 0.95 or float(stress["f1"]) < 0.85:
		print(
			(
				"CHECK FAIL: stress hand contact recall/F1 below 0.95/0.85 (%.3f / %.3f)"
				% [stress["recall"], stress["f1"]]
			)
		)
		failures += 1
	if int(stress["hits"]) == 0 or float(stress["finger_correct"]) / float(stress["hits"]) < 0.9:
		print("CHECK FAIL: stress hand contact finger accuracy below 90%%")
		failures += 1
	var combined: Dictionary = results[4]
	if float(combined["f1"]) < 0.95:
		print("CHECK FAIL: combined mode F1 below 0.95 (%.3f)" % combined["f1"])
		failures += 1
	if int(combined["misses"]) != 0 or int(combined["hits"]) != int(combined["notes"]):
		print(
			(
				"CHECK FAIL: combined mode should hit every note (hits %d, misses %d)"
				% [combined["hits"], combined["misses"]]
			)
		)
		failures += 1
	if (
		int(combined["hits"]) == 0
		or float(combined["finger_correct"]) / float(combined["hits"]) < 0.95
	):
		print("CHECK FAIL: combined mode finger top-1 below 95%%")
		failures += 1
	if absf(float(combined["bias_ms"]) - 3.0) > 2.0:
		print(
			(
				"CHECK FAIL: combined mode timing should follow MIDI (~+3 ms), got %+.2f ms"
				% combined["bias_ms"]
			)
		)
		failures += 1
	return failures
