# Agent report — Core & Prototype Implementation (Principal Architect / Lead XR Engineer) — 2026-12-26

## What was investigated / decided

- Inspected environment: empty repo, WSL2 Linux x86_64, no headset/XR runtime, no Godot
  preinstalled, Python 3.14, git available. Verified Godot 4.8-stable headless works and
  Vendors 5.2.1 addon available (inspected, not vendored due to licensing).
- Verified Godot 4.8 `xr/openxr/reference_space` mapping from `modules/openxr/openxr_api.cpp`
  (0=LOCAL, 1=STAGE, 2=LOCAL_FLOOR) → configured LOCAL_FLOOR.
- Coordinated four parallel research agents (hand/CV, piano recognition, platform/MIDI,
  audio/licensing); reviewed outputs and wrote architecture, requirements, ADRs, contracts,
  spatial design, risk register, roadmap and testing docs.

## What was implemented

- **Core (pure GDScript, 10 modules + tests):** domain model; calibration engine + profile
  store; MIDI parser + input engine + backend contract; `PianoHandTrackingEngine` + provider
  base/null provider + `FingerTrackingState`; hand-contact recognition engine; sensor fusion;
  musical timeline + gameplay judge; placeholder wavetable synth; platform capability
  descriptors.
- **App/prototype:** world-locked spatial scene (`PianoWorldAnchor`/`PianoKeyboardView`/
  `FallingNotesView`), desktop preview + XR entry path, utility HUD, two-row QWERTY
  simulation of both raw MIDI bytes and fingertip contact, virtual/muted sound toggle,
  fingering toggle, demo score, audio pump, `--selftest` end-to-end harness.
- **Tooling:** dependency-free test runner, `scripts/test.sh`, `scripts/smoke.sh`, `Makefile`,
  `tools/check_docs.py`, `gdlintrc`, `.forgejo/workflows/ci.yml`, README/CONTRIBUTING/standards/
  security docs.

## Files changed

- `project.godot`, `scenes/main.tscn`, `src/core/**`, `src/spatial/**`, `src/platform/**`,
  `src/app/**`, `tests/**`, `scripts/**`, `tools/check_docs.py`, `Makefile`, `.gdlintrc`,
  `.gitignore`, `.editorconfig`, `LICENSE`, `icon.svg`, `icon.svg.import`,
  `openxr_action_map.tres`, `README.md`, `CONTRIBUTING.md`, `.forgejo/workflows/ci.yml`,
  `docs/**` (new project/architecture/ADR/testing docs; research docs written by research agents).

## Tests performed / passed / failed

- `godot --headless --xr-mode off --path . --import` → OK.
- `./scripts/test.sh` → **99/99 passing** (~0.45 s) [snapshot 2026-12-26; see README for current counts]: calibration 9, hand domain 7, hand
  tracking engine 8, MIDI parser 12, MIDI engine 10, contact 13, fusion 15, gameplay 14,
  synth 8, platform 3.
- `./scripts/smoke.sh` → scene smoke 30 frames exit 0; `--selftest` PASS:
  - MIDI simulation phase: 6 judged / 6 confirmed / 6 PERFECT / 0 miss / 0 extra / combo 6 / synth active.
  - Hand-contact simulation: 3 estimated hits / 3 provisional / 0 miss.
  - Muted phase: 5 hand hits total, synth inactive, recognition continues.
  - Fingering toggle to GUIDANCE + restart resets judgements, keeps mode.
- `gdformat --check src tests` → clean; `gdlint src tests` → no problems (gdtoolkit 4.8.0).
- Bug found and fixed by self-test: R/P/G control keys collided with new piano key mapping
  (pressing F4 restarted the song) → controls moved to F1 (sound), F2 (fingering), F5 (restart).
- Headless tests need `--xr-mode off`; without an OpenXR runtime the loader keeps the process
  alive after `quit()`.
- `--quit-after` prints a harmless AudioStreamGenerator leak warning; normal quit path cleans up.

## Known limitations & unverified items

- **No hardware testing at all** (Quest 3, PICO 4, PICO 4 Ultra, MIDI keyboards): every L3
  procedure remains "Not yet verified (no hardware attached)".
- Not implemented: native OpenXR hand provider, Android MIDI plugin/backend, calibration wizard
  UI, SoundFont/production audio, camera/visual detection, audio input, 3D hand visuals,
  virtual-piano interaction, practice/loop/speed/metronome, Score Studio/OMR/fingering engine,
  passthrough environments, Android export presets/CI build job.
- Thresholds/fusion windows/timing scoring are provisional defaults, not measured/tuned.
- Prototype synth is placeholder; "Ode to Joy" demo is public-domain excerpt only.
- Meta SDK/LGPL/AGPL/SoundFont licensing constraints remain to be resolved before distribution.

## Dependencies introduced

- Runtime: none beyond Godot 4.8 (MIT). Developer-only: gdtoolkit 4.8.0 (format/lint, not
  runtime), optional Python 3 for docs-check. No third-party GDScript addons, SoundFonts,
  samples, binaries, proprietary plugins or paid services added to the repository.

## Recommended next steps

1. Phase 1 hardware track: Android/Gradle + vendor presets → first ARM64 APK → T1/T2/T3/T4/T5/T7.
2. Android MIDI plugin/backend (USB first, then BLE), measured latency and compatibility list.
3. Native OpenXR hand provider + baseline capture; then calibration wizard UI and spatial acceptance.
4. Keep running `make verify`; add Android build job to CI once toolchain is integrated.
