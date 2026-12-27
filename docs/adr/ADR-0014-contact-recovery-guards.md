# ADR-0014: Contact-recovery guards — tracking-loss re-association and sticky key lock

- **Status:** Accepted
- **Date:** 2026-12-27
- **Deciders:** Principal Architect / Piano Recognition Engineer
- **Related:** ADR-0004, ADR-0006, `TECHNICAL_REQUIREMENTS.md` §3.3, `tests/test_contact_engine.gd`, `docs/testing/SIMULATED_PARITY_BENCHMARK.md`

## Context

The simulation parity benchmark (`docs/testing/SIMULATED_PARITY_BENCHMARK.md`) exposed two
fragility modes in hand-only contact recognition (`PianoContactRecognitionEngine`):

1. **Re-press after tracking loss beyond grace.** When tracking was lost for longer than
   `occlusion_grace_us` (80 ms) during a held note, the engine emitted `UNCERTAIN`
   `tracking_lost` release and reset. When the finger reappeared still resting on the same
   deep key, the engine emitted a fresh `ESTIMATED` NOTE_ON. In hand-only mode this is
   scored as an extra note/duplicate onset (stress profile: 5 extras, F1@50ms 0.948).
   MIDI+hand mode was unaffected because MIDI remains authoritative for held notes.
2. **Slide/re-press from lateral jitter at key edges.** While pressed on a narrow black key
   (13.7 mm wide), lateral tracking jitter of ~3 mm could move the fingertip's XZ point
   outside the black-key footprint into the white-key column below. The candidate key then
   changed, releasing the black key (`slid_to_other_key`); when jitter returned, a fresh
   deep press produced another onset for the same note (1 extra in the stress profile).

Both behaviours violate the product rule that tracking uncertainty must not invent
confirmed or duplicate finger movements, and they degrade hand-only parity.

## Decision

1. **Re-association guard after `tracking_lost`.** When an occluded press times out and is
   released as `UNCERTAIN tracking_lost`, the finger state remembers the lost key
   (`suppress_midi`). While valid tracking shows the fingertip on that same key with
   clearance below `press_exit_distance_m`, no new press is emitted (depth, dwell and
   velocity triggers are suppressed) and the finger state remains un-pressed. The guard
   clears as soon as the fingertip lifts to/above `press_exit_distance_m`, moves to a
   different key, or valid tracking is observed outside the keyboard. Recovery within the
   grace window is unchanged (silent resume of the existing press).
2. **Sticky key lock while pressed.** While in `PRESSED` state, if the candidate key changes
   (or becomes null), the engine keeps the currently pressed key as candidate as long as
   the fingertip remains within `key_lock_tolerance_m` (default 4 mm) horizontally outside
   that key's footprint **and** its clearance relative to that key remains below
   `press_exit_distance_m`. A genuine slide beyond tolerance still releases the old key
   with reason `slid_to_other_key` and applies normal press criteria to the new key.
   `key_lock_tolerance_m` is a tunable (set to 0 to restore immediate edge switching).
3. **MIDI authority unchanged.** Both guards affect only hand-contact estimation. Fusion
   still treats MIDI as authoritative; in MIDI+hand mode these re-press estimates would be
   ignored/reconciled by fusion in any case.
4. **Verification.** Guards are covered by dedicated unit tests
   (`test_tracking_lost_does_not_re_press_until_finger_lifts`,
   `test_tracking_lost_guard_rearms_on_other_key_or_keyboard_exit`,
   `test_sticky_key_lock_prevents_jitter_slide_across_black_key_edge`) and by the stress
   benchmark profile, which now reports 0 extras and F1@50ms 1.000 for hand-only stress
   (was 5 extras / 0.948).

## Consequences

- Longer outages (> grace) during a held note no longer produce duplicate estimated onsets;
  the original note remains released-as-uncertain (audio synth is silenced until the player
  lifts and re-strikes, which matches the physical ambiguity of the outage).
- The pressed key no longer flickers between the black key and the white key below under
  typical lateral tracking noise (≤ ~4 mm beyond the edge); higher noise can still cause a
  genuine slide as intended.
- 4 mm is a provisional default; it must be calibrated against real tracking data in
  Phase 2 (too large a value blurs intentional slides; too small re-introduces flicker).
- Structured due to a benchmark-discovered defect; this is the intended regression loop.

## Alternatives considered

- **Fixed post-loss suppression timer (e.g., 500 ms):** arbitrary; fails if the player keeps
  holding longer than the timer and still cannot distinguish a fresh press from a held
  finger. Lift/move-based re-arming matches physical semantics. Rejected.
- **Globally expand black-key footprints (`edge_tolerance_m`):** helps black edges but
  distorts white-white boundaries and does not address re-press after loss. Using
  `edge_tolerance_m` for candidate lookup remains available for other uses. Rejected as
  the primary fix.
- **Fix only in fusion (drop repeated ESTIMATED onsets after an UNCERTAIN release):**
  fusion lacks per-finger geometry and would also drop legitimate quick re-strikes. The
  contact engine is the right owner. Rejected.

## References

- `src/core/contact/piano_contact_recognition_engine.gd`
- `tests/test_contact_engine.gd` (14 tests)
- `docs/testing/SIMULATED_PARITY_BENCHMARK.md`
- `docs/TECHNICAL_REQUIREMENTS.md` §3.3, `docs/interfaces/CORE_CONTRACTS.md` §6
