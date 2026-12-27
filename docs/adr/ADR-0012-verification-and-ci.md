# ADR-0012: Verification model, self-hosted CI and hardware evidence labels

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / QA & Performance Engineer
- **Related:** `testing/TEST_STRATEGY.md`, `testing/HARDWARE_TEST_PLAN.md`, `testing/hardware-test-log.md`

## Context

The project explicitly forbids claiming hardware compatibility because code builds or an API
exists. Development happens partly without devices and must remain verifiable by
contributors and agents. CI must be free and self-hostable (Forgejo Actions / Woodpecker)
and check formatting, tests, docs and licence completeness. Hardware tests require a
repeatable evidence record.

## Decision

1. **Four verification levels:**
   - **L0 Static:** Godot import/compile, `gdformat --check`, `gdlint`, `tools/check_docs.py`.
   - **L1 Unit:** headless GDScript tests (`scripts/test.sh`, 125 tests) required for every
     engine change, including failure/uncertainty cases.
   - **L2 App simulation:** 30-frame headless scene smoke + scripted end-to-end self-test
     (`scripts/smoke.sh`, `-- --selftest`) exercising MIDI-sim → hand-contact-sim → muted
     mode → fingering toggle → restart.
   - **L3 Hardware:** real-device procedures in `HARDWARE_TEST_PLAN.md`, recorded in
     `hardware-test-log.md` with device, OS/SDK/firmware, build id/commit, Godot/plugin
     versions, procedure, actual result, logs, known issues. Everything not yet run is
     labelled **Not yet verified (no hardware attached)**.
2. **CI:** `.forgejo/workflows/ci.yml` is the primary self-hostable workflow and
   `.github/workflows/ci.yml` mirrors it on GitHub hosting; it runs on push/PR: docs check, gdtoolkit format/lint,
   official Godot 4.8-stable download, unit tests, smoke/self-test. It uses no paid
   services; Android build job is added once the Android/Gradle toolchain is integrated.
3. **Evidence tags:** research docs distinguish `[Vendor]`, `[Engine]`, `[Community]` and
   app-level device-test status; statuses use the fixed vocabulary (Officially supported /
   Supported with restrictions / Experimental / Not available / Not yet verified).
4. **Benchmarks:** any accuracy/latency/performance claim must state procedure, device,
   sample size and units, or be labelled provisional target. Phase gates cannot close on
   desktop-only evidence for hardware requirements.
5. **Release rule:** no release tag until L0–L2 pass, required L3 records exist for claimed
   devices, licence audit is complete and risks are reviewed.

## Consequences

- Contributors get fast automated verification without hardware; agents' work is checked
  uniformly.
- The gap between "L2 passing" and "L3 verified" is explicit in docs and reports.
- CI depends on downloading the official Godot binary; mirroring/caching can be added for
  self-hosted runners. Docker-based Android build caching comes later.
- Hardware test log discipline adds overhead per device but prevents regressions and
  unsupported claims (e.g. PICO 4 Ultra crash #525, Quest 3 camera permission prompts).

## Alternatives considered

- **Only unit tests on desktop:** would overstate readiness and miss device-only failures
  (audio latency, loader crashes, permissions); rejected.
- **Require hardware in CI:** unavailable/expensive and not self-hostable; rejected.
- **GitHub-only CI:** project prefers self-hostable Forgejo; the workflow syntax is
  compatible with common Actions runners and can be mirrored.

## References

- `.forgejo/workflows/ci.yml`, `scripts/test.sh`, `scripts/smoke.sh`, `tools/check_docs.py`
- `docs/testing/*`, `docs/PLATFORM_COMPATIBILITY_MATRIX.md`
