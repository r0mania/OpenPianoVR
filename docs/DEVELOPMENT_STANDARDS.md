# Development Standards — OpenPianoVR

| Field | Value |
|---|---|
| Status | Active |
| Applies to | All source, tests, docs, CI and agent work |
| Engine baseline | Godot 4.8-stable (GDScript, standard build; no C#/.NET requirement) |
| Research/access date | 2026-12-26 |

## 1. Engineering principles

1. **Core first.** Physical piano interaction, hand/finger tracking, MIDI and accurate
   note/finger recognition outrank graphics and secondary features.
2. **Interfaces before implementations.** Define data structures and contracts before
   parallel work; gameplay never imports vendor classes.
3. **Small verifiable increments.** Every task produces something testable; `main` stays
   buildable at all times.
4. **Explicit uncertainty.** Never present an estimate as confirmed. Every detection has a
   timestamp, source, confidence and status.
5. **Reuse before inventing.** Check OpenXR, Godot, Android APIs, existing open-source
   projects and research before writing a new algorithm (see research docs).
6. **Open source by default.** No mandatory paid tooling, engines, APIs or services.
   Optional proprietary hardware adapters must be isolated and documented.
7. **Verify on hardware or say you did not.** A successful build or desktop run is not a
   device test.

## 2. Language and style (GDScript)

- Godot **4.8-stable**, tabs for indentation, LF endings, UTF-8, final newline
  (`.editorconfig`).
- Format with `gdformat` and lint with `gdlint` (config in `gdlintrc`, both from
  `gdtoolkit==4.8.0`). Line length limit 120 characters.
- Use static typing wherever practical (`var x: int = 0`, typed arrays, return types).
  Avoid untyped `Variant` in core code.
- One `class_name` per file, matching the file name in PascalCase (`piano_profile.gd` →
  `PianoProfile`). Private helpers start with `_`.
- Core engines in `src/core/` are `RefCounted` objects with **no scene-tree, rendering or
  vendor dependencies**. They receive timestamps explicitly and are deterministic.
- No autoloads/singletons for core logic; composition happens in `src/app/`.
- Signals for engine outputs, returned arrays for per-tick events. Never block on user UI.
- Units: **metres, seconds (or microseconds as named), MIDI note numbers 0–127, Hertz**.
  Always suffix variable names with units (`_us`, `_m`, `_mps`, `_hz`).
- Timestamps: monotonic microseconds (`Time.get_ticks_usec()` domain). Core code never
  reads the system clock directly — the caller passes `now_us`.
- Errors: use Godot `Error` constants; validate inputs at public boundaries; never crash on
  malformed external data (MIDI, profiles, detection streams).

## 3. Architecture rules

- `src/core/domain/` holds shared types only. `OPVRTypes` is the canonical enum/name table.
- Dependency direction: `app → spatial → core ← platform`. Core must never depend on
  `app`, `spatial` or `platform`. Platform adapters translate vendor APIs into core types.
- `PianoWorldAnchor` and `PianoRoot` are never parented to a camera/head. Only
  `PianoWorldAnchor.apply_profile()` changes the piano transform.
- Hand positions reaching recognition engines are in **piano-local space**. Providers
  convert from tracking space.
- New statuses/sources/events must be added to `OPVRTypes`, documented in
  `docs/interfaces/CORE_CONTRACTS.md` and covered by tests.
- Shared architectural decisions require an ADR in `docs/adr/` (`ADR-NNNN-title.md`,
  status Proposed/Accepted/Superseded).

## 4. Testing

- Runner: `tests/run_tests.gd` (extend `TestCase`; files `tests/test_*.gd`; methods
  `test_*`). Run `make test`.
- Each engine change requires unit tests for happy path **and** failure/uncertainty cases.
- App-flow changes require `make smoke` (scene smoke + `--selftest`).
- Fixing a bug requires a regression test that fails before the fix.
- Tests must not require hardware, network, GUI or paid services. Hardware procedures live
  in `docs/testing/HARDWARE_TEST_PLAN.md` and results in `hardware-test-log.md`.
- Performance/accuracy claims require measured data with procedure, environment and
  sample size; otherwise label as target or unverified.

## 5. Documentation

- Update docs in the same change as code. Obsolete statements are bugs.
- Research claims need an official source, paper or reproducible test with access date.
- Keep `docs/PROJECT_CHARTER.md`, `PRODUCT_REQUIREMENTS.md`, `TECHNICAL_REQUIREMENTS.md`,
  `ARCHITECTURE.md`, `ROADMAP.md`, `RISK_REGISTER.md`, `PLATFORM_COMPATIBILITY_MATRIX.md`
  and licensing documents in sync.
- `make docs-check` validates required files and headings.

## 6. Git, review and CI

- Branch names: `feat/...`, `fix/...`, `docs/...`, `chore/...`. Use worktrees for parallel
  agents; one contribution merged at a time.
- Conventional Commits. Small commits with clear scope.
- Every PR: formatting, lint, unit tests, scene self-test, docs check, licence check.
  CI workflow: `.forgejo/workflows/ci.yml` (Forgejo Actions, self-hostable).
- Review checklist: priority order respected, no vendor types in gameplay, explicit
  statuses, tests cover edge cases, docs/licences updated, hardware claims labelled.

## 7. Agent delegation and reporting

Before delegating, specify: **context, objective, scope, out-of-scope, interfaces,
dependencies, files allowed to modify, acceptance criteria, required tests, deliverables.**
Agents must not change shared architecture contracts; they report suggestions to the
Project Lead, who records decisions in ADRs.

Every agent/PR report uses this structure:

```
## Agent report — <role> — <date>
- What was investigated
- What was implemented
- Files changed
- Tests performed / passed / failed (commands + results)
- Known limitations & unverified items
- Dependencies introduced (licence, proprietary flag)
- Recommended next steps
```

## 8. Licensing hygiene

- Record every candidate/bundled dependency in `docs/DEPENDENCIES.md`,
  `docs/LICENSE_AUDIT.md`, `docs/THIRD_PARTY_NOTICES.md` and
  `docs/SOFTWARE_BILL_OF_MATERIALS.md`.
- Audit per vendor/component, never assume a repository's root licence covers all
  binaries (see Meta SDK component of Godot OpenXR Vendors).
- AGPL tools (Audiveris/homr) are optional host-side separate processes only. LGPL
  libraries (FluidSynth) require dynamic linking, notices and source offer. Never bundle
  SoundFonts, samples, fonts, scores or model weights without verified terms.
- The core must remain buildable and playable without any optional proprietary adapter.
