# Agent report — Gameplay/Practice Engineer (core increment) — 2026-12-27

## What was investigated

- Phase 4 practice requirements (`GAME-04`): practice mode, loop A/B, adjustable speed,
  metronome, hand-specific practice, high-precision clock.
- How to add these without complicating `GameplayEngine`'s deterministic judging/record
  model or breaking the existing prototype pipeline.

## What was implemented

- **`Metronome`** (`src/core/practice/metronome.gd`): stateless beat-grid generator — BPM
  20–320 clamped, beats at `origin + round(i × 60e6/bpm)`, accents every `beats_per_bar`,
  query `beats_between(from_exclusive, to_inclusive)`, disabled state supported.
- **`MusicalTimeline` helpers**: `filter_by_hand(0|LEFT|RIGHT)` and `slice(start_us,
  end_us)` — copies notes, preserves absolute times, renumbers ids, never mutates source;
  `first_start_us()`.
- **`PracticeSession`** (`src/core/practice/practice_session.gd`): validated configuration,
  section timeline construction, speed/pause/resume clock (`song = anchor_song +
  floor((raw − anchor_raw) × speed)`), loop A/B wrap with gameplay reset + pass stats +
  signals, hand-filtered judging, metronome beat emission aligned to loop start, finish
  rules (tail + no pending notes, once-only), live speed/metronome/fingering updates,
  side-effect-free current-song query.
- **Prototype integration (`src/app/main.gd`)**: session drives the clock; loop wrap resets
  inputs/fusion/audio/highlights; falling-note view switches to the section timeline;
  metronome clicks play on synth notes 109/110 (above 88-key range, audible even in muted
  piano mode as a practice cue); controls `F3` (practice hand), `F4` (loop 4.0–8.0 s),
  `F6` (speed 1.0/0.75/0.5/0.25x), `F7` (metronome); HUD practice line; fixed required
  fingering lookup to use the active section timeline instead of the source timeline.
- **Docs**: ADR-0013 (practice clock/loop/metronome semantics), contracts §8.1, README
  features/controls/layout, ARCHITECTURE module map + clock model, TEST_STRATEGY suite map,
  ROADMAP Phase 4 progress, hardware-test-log desktop rows.

## Files changed

- Added: `src/core/practice/metronome.gd`, `src/core/practice/practice_session.gd`,
  `tests/test_practice.gd`, `docs/adr/ADR-0013-practice-clock-loop-metronome.md`,
  `docs/agent-reports/06_practice_core.md`.
- Modified: `src/core/gameplay/musical_timeline.gd`, `src/app/main.gd`, `README.md`,
  `docs/ARCHITECTURE.md`, `docs/interfaces/CORE_CONTRACTS.md`,
  `docs/testing/TEST_STRATEGY.md`, `docs/testing/hardware-test-log.md`, `docs/ROADMAP.md`,
  test-count updates in CI/ADR/README docs.

## Tests performed

- `scripts/test.sh` → **108/108 passing** (~0.5 s), including new `test_practice.gd` (9
  tests: metronome beats/accents/ranges/clamping/origin; timeline filter/slice;
  configuration validation; clock speed/pause/offset; finish rules; loop wrap/pass
  stats/multi-wrap; hand-specific practice + fingering switching; slow loop + metronome
  toggles + restart).
- `scripts/smoke.sh` → scene smoke 30 frames + `--selftest` **PASS**: all prior phases
  unchanged (MIDI 6/6 perfect; hand-contact 3 provisional; muted 5 hits, synth inactive) and
  new practice checks: metronome on, loop on → 12 notes, left hand in loop → 4 notes, right
  hand → 8 notes, both, loop off → 24 notes, speed 0.75x → back to 1.0x, metronome off.
- `gdformat --check src tests` clean; `gdlint src tests` no problems; `tools/check_docs.py`
  OK.

## Known limitations & unverified items

- No practice UI/results screen, cumulative cross-pass statistics/mastery, count-in, or
  user-selected loop bounds yet (loop range is the fixed demo bars 4.0–8.0 s; pass stats are
  stored in the session but not shown in the HUD beyond pass number).
- No hardware/device validation; no perceptual/audio test of metronome clicks (DSP only).
- Speed changes slow the timeline but do not time-stretch/re-pitch audio (placeholder synth
  and physical piano keep natural pitch). Documented in ADR-0013.
- Loop wrap drops held inputs and resets fusion/audio to avoid stuck notes; a real player
  holding a key across the wrap must re-strike after restart.

## Dependencies introduced

- None.

## Recommended next steps

1. Simulation-based MIDI-vs-hand-contact parity benchmark harness (next increment).
2. Practice UI + pass summary + configurable loop/speed/metronome BPM controls; cumulative
   session statistics.
3. AudioEngine abstraction with Virtual / Physical-muted / Hybrid modes (metronome/click
   path moving out of the placeholder synth).
4. Score Studio groundwork (`.opvr` package + MIDI/MusicXML import) and Android MIDI backend
   software side.
