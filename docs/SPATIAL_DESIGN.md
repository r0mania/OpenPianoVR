# Spatial Design — OpenPianoVR

| Field | Value |
|---|---|
| Status | Baseline design; desktop preview implemented, **on-device spatial tests not yet executed** |
| Date | 2026-12-26 |
| Related | ADR-0005, `ARCHITECTURE.md` §7, `PRODUCT_REQUIREMENTS.md` SPA-01..07 / ENV-01..03 |
| Implementation | `src/spatial/piano_world_anchor.gd`, `piano_keyboard_view.gd`, `falling_notes_view.gd`, `src/app/main.gd` |

## 1. Core principle

The piano and its spatial interface exist in **world space**, anchored to a stable XR
reference space. The player can lean forward, lower or raise their head, look sideways,
move laterally/backwards, return and recentre — the keyboard keeps its physical dimensions,
the notes keep their key alignment, and the cascade never moves to follow the head.

> The application must never behave like a 2D screen floating in front of the user's face.
> The player should feel the virtual interface is physically attached to the piano.

## 2. Reference spaces and world transform

| Aspect | Decision |
|---|---|
| Requested reference space | **LOCAL_FLOOR** (`xr/openxr/reference_space=2` in Godot 4.8; mapping verified in `modules/openxr/openxr_api.cpp`: 0 LOCAL, 1 STAGE, 2 LOCAL_FLOOR) |
| Fallback | Godot emulates LOCAL_FLOOR from STAGE/LOCAL when unsupported (`openxr_api.cpp`), preserving floor-relative origin where possible |
| Why LOCAL_FLOOR | Seated/standing piano play needs a floor-relative, gravity-aligned origin; the keyboard is placed at a physical table/keyboard height above the floor origin |
| World origin | XR reference-space origin at floor; `Main` is the reference-space root |
| Piano anchor | `PianoWorldAnchor` at world origin, world-locked; `PianoRoot` child transform = `PianoCalibrationEngine.keyboard_transform(profile)` (default position (0, 0.78, −0.50) m, rotation 0) |
| Persistence | Platform spatial anchors (Quest/PICO) are investigated as an optional enhancement (Phase 6); correctness must not depend on them |
| Stage recents | Recentring/reference-space change is owned by the runtime; the piano stays at its calibrated transform relative to the current reference space. Calibration is persisted in `PianoProfile`; a controlled recalibration flow is offered if the coordinate frame changes (Phase 1/6) |

## 3. Coordinate systems

- **Piano-local space:** origin at keyboard centre, top surface of white keys at the front
  edge. +X right (higher pitch), +Y up, +Z towards player. Keys extend −Z from 0 to
  −white_key_depth. Black keys rise to +black_key_height.
- **World space:** reference-space origin. `world = PianoRoot.global_transform * local`.
  `PianoWorldAnchor.piano_to_world()` / `world_to_piano()` are the only conversions.
- **Hand recognition space:** providers must convert tracking-space joints into piano-local
  metres before contact recognition. For desktop simulation, tips are generated directly in
  piano-local space. (Native provider: `world_to_piano()` on OpenXR joint poses.)
- **Falling-note space:** piano-local. Note X = key centre, width proportional to key width.
  Bottom edge reaches `hit_line_y = 0.035 m` exactly at `note.start_us`; approach time 2.5 s
  over fall height 0.55 m. White-note lane hovers over exposed white-key fronts
  (z = −0.055 m), black-note lane over the black-key footprint.

## 4. Scene hierarchy and ownership

```
Main (world origin)
├── PianoWorldAnchor                  world-locked; asserts no Camera3D ancestor
│   └── PianoRoot                     fixed calibrated transform (only apply_profile changes it)
│       ├── KeyboardGeometry          keys from PianoCalibrationEngine layout
│       ├── FallingNotes              world-locked cascade
│       ├── HitZone                   strike line reference
│       ├── HandVisualizations        (3D hand meshes — Phase 1/6)
│       └── ScoreIndicators           (hit feedback — Phase 4)
├── XROrigin                          floor-relative XR origin (XR only)
│   └── XRCamera3D                    tracked head pose
├── DesktopPreviewCamera              falls back when no XR runtime is present
└── UtilityHUD                        head-relative quick info/controls, never controls piano
```

`PianoWorldAnchor` invariants (enforced in code):

- `_assert_not_camera_ancestor()` rejects any camera ancestor and is re-checked on attach.
- `apply_profile()` is the **only** method that changes `PianoRoot.transform`; no code reads
  camera distance to scale or reposition the piano.
- `is_world_locked()` is always true; calibration count is tracked for tests/diagnostics.

## 5. Interface separation

| Category | Elements | Attachment rule |
|---|---|---|
| **Spatial interface** | Keyboard, falling notes, hit zones, hand visualisations, score indicators attached to the instrument | World-locked via piano root; never head-relative |
| **Utility interface** | Small menus, settings, quick status/controls | May be head-relative (desktop `CanvasLayer`; XR `Label3D` child of `XRCamera3D` at (0, −0.26, −0.9)). Must never take control of piano spatial transform |

