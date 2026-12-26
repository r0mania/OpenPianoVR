# ADR-0001: Godot 4.8 + OpenXR + Godot OpenXR Vendors as engine and XR platform

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect
- **Related:** `PLATFORM_COMPATIBILITY_MATRIX.md`, `LICENSE_AUDIT.md`, ADR-0002, ADR-0011

## Context

OpenPianoVR must be fully open source, run standalone on Meta Quest 3, PICO 4 and PICO 4
Ultra, support hand tracking, passthrough, world-locked 3D rendering and Android plugins
(MIDI/camera), and remain developable without paid tools or licences. Unity is excluded by
the open-source requirement.

## Decision

Use **Godot 4.8-stable** (MIT) with the Mobile renderer, GDScript for the core and app, and
**OpenXR** through Godot's built-in OpenXR module (`xr/openxr/enabled=true`). Vendor loaders
and extensions come from **Godot OpenXR Vendors 5.2.1-stable** with one Android export
preset per vendor (Meta preset and PICO preset each bundle the Khronos loader). Keep the
core independent of vendor code; vendor components are optional/isolated adapters. Pin
versions and re-audit on upgrade.

## Consequences

- Fully open-source toolchain, small runtime footprint, headless CLI suitable for CI and
  deterministic GDScript tests.
- Android export requires Android SDK/JDK/Gradle and vendor plugin AARs; Godot's stock
  Android audio driver uses OpenSL ES (no Oboe/AAudio in 4.8), creating a latency risk
  (R-05) that may require a GDExtension/native audio path.
- Godot OpenXR Vendors 5.2.1 is mixed-licence: Meta components carry the proprietary
  Oculus/Meta SDK licence and Lynx binaries have no licence file. These must be reviewed
  and excluded/isolated as required before distribution (R-06, R-07).
- Camera image access (Quest PCA, PICO camera image) is not wrapped by the plugin and
  requires custom Android/native code later.
- Godot 4.8 + Vendors 5.2.1 compatibility on each headset is declared, not yet verified
  on device (including PICO 4 Ultra crash report #525); Phase 1 must test it early.

## Alternatives considered

- **Unity/Unreal:** proprietary licences and/or paid revenue terms; violates the absolute
  open-source requirement. Rejected.
- **Custom OpenXR C++ engine / Bevy / Unreal OSS forks:** much higher effort for XR
  deployment, Android export and tooling; Godot offers the best open-source balance and an
  active OpenXR vendor plugin.
- **Godot 4.6/4.7:** older baseline; 4.8-stable is current, and Vendors 5.2.1 targets
  Godot ≥ 4.6. Risk tracked for early validation.

## References

- https://godotengine.org/releases/4.8/
- https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable
- https://docs.godotengine.org/en/stable/tutorials/xr/
- `docs/PLATFORM_COMPATIBILITY_MATRIX.md`, `docs/LICENSE_AUDIT.md`
