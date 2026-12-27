# Agent report — QA / Piano Recognition Engineer (simulation parity benchmark) — 2026-12-27

## What was investigated

- How to measure MIDI vs no-MIDI pipeline consistency before hardware is available,
  using the metrics defined in `TECHNICAL_REQUIREMENTS.md` §5 and
  `PIANO_RECOGNITION_RESEARCH.md` (onset F1@±50 ms, timing bias/MAE/P95, finger top-1,
  chord exactness, false activations per 100 notes).
- Whether the real parser, contact engine, fusion and gameplay engines behave consistently
  under a realistic mixed score (scale, fast passage, chords, repeated notes, black keys)
  and under synthetic tracking noise/occlusion.

## What was implemented

- `tools/parity_benchmark.gd`: deterministic headless harness driving real engines with a
  46-note synthetic score in 5 modes — MIDI-only (+3 ms transport), clean 60 Hz hand
  contact, noisy hand contact (1–1.5 mm jitter, 3% dropped frames, 67 ms blackout inside
  the 80 ms grace), stress hand contact (2.5–3 mm jitter, 8% drops, 117 ms blackout beyond
  grace), and MIDI + hand through one fusion instance. Emits a markdown results table and
  supports `--check` regression thresholds.
- `scripts/benchmark.sh`, `make benchmark`, CI benchmark step.
- `docs/testing/SIMULATED_PARITY_BENCHMARK.md` (methodology, assumptions, results,
  interpretation, limitations, next steps); updates to README, TEST_STRATEGY, ROADMAP.

## Files changed

- Added: `tools/parity_benchmark.gd`, `scripts/benchmark.sh`,
  `docs/testing/SIMULATED_PARITY_BENCHMARK.md`, `docs/agent-reports/07_parity_benchmark.md`.
- Modified: `Makefile`, `.forgejo/workflows/ci.yml`, `README.md`,
  `docs/testing/TEST_STRATEGY.md`, `docs/testing/hardware-test-log.md`, `docs/ROADMAP.md`.

## Tests performed / results

- `scripts/benchmark.sh` (with `--check`) → exit 0, `PARITY BENCHMARK CHECK: PASS`.
  - MIDI only: 46/46 hits, 0 miss, 0 extras, F1 1.000, bias +2.9 ms, MAE 7.6 ms, P95 19.9 ms, chords 6/6.
  - Hand contact clean: 46/46 hits, 0 extras, F1 1.000, bias −12.1 ms, MAE 13.0 ms, P95 33.0 ms, finger 46C/0W/0U, chords 6/6.
  - Hand contact noisy (67 ms blackout in grace): identical hits/extras/fingers; P95 33.3 ms.
  - Hand contact stress (117 ms blackout beyond grace): 46/46 hits, **5 extras (10.87/100 notes)**, F1 0.948 (P 0.902/R 1.000), bias −13.9 ms, MAE 15.5 ms, P95 33.3 ms, finger 46C/0W/0U, chords 6/6.
  - MIDI + hand contact: 46/46 hits, 0 extras, F1 1.000, bias +2.9 ms, MAE 7.6 ms, P95 19.9 ms, finger 46C/0W/0U, chords 6/6.
- Unit tests (108) and scene/self-test smoke remain passing; format/lint/docs-check clean.

## Known limitations & unverified items

- **Simulation only.** Synthetic 60 Hz fingertip curves, 1–3 mm synthetic jitter, ideal
  transport and a toy contact model; no real OpenXR tracking, camera, audio, human
  performance or device latency. Not evidence for Phase 2 parity gates or any release claim.
- Hand-only timing bias (−12 ms) is an artifact of the chosen approach curve vs. contact
  thresholds; not a real latency prediction.
- The stress extras reveal a real design gap: tracking loss longer than the 80 ms grace
  during held notes causes `UNCERTAIN tracking_lost` release + fresh estimated re-press on
  recovery (counted as extras). Hand-only; MIDI+hand avoids it via MIDI authority.
- Benchmark remains white-key-heavy with a short black-key passage; no trills, crossing,
  sustain-held notes or velocity-sensitive checks yet.

## Dependencies introduced

- None.

## Recommended next steps

1. Implement a re-association window after `tracking_lost` releases (suppress same-key
   estimated re-press shortly after recovery) and add a regression test/rerun stress profile.
2. Add a capture/replay input format so real device recordings (hand joints + MIDI ground
   truth) can be evaluated by the same metric harness.
3. On hardware availability: execute T6 and publish real metrics separately from these
   simulation numbers.