## 6. Near-field and stereo rendering

- **Desktop preview camera:** near plane 0.03 m, far plane 50 m (ratio ≈ 1667) to allow
  close key inspection without z-fighting; key/falling-note materials are unshaded or
  roughness-based with no heavy transparency.
- **XR near plane:** verify project/renderer setting on device; Unity/Godot VR guidance
  commonly uses ≥ 0.05–0.1 m near plane for depth precision; we must test whether 0.03 m
  causes depth artifacts in stereo on Quest 3/PICO before adopting. Keep keys/notes opaque
  (no transparent sorting near the face).
- **No per-frame piano movement to solve clipping.** If a closer viewing mode is ever
  required, it must preserve the world transform (e.g. move the player/origin, not the
  piano).
- **Depth submission / foveation:** evaluate on device; Godot 4.8 has OpenXR foveation,
  depth submission and (PICO 4 Ultra) known loader crash #525 when eye-tracked foveation is
  enabled — test and document.

## 7. Three playing environments

| Mode | Description | Technical approach | Status |
|---|---|---|---|
| **A — MR Physical Piano** | Real room visible through passthrough; real keyboard calibrated; falling notes above real keys | OpenXR passthrough (vendor runtime), world-locked piano root, optional camera-based calibration/visual key verification (separate optional adapter) | Design only; project currently uses opaque studio background |
| **B — Immersive VR Virtual Piano** | Fully virtual studio with virtual keyboard | Same piano root/views using virtual keyboard profile, VR environment/skybox | Partial (studio env + 3D keyboard exist; no VR-specific environment polish or virtual-key interaction yet) |
| **C — Hybrid VR Physical Piano** | Virtual environment with the physical keyboard visible/aligned | Passthrough windows/portals/selective passthrough, composition layers, spatial anchors; always provide a fallback (e.g. camera feed quad or overlay) on devices lacking a technique | Design only |

Cross-platform stability outranks advanced visual effects: Mode C effects must never
regress spatial stability or require proprietary extensions in the common core.

## 8. Occlusion, tracking volume and hands

- Hand visualisations belong under `HandVisualizations` (piano root) using piano-local
  tracked joints; occlusion handling is explicit in `PianoContactRecognitionEngine`
  (80 ms hold → `UNCERTAIN tracking_lost`).
- Fingers leaving/re-entering the tracking volume must not fabricate presses; the state
  machine requires fresh press criteria after tracking loss.
- Lighting and hand-size variation are provider-level concerns; thresholds are provisional
  until measured (Phase 2).

## 9. Spatial acceptance procedure (per device)

Record device, OS build, Godot/plugin versions, profile id, build hash, operator, date.
Use the 88-key default profile or the largest available keyboard. Capture mixed-reality
video or screenshots plus numeric logging (piano root transform, camera pose, key
alignments) for evidence.

| Step | Action | Pass criterion |
|---|---|---|
| 1 | Start at normal seated/standing playing position; complete calibration | Keys visually align with real keys; falling notes land over correct keys (error target ≤ 3 mm calibration RMSE, see benchmarks) |
| 2 | Move head close to the keys (within ~15 cm) | Keys keep real size/position; no jumping; near keys not clipped away; notes stay aligned |
| 3 | Lean forward significantly | Perspective changes naturally; piano root transform unchanged; notes align |
| 4 | Look down at keys | No shift/re-render jump; interface remains world-locked |
| 5 | Move sideways left and right | No lateral drift of piano relative to real instrument; cascade does not follow head |
| 6 | Look at left edge of keyboard | Left keys/notes aligned; no scale change |
| 7 | Look at right edge of keyboard | Right keys/notes aligned; no scale change |
| 8 | Move backwards | Piano does not approach/scale with head; alignment preserved |
| 9 | Return to original position | Geometry identical to step 1 within measurement noise |
| 10 | Trigger recentring (system and app flow) | Piano remains correctly placed relative to real keys or a controlled recalibration flow starts; no silent calibration loss |

Additional checks: 30 s fast head motion loop for stability; stereo comfort (no flicker,
no z-fighting, readable text); frames-per-second not regressed by falling-note updates.

**Current test status:** not executed on any device (no hardware attached). Only headless
scene smoke (30 frames) and the scripted end-to-end self-test run on the development host.
On desktop preview, the anchor/hierarchy invariants are covered by code review and smoke
execution, not by a perceptual VR test. Results will be recorded in
`docs/testing/hardware-test-log.md`.

## 10. Open spatial questions to resolve on hardware

- Exact near-plane value that avoids stereo depth artifacts while letting keys be inspected
  closely.
- Behaviour of LOCAL_FLOOR on each runtime (Quest/PICO) and emulation path on first run.
- Passthrough blend mode, composition layer support and performance cost per vendor.
- Whether calibration needs a "recentre keyboard" gesture after runtime recentring, and how
  to detect reference-space changes (Godot OpenXR signals) to prompt controlled recovery.
- Camera/passthrough access only via optional vendor plugin; validate FOV coverage of a
  seated piano posture before relying on camera-based visual key detection.
