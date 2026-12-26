# ADR-0005: World-locked piano anchor, LOCAL_FLOOR reference space, interface separation

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / XR Platform Engineer
- **Related:** `SPATIAL_DESIGN.md`, `PRODUCT_REQUIREMENTS.md` SPA-01..07, ADR-0006

## Context

The piano overlay must feel physically attached to the real instrument. Conventional
head-locked 2D UIs break this illusion: moving the head changes apparent key positions and
scale. The player must be able to lean, look down/sideways, move laterally and back while
the keyboard keeps its calibrated world transform and falling notes stay aligned. The app
must request a floor-relative reference space and never let utility menus move the piano.

## Decision

1. **Hierarchy:** `PianoWorldAnchor` (world-locked, at reference-space origin) →
   `PianoRoot` (fixed calibrated transform from `PianoCalibrationEngine.keyboard_transform`)
   → `KeyboardGeometry`, `FallingNotes`, `HitZone`, `HandVisualizations`, `ScoreIndicators`.
   The anchor rejects any `Camera3D` ancestor at runtime.
2. **Transform mutability:** only `PianoWorldAnchor.apply_profile(profile)` changes the
   piano transform (on calibration). No runtime code reads camera distance/pose to move or
   scale the piano or cascade.
3. **Reference space:** request `LOCAL_FLOOR` via `xr/openxr/reference_space=2` (Godot 4.8
   maps 0=LOCAL, 1=STAGE, 2=LOCAL_FLOOR and emulates LOCAL_FLOOR from STAGE/LOCAL when
   unavailable). Placement values (`anchor_position_m`, `anchor_rotation_deg`) are stored
   in the profile relative to the reference-space origin.
4. **Interface separation:** spatial elements are children of `PianoRoot` (piano-local
   coordinates). Utility UI may be head-relative (desktop `CanvasLayer`; XR `Label3D` under
   `XRCamera3D`) but must never take control of the piano transform.
5. **Near-field:** desktop preview near plane 0.03 m, far 50 m; XR near-plane value is
   validated on device. Clipping problems are solved with near-plane/depth settings and
   opaque geometry, never by moving the piano per frame.
6. **Recalibration:** runtime recentring is handled by the runtime; calibration profiles are
   persisted so placement can be restored or recovered via a controlled recalibration flow.
   Spatial anchors are optional enhancements, not correctness dependencies.

## Consequences

- Piano and falling notes are testable in piano-local space without scene-tree or XR
  hardware; desktop preview and XR share the same geometry.
- Calibration is the only source of piano placement; moving the piano in the room requires
  updating a profile (by design).
- On-device spatial acceptance tests (10 steps in `SPATIAL_DESIGN.md`) are mandatory before
  any spatial claim; they are currently unexecuted.
- Utility HUD in XR is deliberately minimal/head-relative; it must not be confused with
  spatial interface or block the instrument.

## Alternatives considered

- **Head-locked piano/UI (camera child or camera-follow):** rejected; breaks physical
  alignment, scale and perspective.
- **Anchor the piano to the room/stage via custom anchors only:** vendor-specific and not
  uniformly available in Godot Vendors 5.2.1 (PICO anchors not wrapped); optional later.
- **Adjust piano scale/position dynamically based on head distance:** explicitly rejected;
  dimensions must remain real.

## References

- `src/spatial/piano_world_anchor.gd`, `src/spatial/piano_keyboard_view.gd`,
  `src/spatial/falling_notes_view.gd`, `src/app/main.gd`
- Godot 4.8 `modules/openxr/openxr_api.cpp` (reference_space mapping)
- `docs/SPATIAL_DESIGN.md`
