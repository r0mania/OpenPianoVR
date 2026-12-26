# ADR-0003: Normalized 26-joint hand model and provider abstraction

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Hand Tracking Research Engineer
- **Related:** `HAND_TRACKING_RESEARCH.md`, `interfaces/CORE_CONTRACTS.md`, ADR-0004

## Context

OpenPianoVR must support Meta Quest 3, PICO 4 and PICO 4 Ultra (and later other OpenXR
devices) without letting vendor-specific hand APIs leak into recognition or gameplay. The
recognition engine needs fingertip positions, joint chains, finger orientation/flexion,
velocities and confidence in a stable coordinate space. OpenXR `XR_EXT_hand_tracking`
defines 26 joints per hand but (verified in the Khronos spec) **no scalar confidence** and
no contact/press semantics.

## Decision

1. Define `NormalizedHand` mirroring the OpenXR 26-joint hierarchy: palm(0), wrist(1),
   thumb(2–5), index(6–10), middle(11–15), ring(16–20), little(21–25); include per-joint
   validity, positions in metres, hand id, timestamp_us, `tracked`, `space_id`, and an
   optional derived `confidence` (with `confidence_available` flag).
2. Recognition engines consume hands in **piano-local space**; providers are responsible
   for converting from tracking space using the world-locked piano transform.
3. Finger numbering is fixed: 1 thumb … 5 little; every finger event carries hand + finger
   (`RightHand + Finger3`). `HandFrame` holds at most one left and one right hand per tick.
4. Hand tracking is accessed through a provider interface (future `HandTrackingProvider`);
   the primary source is native OpenXR hand tracking via the vendor/generic provider.
   Camera-based estimation (e.g. MediaPipe) is an optional fallback/enhancement, not a
   replacement for the normalized contract.
5. Confidence is **derived** by each provider from valid/tracked joint bits, radius and
   motion sanity, and optional vendor extension outputs (e.g. FB aim/pinch flags). The
   derivation must be documented and tested per provider; OpenXR does not supply it.

## Consequences

- One recognition/contact implementation works across devices and the virtual piano.
- Joint layout is lossless for OpenXR data; helpers derive fingertip validity, direction
  and flexion without extra native dependencies.
- Providers must implement space conversion and confidence derivation carefully; these
  are the main per-device code and test targets.
- Existing unit tests build synthetic hands directly in piano-local space via
  `set_fingertip()`, keeping the core deterministic and hardware-free.

## Alternatives considered

- **Store only 5 fingertips + wrist:** loses joint/flexion/orientation data and cannot
  visualise hands or support future ergonomic metrics.
- **Vendor-specific hand structures:** violates the hardware-agnostic core and would
  duplicate recognition code.
- **Use MediaPipe as the primary model on-device:** requires camera frames (not available
  on PICO 4), adds heavy native dependencies and latency; native OpenXR tracking is the
  researched primary path. Revisit only if Phase 2 measurements demand it.

## References

- Khronos OpenXR `XR_EXT_hand_tracking` (registry), `docs/HAND_TRACKING_RESEARCH.md`
- `src/core/domain/normalized_hand.gd`, `src/core/domain/hand_frame.gd`
- `docs/interfaces/CORE_CONTRACTS.md` §2–3
