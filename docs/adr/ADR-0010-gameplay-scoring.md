# ADR-0010: Gameplay timing windows, fingering scoring and provisional upgrades

- **Status:** Accepted (windows/scoring provisional until playtesting)
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Gameplay Engineer / Music Theory Engineer
- **Related:** `TECHNICAL_REQUIREMENTS.md` §3.5, ADR-0004, `tests/test_gameplay.gd`

## Context

Gameplay must be identical for MIDI and non-MIDI input, reward timing precisely (osu!-style)
and support two fingering modes (Guidance, Free) without punishing MIDI users who lack
finger data. Estimated hand-contact onsets need to be playable immediately and upgraded if
later confirmed. No scoring rules existed in the spec beyond grade names, so a concrete,
tested baseline is required.

## Decision

1. **Timing windows (default):** Perfect ±45 ms, Great ±90 ms, Good ±140 ms; onsets outside
   Good are extra notes. Windows are configurable and clamped (Great ≥ Perfect, Good ≥
   Great). Notes become Miss only strictly after the Good window via `advance_to(now_us)`.
2. **Weights:** Perfect 1.0, Great 0.7, Good 0.4, Miss 0.0. Accuracy = sum(note weights) /
   judged notes (0.0 when none judged); total score = round(sum(weights) × 100).
3. **Fingering:**
   - Free mode: any finger accepted; `finger_match = NOT_REQUIRED`; actual hand/finger
     still recorded.
   - Guidance mode (note has required hand+finger): matching → `CORRECT` (weight ×1.0);
     known mismatch → `WRONG` (weight ×0.5, breaks combo); unknown finger (e.g. MIDI only
     without hand tracking) → `UNKNOWN` (weight ×1.0, does not break combo). Missing
     requirement acts as NOT_REQUIRED.
   - Wrong finger deliberately reduces rather than zeroes timing credit, so guidance
     provides feedback without destroying rhythm-game flow; thresholds/weights may be
     tuned with playtest data (update this ADR).
4. **Combo:** ordered by hit time (`judged_at_us`, then insertion sequence); increments for
   every judged note that is neither Miss nor guidance wrong-finger; resets otherwise;
   `max_combo` tracked. Misses count in accuracy denominator with weight 0.
5. **Estimated onsets:** when `accept_estimated` is true, `ESTIMATED` onsets are judged
   immediately as provisional records. A later `CONFIRMED` event with matching
   `correlates_with_id` revises the same record in place (no double scoring): confirmation
   updates timing/grade only if the confirmed timestamp is within the Good window, marks
   confirmed, updates velocity/finger if provided. `FINGER_ASSIGNED` updates the record's
   finger and recomputes finger match; stats are recomputed deterministically.
6. **Uncertain/invalid onsets never score.** Extra onsets increment `extra_note_count` and
   never consume a timeline note. When multiple pending notes share a pitch, the closest in
   time within Good window wins (ties: earlier note).
7. **Clock:** all judgement compares event `timestamp_us` with timeline note start times;
   `advance_to` receives monotonic song time. Frame time never determines grades.

## Consequences

- MIDI-only users are not penalised for unknown fingering; Guidance mode still reports
  UNKNOWN so the UI can prompt for hand tracking.
- Statistical recomputation makes upgrades/finger revisions consistent at the cost of
  O(judged notes) work per update (negligible; optimize later if profiling demands).
- Provisional windows/weights must be reviewed after Phase 4 playtests and hardware latency
  measurements; latency offsets (audio/visual) may require per-device calibration.

## Alternatives considered

- **Zero credit for wrong finger:** harsh and discouraging; rejected.
- **Break combo for unknown finger:** would make Guidance mode unfair with MIDI-only setups;
  rejected.
- **Delay scoring estimated notes until confirmation:** adds latency/flicker; rejected in
  favour of immediate provisional grading with in-place upgrade.

## References

- `src/core/gameplay/gameplay_engine.gd`, `judgement_record.gd`, `musical_timeline.gd`
- `tests/test_gameplay.gd`, `docs/TECHNICAL_REQUIREMENTS.md` §3.5
