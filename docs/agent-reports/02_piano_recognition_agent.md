# Agent report — Piano Recognition Engineer + Music Theory/Fingering Engineer — 2026-12-26

## What was investigated

- Primary paper **"Observing Pianist Accuracy and Form with Computer Vision"** (Lee, Doosti,
  Gu, Cartledge, Crandall, Raphael; WACV 2019, pp. 1505–1513, DOI 10.1109/WACV.2019.00165):
  top-down two-stream CNN+audio detector, 85.69% one-hand / 75.37% two-hand pressed-key frame
  accuracy, >90% fingering on real pieces, ring-finger F1 0.773; no official code/dataset/licence
  located. 15+ follow-up/related works (Sight to Sound, At Your Fingertips, PianoVAM, PianoVid-R,
  PianoLite, V2N, KeyWise, PPAN, PianoMotion10M, SKY-Piano, audio-visual fusion, MR piano
  learning systems).
- No-MIDI recognition modalities: hand-based contact, visual key detection, acoustic
  polyphonic transcription (Onsets and Frames, Kong et al. 2021, MT3, Basic Pitch, Transkun,
  Mobile-AMT, ByteDance), audio-visual fusion, sensor-fusion state semantics.
- Automatic fingering: PianoFingeringDataset (PIG, non-commercial), ThumbSet, MAESTRO
  (CC BY-NC-SA), ergonomic cost/DP models, HMM/ArGNN references; licensing constraints.
- Score formats and OMR: MusicXML 4.0, MIDI limitations, `.opvr` package proposal, Audiveris
  (AGPL-3.0, desktop Java, no Android build), oemer/homr alternatives.
- Benchmark metrics and provisional Phase 0 gates.

## What was implemented

- `docs/PIANO_RECOGNITION_RESEARCH.md` (467 lines) with verified references, inspection of
  claims, recommended architecture per recognition scenario, benchmark protocol and metrics.
- No application code (research role). Findings informed fusion/gameplay design and ADR-0004/0009/0010.

## Files changed

- `docs/PIANO_RECOGNITION_RESEARCH.md`.

## Tests performed / passed / failed

- Documentation-only; sources verified on 2026-12-26. No benchmarks run (no hardware/pianists).

## Known limitations & unverified items

- Fingertip/key-contact accuracy, latency and occlusion recovery of Quest 3 and PICO 4 Ultra
  OpenXR hand tracking at a keybed: no public data.
- Visual transcription models validated on fixed external cameras, not headset passthrough;
  audio transcription models are offline/host-side or too slow for real-time parity today.
- Licence status of several research repos/weights/datasets unresolved (PIG/ThumbSet/MAESTRO
  non-commercial; some repos no licence/no code).
- Numeric gates are provisional targets to be ratified after baseline measurement.

## Dependencies introduced

- None shipped. Reuse candidates with licences: OpenXR hand tracking (no model licence),
  pianoplayer/pydactyl (MIT), Basic Pitch/Apache-2.0, Kong 2021 weights CC-BY-4.0, Audiveris
  AGPL-3.0 (host-only), homr AGPL-3.0, oemer MIT (weights unresolved). Research-only: PianoLite/
  V2N (NC licences), PPAN/KeyWise (no code found).

## Recommended next steps

1. Build the MIDI-ground-truth benchmark harness (calibration/held-out split) and collect
   baseline hand-contact data on target headsets before making any no-MIDI parity claim.
2. Keep MIDI + virtual piano as reliable modes; treat non-MIDI as measured/beta until gates pass.
3. Implement host-only OMR workflow with Audiveris as separate process and user correction;
   build fingering optimizer as ergonomic cost/DP with verified-fingering preservation.
