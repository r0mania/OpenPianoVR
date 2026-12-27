# ADR-0013: Practice session clock, loop A/B semantics and metronome grid

- **Status:** Accepted
- **Date:** 2026-12-27
- **Deciders:** Principal Architect / Gameplay Engineer
- **Related:** ADR-0010, `TECHNICAL_REQUIREMENTS.md` §3.5, `interfaces/CORE_CONTRACTS.md` §8, `tests/test_practice.gd`

## Context

Phase 4 requires practice mode, loop A/B, adjustable speed, metronome and hand-specific
practice (`GAME-04`). These need a precise, testable definition before any UI or device
testing: how real time maps to song time at non-1.0x speed, what happens to judgements when
a loop wraps, how the metronome grid behaves across loops, and how hand filtering affects
scoring. GameplayEngine already judges on absolute song timestamps, so the design should
reuse it unchanged where possible.

## Decision

1. **Ownership.** `PracticeSession` (`src/core/practice/practice_session.gd`) coordinates a
   practice run: section selection, clock mapping, pause/resume, metronome cues, loop
   restarts, pass statistics and a `GameplayEngine` instance. `Metronome`
   (`src/core/practice/metronome.gd`) is a stateless beat-grid generator.
2. **Time domains.** Raw time = monotonic host microseconds passed by the caller. Song time
   = absolute musical timeline microseconds. Mapping: `song = anchor_song + floor((raw −
   anchor_raw) × speed)`. Speed is clamped to `0.25..2.0`; changing speed preserves the
   current song position. Pause freezes song time/beats; resume re-anchors. Core code never
   reads a clock directly.
3. **Section selection.** On configure: `filter_by_hand(practice_hand)` (0 both, LEFT,
   RIGHT) then `slice(loop_start, loop_end)` when looping. Notes are copied, absolute song
   times are preserved, ids are renumbered from 1, and the source timeline is never mutated.
   The section timeline is what gameplay judges and the falling-note view shows. Notes of
   the non-selected hand count as extra notes (they are wrong-hand hits); `total_notes`
   equals the section size.
4. **Loop A/B.** Loop range is `[loop_start_us, loop_end_us)`; notes starting exactly at
   `loop_end_us` are excluded, notes at `loop_start_us` included. Playback starts at
   `loop_start_us`. When song time reaches or passes `loop_end_us`, it wraps to
   `loop_start + ((song − loop_start) mod (loop_end − loop_start))`. On wrap:
   - `GameplayEngine.reset()` starts a fresh pass (notes pending again, stats cleared);
   - the finished pass's stats snapshot is appended to `pass_stats`;
   - `pass_index` increases, `loop_restarted(pass_index, previous_stats)` emits; large jumps
     across multiple loops increment `pass_index` by the number of loops crossed and store
     one snapshot for the ending pass;
   - the wrapper (`Main`) releases inputs, resets fusion/audio/highlights so held notes
     cannot leak across the boundary.
   Passing speed/hand/loop-bound changes reconfigures the section and restarts; speed and
   metronome-enabled toggles apply live.
5. **Finish rule (no loop).** A session finishes only when `song > section_end + finish_tail`
   (`section_end` = max note end, default tail 2.5 s) **and** gameplay has no pending notes
   (`advance_to` must have resolved misses). It finishes once, stops advancing and ignores
   further ticks. Empty sections finish once song passes the tail.
6. **Metronome grid.** Beat `i` occurs at `grid_origin_us + round(i × 60_000_000 / bpm)`;
   BPM clamped to 20–320; bars accent every `beats_per_bar` beats (1..32). Grid origin is
   `loop_start_us` while looping (so restarts land on a downbeat) and 0 otherwise. Queries
   are `(from_exclusive, to_inclusive]`, making wrap handling explicit: beats up to
   `loop_end − 1 µs` belong to the ending pass; a beat exactly at `loop_end` is replaced by
   the restarted beat 0 at `loop_start`. Re-enabling the metronome mid-pass does not replay
   missed beats.
7. **Metronome audio in the prototype.** Beats trigger short synth clicks at MIDI 109/110
   (above the 88-key range, so they never collide with playable notes) regardless of the
   physical-piano (muted) sound mode, because the click is a practice cue and not a
   reproduction of played piano notes.
8. **Prototype controls.** `F3` cycles practice hand (both → left → right), `F4` toggles
   loop A/B (demo bars 1–2 = 4.0–8.0 s at 120 BPM), `F6` cycles speed
   (1.0 → 0.75 → 0.5 → 0.25 → 1.0), `F7` toggles the metronome (120 BPM, 4/4).

## Consequences

- Loop/hand/speed/metronome semantics are fully tested headlessly (9 tests in
  `test_practice.gd`); the scripted self-test exercises the prototype controls end-to-end.
- Each loop pass is judged fresh; cross-pass cumulative scoring/mastery statistics are not
  implemented yet (pass snapshots are retained for future aggregation).
- Changing loop bounds, hand selection or fingering-with-restart resets the current pass;
  this is acceptable for a practice tool but a future UI may preserve pass state or add a
  count-in.
- Speed changes do not re-pitch audio in the prototype synth; notes are played at normal
  pitch at slower/faster song time, which matches how falling notes slow down while the
  instrument (physical piano or synth) still sounds at normal pitch.
- The metronome is a stateless query API, reusable by UI animation or future audio engines.

## Alternatives considered

- **Native loop support inside `GameplayEngine`:** would complicate pending/record state
  and scoring; slicing the timeline + resetting per pass keeps the judge simple and
  deterministic. Rejected for now.
- **Shifting sliced note times to zero:** would break direct absolute song-time comparison
  with the falling-note view and metronome; absolute times are preserved instead.
- **Continuous metronome beat index across loops:** bar accents would drift relative to a
  non-bar-aligned loop; anchoring the grid to loop start keeps downbeats on restarts.
- **Accumulating accuracy across loop passes in the session:** deferred; per-pass stats are
  preserved so this can be added without changing the event model.

## References

- `src/core/practice/practice_session.gd`, `src/core/practice/metronome.gd`
- `src/core/gameplay/musical_timeline.gd` (`filter_by_hand`, `slice`)
- `tests/test_practice.gd`, `src/app/main.gd`, `docs/interfaces/CORE_CONTRACTS.md` §8
