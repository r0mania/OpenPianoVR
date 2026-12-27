# Simulation Parity Benchmark — MIDI vs Hand Contact

| Field | Value |
|---|---|
| Status | Automated simulation harness (software verification only) |
| Date | 2026-12-27 |
| Harness | `tools/parity_benchmark.gd`, `scripts/benchmark.sh`, `make benchmark` |
| Evidence level | **Simulation — NOT hardware validation, NOT a release parity claim** |
| Related | `TECHNICAL_REQUIREMENTS.md` §5, `PIANO_RECOGNITION_RESEARCH.md` benchmarks, `HARDWARE_TEST_PLAN.md` T6 |

## 1. Purpose

The product goal is that a player cannot tell whether notes come from MIDI or from
OpenPianoVR's own recognition. Real parity can only be established on devices with
pianists and MIDI ground truth (Phase 2 / T6). Before hardware is available, this harness
answers a narrower engineering question:

> With the same musical performance, do the MIDI pipeline and the synthetic hand-contact
> pipeline produce consistent note onsets, timing, finger attribution, chords and extra
> activations through the real fusion/gameplay engines?

It also serves as a regression harness and as the metric pipeline for future recorded
captures (see §7).

## 2. How to run

```bash
GODOT_BIN=/path/to/godot ./scripts/benchmark.sh
# or: make benchmark GODOT_BIN=/path/to/godot
```

The script runs headlessly/deterministically (`--xr-mode off`) and passes `--check` to the
harness, exiting non-zero if simulation sanity thresholds fail.

## 3. What is driven

All four modes use the **real** core code with the default 88-key profile/layout and
default contact-engine and sensor-fusion thresholds, in Guidance mode where the required
finger equals the simulated finger (so finger attribution is measured):

| Mode | Input path |
|---|---|
| MIDI bytes only | `MidiParser → MidiInputEngine → SensorFusionEngine → GameplayEngine` |
| Hand contact clean | synthetic `HandFrame` at 60 Hz → `PianoContactRecognitionEngine → SensorFusionEngine → GameplayEngine` |
| Hand contact noisy | same + jitter, dropped frames, one 67 ms blackout (inside 80 ms grace) |
| Hand contact stress | same + larger jitter, 8% dropped frames, one 117 ms blackout (beyond grace) |
| MIDI + hand contact | both streams through one `SensorFusionEngine` (confirmation correlation + finger attachment) |

### Benchmark score (46 notes, 18.70 s)

Right hand: ascending C-major scale (8), fast descending passage at 0.25 s spacing (8),
C/F/G major triad chords + bass (C major 9.0 s, F major 10.25 s, G major 11.5 s), C-major
4-note chord 12.75 s, repeated C4 notes alternating fingers (4), black-key passage C#4 D#4
F#4 G#4 A#4 at 0.25 s spacing (5). Left hand: bass notes in the chords and two LH two-note
chords (15.5 s, 16.5 s). Chord groups: 6.

### Simulation assumptions (synthetic, not measured)

- **Frames:** 16,667 µs steps (≈60 Hz). Real headsets may run 60/72/90 Hz; see
  `PLATFORM_COMPATIBILITY_MATRIX.md` for vendor claims.
- **Human timing:** per-note Gaussian jitter σ = 10 ms, clamped to ±30 ms, deterministic
  seed; the **same** offsets are used in every mode.
- **MIDI transport:** +3 ms fixed latency; no jitter/dropouts.
- **Fingertip curve:** linear approach 80 ms from 35 mm clearance to 1.5 mm, hold, linear
  lift 40 ms to 60 mm; x/z at the calibrated key centre; black keys use their raised top
  (+12 mm) and centre z. The contact engine triggers during descent once its
  velocity/dwell/depth criteria are met, so hand-only onsets occur slightly **before**
  the nominal 1.5 mm contact instant.
- **Noise profiles:** clean (none); noisy (x 1.0 mm / y 1.5 mm jitter, 3% dropped frames,
  4-frame blackout = 66.7 ms starting at frame 561 ≈ 9.35 s during the first held chord);
  stress (x 2.5 mm / y 3.0 mm, 8% dropped frames, 7-frame blackout = 116.7 ms).
- No audio rendering, no camera/visual source, no real tracking model is involved.

## 4. Results (run 2026-12-27)

