# Agent report — Hand Tracking Research Engineer + Computer Vision Engineer — 2026-12-26

## What was investigated

- OpenXR `XR_EXT_hand_tracking` (rev 4): 26 joints, radius, valid/tracked bits, optional
  velocities, convention; vendor/extension set (`XR_FB_hand_tracking_aim`, `_capsules`,
  `_mesh`, `XR_META_simultaneous_hands_and_controllers`, `XR_META_hand_tracking_microgestures`,
  `XR_EXT_hand_interaction`, `XR_EXT_hand_joints_motion_range`, `XR_EXT_uuid`, etc.).
- Godot 4.8 hand tracking (`XRNode3D` + skeleton + `XRHandModifier3D`, OpenXR hand tracking
  tutorial) and Godot OpenXR Vendors 5.2.1 hand tracking features for Meta and PICO.
- MediaPipe Hand Landmarker (21 landmarks + world landmarks + handedness, Apache-2.0,
  latency figures) and alternative open-source CV models/datasets.
- Camera access for CV: Meta Quest 3 Passthrough Camera API (Camera2 based), PICO 4 Ultra
  `XR_PICO_camera_image`, PICO 4 limitations, Unity/Android bridging requirements.
- Visual key-press detection research, calibration CV (keyboard homography, markers), and
  staged experiment plan.

## What was implemented

- `docs/HAND_TRACKING_RESEARCH.md` (266 lines) and `docs/COMPUTER_VISION_RESEARCH.md` (285
  lines) with inline sources, verification labels, recommendation tables and experiment plans.
- No application code (research role).

## Files changed

- `docs/HAND_TRACKING_RESEARCH.md`, `docs/COMPUTER_VISION_RESEARCH.md`.

## Tests performed / passed / failed

- Documentation-only; factual claims cross-checked against Khronos registry, Godot docs, vendor
  docs, local Vendors 5.2.1 addon copy and Khronos OpenXR-Inventory (2026-12-26). No runtime
  tests possible (no hardware).

## Known limitations & unverified items

- **OpenXR has no scalar confidence field** and no contact/press semantics; confidence must be
  derived by providers (documented, influences `NormalizedHand.confidence_available`).
- No published Quest 3 / PICO 4 Ultra hand-tracking accuracy study was found (only Quest 2 data:
  1.1 cm fingertip error, 9.6° joint angle, 45 ms delay).
- Camera access on Quest 3/PICO 4 Ultra is not wrapped by Godot plugin; requires custom
  Android/native plugin; bridge feasibility unverified on Godot 4.8 + Vendors 5.2.1.
- PICO 4 Ultra crash report #525, microgesture/hand-interaction support on PICO, and PICO 4
  Ultra camera latency/FPS remain unverified.

## Dependencies introduced

- None shipped. Researched candidates: OpenCV (Apache-2.0), ONNX Runtime (MIT), MediaPipe
  (Apache-2.0), TFLite (Apache-2.0), ArUco/AprilTag (permissive); Ultralytics YOLO (AGPL-3.0)
  flagged as incompatible for linking.

## Recommended next steps

1. In Phase 1 measure native OpenXR hand tracking on Quest 3 and PICO 4 Ultra with the real
   provider (fingertip stability at keybed, tracking loss, latency, lighting, fast-motion mode).
2. Only after baseline: prototype a Quest 3 camera plugin for visual key/hand verification; keep
   it optional and excluded from common core.
3. Derive and document provider confidence; test contact thresholds against MIDI ground truth.
