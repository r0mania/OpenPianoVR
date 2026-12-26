# ADR-0004: Detection status model and sensor-fusion policy

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Piano Recognition Engineer
- **Related:** `PIANO_RECOGNITION_RESEARCH.md`, `interfaces/CORE_CONTRACTS.md`, ADR-0010

## Context

OpenPianoVR must combine MIDI, hand contact, optional visual key detection, optional audio
recognition and virtual keys without ever presenting a guess as fact. The product requires
explicit states (Confirmed, Estimated, Uncertain, Invalid) and MIDI/no-MIDI parity in user
experience. Latency matters: waiting for a confirmation window before showing a non-MIDI
note would add tens of milliseconds to the core interaction.

## Decision

1. Every event is a `NoteDetection` with `timestamp_us`, `midi_note`, `velocity`,
   `event_type`, `source`, `status`, `confidence`, `hand_id`, `finger_id`,
   `finger_confidence`, `key_index`, `source_id`, `reason`, `event_id`,
   `correlates_with_id`, `corroborating_sources`.
2. **MIDI is authoritative.** MIDI Note On is always emitted `CONFIRMED` (confidence 1.0);
   MIDI Note Off is authoritative for release while a note is held.
3. **Non-MIDI sources never self-confirm.** Incoming non-MIDI `CONFIRMED` is capped to
   `ESTIMATED`. Hand-contact output is always `ESTIMATED` (or `UNCERTAIN` release on
   tracking loss). An estimated onset is emitted immediately (no hold delay) for low
   latency.
4. **Correlation and upgrade.** Default windows: ±120 ms for onset correlation, ±180 ms for
   finger attachment; minimum corroborating confidence 0.30. A MIDI confirmation within the
   window correlates with a pending estimate (`correlates_with_id`), inherits finger data
   and absorbs the estimate. Two distinct qualifying non-MIDI sources within the window
   promote the note to `CONFIRMED` via a correlated upgrade event (policy-gated; default
   min 2 sources). A hand estimate arriving after a finger-less confirmed onset becomes a
   `FINGER_ASSIGNED` event instead of a duplicate note.
5. **Releases:** Non-MIDI releases are ignored while MIDI holds the same note; releases
   from non-contributing sources are dropped; stray releases never create phantom notes.
   Tracking-loss releases are `UNCERTAIN` with confidence 0.15 and `reason =
   tracking_lost`.
6. **Event ids** are monotonic output ids assigned by fusion; consumers use
   `correlates_with_id` to revise rather than double-count (gameplay provisional upgrade).
7. Policy values are tunable fields on `SensorFusionEngine`; changing defaults or adding
   sources requires updating this ADR/contracts and tests.

## Consequences

- No-MIDI play starts with zero extra confirmation latency, with honest "estimated" status;
  MIDI play upgrades/attaches fingers without duplicate notes.
- Gameplay and UI must handle `FINGER_ASSIGNED` and correlated upgrades (implemented as
  in-place record revision in `GameplayEngine`).
- The 120/180 ms windows are provisional and must be validated against real tracking/MIDI
  timing; they are single constants, easy to tune.
- Audio/visual sources must meet confidence thresholds to count; otherwise they are
  recorded in `corroborating_sources`/provisional metadata without confirming.

## Alternatives considered

- **Buffer all non-MIDI onsets until a confirmation window passes:** simpler dedupe but adds
  ≥120 ms latency, violating the no-MIDI responsiveness goal. Rejected.
- **Treat hand contact as confirmed immediately:** violates the product requirement not to
  confuse proximity with confirmed activation. Rejected.
- **Let each source emit independent note streams and merge at gameplay:** duplicates,
  unclear finger ownership, and no single status truth. Rejected.

## References

- `src/core/recognition/sensor_fusion_engine.gd`, `tests/test_sensor_fusion.gd`
- `docs/interfaces/CORE_CONTRACTS.md` §4–6
- `docs/PIANO_RECOGNITION_RESEARCH.md` (sensor fusion, status definitions)
