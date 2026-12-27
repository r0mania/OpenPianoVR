# Agent report — Piano Recognition Engineer (contact recovery guards) — 2026-12-27

## What was investigated

- The two hand-only defects surfaced by the simulation parity benchmark stress profile:
  1. Tracking loss beyond the 80 ms occlusion grace during a held note caused an `UNCERTAIN
     tracking_lost` release followed by a fresh `ESTIMATED` onset when the fingertip
     reappeared still deep on the same key (5 extras, F1@50 ms 0.948).
  2. Lateral jitter across a narrow black-key edge caused a slide-release and re-press
     (1 extra after fixing defect 1).
- The right layer to fix them: per-finger geometry lives in the contact engine, not fusion.

## What was implemented

- **Tracking-loss re-association guard** in `PianoContactRecognitionEngine`: after a
  `tracking_lost` release, remember the lost key in per-finger state (`suppress_midi`).
  While reliable tracking shows the fingertip on that same key with clearance below the
  exit threshold, never emit a new press; clear the guard on lift to/above the exit
  threshold, a key change, or valid tracking outside the keyboard.
- **Sticky key lock while pressed**: new tunable `key_lock_tolerance_m` (default 4 mm).
  While `PRESSED`, if the candidate key changes/null, keep the pressed key as long as the
  fingertip is within the horizontal tolerance outside its footprint and clearance to that
  key is below exit threshold. Genuine slides (> tolerance) still release with
  `slid_to_other_key`.
- **Tests** (`tests/test_contact_engine.gd`, +3): re-press guard holds across depth/dwell
  frames and re-arms after lift; guard re-arms on a different key or keyboard exit; sticky
  lock holds at −9 mm jitter on F#4, releases at −12 mm, re-presses on return, and
  tolerance 0 restores immediate edge switching.
- **Benchmark harness**: `--verbose` now prints unmatched/extra and missed onsets; test
  formatting bug fixed (lambda-in-join parse error introduced by `gdformat`).
- **Docs**: ADR-0014, TECHNICAL_REQUIREMENTS §3.3, CORE_CONTRACTS §6,
  SIMULATED_PARITY_BENCHMARK results/history/interpretation/next steps, TEST_STRATEGY,
  ROADMAP, README/test counts, hardware-test-log rows.

## Files changed

- `src/core/contact/piano_contact_recognition_engine.gd`
- `tests/test_contact_engine.gd` (+3 tests; suite now 14)
- `tools/parity_benchmark.gd` (verbose extras/missed diagnostics, formatting fix)
- `docs/adr/ADR-0014-contact-recovery-guards.md` (new), this report
- `docs/TECHNICAL_REQUIREMENTS.md`, `docs/interfaces/CORE_CONTRACTS.md`,
  `docs/testing/SIMULATED_PARITY_BENCHMARK.md`, `docs/testing/TEST_STRATEGY.md`,
  `docs/testing/hardware-test-log.md`, `docs/ROADMAP.md`, `docs/ARCHITECTURE.md`,
  `README.md`, `.forgejo/workflows/ci.yml`, `docs/adr/ADR-0011`, `docs/adr/ADR-0012`
  (counts updated to 111 tests).

## Tests performed

- `scripts/test.sh` → **111/111 passing** (~0.45 s); contact suite 14 tests.
- `scripts/benchmark.sh --check` → **PASS**: all five modes 46/46 hits, 0 misses, 0 extras,
  F1@50 ms 1.000, chords 6/6, combined finger 46/46; hand clean/noisy bias −12.1 ms
  (MAE 13.0, P95 33.0/33.3 ms), stress bias −13.9 ms (MAE 15.5, P95 33.3 ms).
  Stress extras went 5 → 1 → 0 across the two fixes.
- `gdformat --check src tests` and `gdlint src tests` clean; `tools/check_docs.py` OK.

## Known limitations & unverified items

- Still simulation only (synthetic jitter/dropouts); real headset tracking noise may be
  larger/structured. The 4 mm lock tolerance and 80 ms grace are provisional defaults
  requiring Phase 2 hardware calibration.
- During a >grace outage a held note is released as `UNCERTAIN` and will not re-sound in
  the headset synth until the player lifts and re-strikes; this is accepted as honest
  handling of ambiguous tracking.
- Extra notes from a >grace outage in MIDI+hand mode were already impossible (MIDI
  authority); unchanged.

## Dependencies introduced

- None.

## Recommended next steps

1. Record real hand-tracking captures + MIDI ground truth and replay them through this
   benchmark (Phase 2), tuning `occlusion_grace_us`, `key_lock_tolerance_m` per device.
2. Continue software-testable roadmap items: AudioEngine modes (virtual/physical/hybrid),
   Score Studio package/MIDI/MusicXML import, Android MIDI backend software side with a
   fake plugin, virtual-piano engine path.
