# ADR-0006: Piano calibration model, coordinate system and profile format

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Gameplay Engineer
- **Related:** `ARCHITECTURE.md` §6.2, `TECHNICAL_REQUIREMENTS.md` §3.1, ADR-0005

## Context

Physical pianos vary in range (25–88 keys and custom layouts), key dimensions and placement.
Recognition, rendering and falling notes all need one consistent geometric model. Profiles
must persist calibration across sessions, be versioned, and be validated against malformed
data.

## Decision

1. **Piano-local coordinate frame:** origin at keyboard centre, on the white-key top
   surface at the front edge; +X right (higher pitch), +Y up, +Z towards player; keys extend
   −Z. White key top y=0; black key top y=`black_key_height_m` (default 0.012 m).
2. **Profile fields (`PianoProfile`, schema_version=1):** id, display_name, low_midi,
   high_midi, white_key_width_m (0.0235), white_key_depth_m (0.150), black_key_width_m
   (0.0137), black_key_depth_m (0.095), black_key_height_m (0.012), black_key_offsets[5]
   (−0.10, +0.10, −0.13, 0.0, +0.13 × white width for C#, D#, F#, G#, A#),
   anchor_position_m, anchor_rotation_deg.
3. **Validation:** MIDI endpoints within A0..C8 (21..108), both white keys, low ≤ high,
   1..88 keys, positive dimensions, black width < white width, black depth < white depth,
   black height ≥ 0, exactly 5 offsets within −0.5..0.5, schema_version == 1. Invalid
   profiles are refused by `ProfileStore.save_profile`.
4. **Layout generation:** `PianoCalibrationEngine.build_layout()` returns `KeyGeometry`
   entries in ascending MIDI (left→right) order; white keys are contiguous; black keys are
   centred on the boundary between adjacent white keys plus offset, clamped inside their
   span. `find_key_at(layout, x, z)` resolves black footprints first in the back zone, then
   white keys by X; outside keyboard extents returns null.
5. **World placement:** `keyboard_transform(profile)` combines euler YXZ rotation and
   anchor position relative to the reference-space origin; used only by
   `PianoWorldAnchor.apply_profile`.
6. **Persistence:** JSON files in `user://piano_profiles/<sanitized-id>.opvr-piano.json`
   (`.opvr-piano.json` extension); multiple profiles; unknown fields ignored on load for
   forward compatibility.

## Consequences

- All views and recognition share exact geometry; keyboard ranges 25/49/61/76/88 are
  covered by tests (white/black counts, contiguity, black offsets, hit testing).
- Black-key offsets and dimensions are defaults approximating a standard piano; physical
  calibration UI (Phase 1) must refine them per instrument and verify calibration RMSE.
- Requiring white-key endpoints keeps black keys always flanked by white neighbours; custom
  ranges starting/ending on black keys are not supported.
- Changing schema requires incrementing `schema_version` and migration logic.

## Alternatives considered

- **Per-key absolute rectangles in profiles:** verbose, harder to calibrate and validate;
  parametric dimensions + offsets are simpler and portable.
- **Store only MIDI range and assume standard piano geometry:** insufficient for custom
  keyboards/controllers and calibration accuracy.
- **Origin at floor / player:** complicates key math and note alignment; piano-local origin
  at the keyboard front edge is simpler and view-independent.

## References

- `src/core/domain/piano_profile.gd`, `src/core/domain/key_geometry.gd`,
  `src/core/calibration/piano_calibration_engine.gd`, `profile_store.gd`
- `tests/test_calibration.gd`, `tests/test_contact_engine.gd`
