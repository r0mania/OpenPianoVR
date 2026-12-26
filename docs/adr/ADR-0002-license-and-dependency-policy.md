# ADR-0002: Project licence Apache-2.0 and open-source dependency policy

- **Status:** Accepted
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Open Source Compliance
- **Related:** `LICENSE`, `LICENSING_RESEARCH.md`, `DEPENDENCIES.md`, `LICENSE_AUDIT.md`

## Context

OpenPianoVR requires every technology used to develop, build, test and operate the product
to be free and open source (OSI-approved preferred). Some otherwise useful technologies
carry copyleft (AGPL Audiveris, LGPL FluidSynth), proprietary vendor terms (Meta SDK
components in Godot OpenXR Vendors), or are build tools with their own terms (Android SDK).
The project needs a clear, auditable policy rather than case-by-case surprises.

## Decision

1. License OpenPianoVR's own source under **Apache-2.0** (patent grant, OSI-approved,
   compatible with MIT/Apache/BSD/ISC dependencies and Android distribution).
2. **Mandatory runtime dependencies must be open source** with licences compatible with
   Apache-2.0 distribution; every dependency and asset (SoundFonts, samples, models/weights,
   fonts, scores) is recorded in `DEPENDENCIES.md`, `LICENSE_AUDIT.md`,
   `THIRD_PARTY_NOTICES.md` and `SOFTWARE_BILL_OF_MATERIALS.md`.
3. **Audit per component/vendor**, never assume a repository's root licence covers all
   included binaries. Exclude components with unknown licences (e.g. Lynx binaries).
4. **AGPL tools** (Audiveris, homr) are optional **separate host-side processes** only; no
   code linking or copying into the app; user-facing OMR output is verified/corrected.
5. **LGPL libraries** (FluidSynth) are optional, dynamically linked, shipped with licence
   text, notices and corresponding source/offer and relinkable packaging; static linking is
   rejected for the default distribution.
6. **Proprietary hardware adapters** (e.g. Meta SDK components) are permitted only when
   unavoidable, isolated behind adapters/export presets, documented, and never required for
   non-XR-specific core functionality; legal review is required before distribution.
7. No mandatory paid service, proprietary engine, paid API or subscription in core paths.
8. CI runs a documentation/compliance completeness check; releases block on unresolved
   licence findings.

## Consequences

- Clean, defensible licensing posture; some attractive options are excluded or constrained
  (AGPL OMR in-app, unverified SoundFonts, Lynx binaries, static FluidSynth).
- Meta-targeted builds may carry proprietary SDK terms; the generic Khronos-only build path
  must remain viable, and legal review is a release gate.
- Host-side Score Studio tooling may be AGPL as a separate program; distribution of a
  combined installer must keep processes and source obligations separate.
- Compliance maintenance cost is continuous; mitigated by templates, SBoM and CI checks.

## Alternatives considered

- **MIT for project code:** simpler but lacks an explicit patent grant and is less aligned
  with the licence mix of the ecosystem. Apache-2.0 chosen.
- **GPL-3.0 for the app:** ensures copyleft but complicates store/ecosystem compatibility
  and is incompatible with including proprietary Meta components in the same build.
- **Allow any vendor SDK freely:** rejected; violates the open-source requirement and risks
  licence contamination.

## References

- `docs/LICENSING_RESEARCH.md`, `docs/LICENSE_AUDIT.md`, `docs/DEPENDENCIES.md`
- `LICENSE` (Apache License 2.0)