```
Score: simulated parity benchmark - 46 notes, 18.70 s; simulation 60 Hz frames,
jitter sigma 10 ms (clamped +/-30 ms), MIDI transport +3 ms

| Mode | Notes | Hits | Miss | Extras | F1@50ms (P/R) | Timing bias | MAE | P95 | Finger top-1 (C/W/U) | Chord exact |
|---|---|---|---|---|---|---|---|---|---|---|
| MIDI bytes only (ideal +3 ms latency, human jitter) | 46 | 46 | 0 | 0 | 1.000 (1.000/1.000) | +2.9 ms | 7.6 ms | 19.9 ms | n/a | 6/6 |
| Hand contact clean (60 Hz synthetic fingertips) | 46 | 46 | 0 | 0 | 1.000 (1.000/1.000) | -12.1 ms | 13.0 ms | 33.0 ms | 100.0% (46C/0W/0U) | 6/6 |
| Hand contact noisy (jitter, 3% drops, 67 ms blackout in grace) | 46 | 46 | 0 | 0 | 1.000 (1.000/1.000) | -12.1 ms | 13.0 ms | 33.3 ms | 100.0% (46C/0W/0U) | 6/6 |
| Hand contact stress (jitter, 8% drops, 117 ms blackout beyond grace) | 46 | 46 | 0 | 0 | 1.000 (1.000/1.000) | -13.9 ms | 15.5 ms | 33.3 ms | 100.0% (46C/0W/0U) | 6/6 |
| MIDI + hand contact (one fusion: confirmation + finger attach) | 46 | 46 | 0 | 0 | 1.000 (1.000/1.000) | +2.9 ms | 7.6 ms | 19.9 ms | 100.0% (46C/0W/0U) | 6/6 |

False activations per 100 notes: 0.00, 0.00, 0.00, 0.00, 0.00
```

**Regression history (same run):** on the first run of this benchmark (before ADR-0014) the
stress profile produced **5 extras (10.87/100 notes), F1@50 ms 0.948**; after the
tracking-loss re-association guard it dropped to 1 extra (F1 0.989, caused by lateral
jitter across a black-key edge); after adding the sticky key lock it reached 0 extras and
F1 1.000. Both fixes are covered by unit tests in `tests/test_contact_engine.gd`.

Reproduce with `./scripts/benchmark.sh`; the seeds and frame step are fixed.

## 5. Interpretation

- **Pipeline internal consistency:** the MIDI path preserves timing (+3 ms transport
  bias), attributes notes losslessly and matches all chord groups. The hand-contact path
  with synthetic fingertips hits all 46 notes, all 6 chord groups and identifies all 46
  fingers, including black keys, fast 0.25 s passages, repeated notes and 4-note chords.
- **Simulated hand timing offset:** hand-only onsets average −12 ms relative to score
  time in this synthetic setup because the contact engine triggers during the final
  10 mm of descent before the nominal 1.5 mm contact instant. This is a property of the
  chosen synthetic motion curve + thresholds, **not** a prediction of real latency; real
  fingertip tracking satisfies neither the curve nor the 60 Hz ideal.
- **Grace window works:** the noisy profile's 67 ms blackout (inside the 80 ms occlusion
  grace) produces zero releases, zero extras and no retriggers.
- **Failure modes found and fixed (ADR-0014):** the first run exposed two hand-only
  defects. (a) Tracking loss **longer than** the grace window during held notes emitted
  `UNCERTAIN tracking_lost`, then a fresh `ESTIMATED` onset when fingers reappeared on the
  same deep keys → 5 extras (10.87 per 100 notes), F1 0.948. (b) Lateral jitter (~3 mm
  σ) across a narrow black-key edge caused a slide-release and re-press → 1 more extra.
  Fixes: a re-association guard (suppress same-key re-press after `tracking_lost` until the
  fingertip lifts or moves to another key) and a sticky key lock while pressed (4 mm
  tolerance outside the pressed key footprint). After both fixes the stress profile again
  reaches 46/46 hits, 0 extras, F1 1.000. MIDI+hand mode never showed extras because MIDI
  stays authoritative for held notes.
- **Fusion correlation works:** with both streams, all 46 notes are confirmed by MIDI and
  carry the correct finger (via inherited estimate or `FINGER_ASSIGNED`), with timestamps
  following MIDI (+2.9 ms bias, MAE 7.6 ms, P95 19.9 ms).
- **Not a real-world margin claim:** these clean results were obtained with synthetic
  noise models designed by us. Real jitter, dropouts and occlusion bursts on headsets can
  be larger and structured (e.g. fingers occluded by the other hand); Phase 2 T6 must
  measure them.

## 6. What this benchmark does NOT show

- No real hand-tracking accuracy, jitter, latency, occlusion behaviour, lighting or
  hand-size effects on Quest 3 / PICO 4 / PICO 4 Ultra or any runtime.
- No camera/visual key detection, no acoustic recognition, no audio output latency.
- No human performance, comfort or usability data.
- It does not satisfy the Phase 2 parity gates in `PIANO_RECOGNITION_RESEARCH.md`; those
  require the T6 hardware benchmark protocol. Synthetic success here must never be quoted
  as evidence of MIDI/no-MIDI parity on a headset.

## 7. Next steps enabled by this harness

1. Add a capture/replay format for real recordings: OpenXR hand joint frames + MIDI ground
   truth + timestamps, replayed through the same `HandFrame`/`MidiRawPacket` inputs so
   thresholds can be tuned offline and compared against the same metrics.
2. Extend the score with ornaments/trills, hand-crossing passages and longer pedalled
   holds once the contact engine supports per-finger sustain-like holds.
3. On hardware availability, run T6 (`HARDWARE_TEST_PLAN.md`) and publish real metrics
   alongside these simulation numbers, clearly separated.

*(Tracking-loss re-press duplicates and black-key edge jitter were mitigated in ADR-0014
and are now covered by unit tests and this benchmark's stress profile.)*
