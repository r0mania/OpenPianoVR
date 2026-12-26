# Contributing to OpenPianoVR

Thank you for helping build an open, hardware-agnostic piano learning application.

## Before you start

1. Read [docs/PROJECT_CHARTER.md](docs/PROJECT_CHARTER.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
   and [docs/DEVELOPMENT_STANDARDS.md](docs/DEVELOPMENT_STANDARDS.md).
2. Check [docs/ROADMAP.md](docs/ROADMAP.md) for the current phase. Do not start
   Phase 8 features while core interaction requirements are open.
3. For anything that changes an interface, data model, dependency or platform behaviour,
   open an issue or ADR first (see `docs/adr/`).

## Development workflow

- Branch from `main` (one branch/worktree per independent task).
- Keep `main` buildable and all tests green.
- Work in small, verifiable increments: code + tests + docs + licence check.
- Use Conventional Commits (`feat(midi): ...`, `fix(contact): ...`, `docs: ...`).
- One logical change per pull request; avoid mixing refactors with behaviour changes.
- Never commit secrets, keystores, device dumps, sound fonts or third-party binaries without
  a licence audit entry.

## Definition of done

A task is complete only when:

- [ ] Code exists and compiles (Godot 4.8+ headless import succeeds).
- [ ] Unit/integration tests cover the new behaviour and pass (`make test`).
- [ ] Scene/self-test passes when app flow is affected (`make smoke`).
- [ ] `gdformat --check` and `gdlint` pass (optional local tools; CI enforces).
- [ ] `make docs-check` passes and relevant docs/ADRs/interfaces are updated.
- [ ] New dependencies are recorded in `docs/DEPENDENCIES.md`, `LICENSE_AUDIT.md`,
      `THIRD_PARTY_NOTICES.md` and `SOFTWARE_BILL_OF_MATERIALS.md`.
- [ ] Hardware claims state device, OS, build ID, procedure, logs and result — or are
      explicitly labelled **Not yet verified (no hardware attached)**.
- [ ] A structured report is added to `docs/agent-reports/` (or the PR description follows
      the template).

## Adding a dependency

All new dependencies must be free and open source (OSI-approved preferred) unless an
isolated hardware adapter is unavoidable. Before adding one, answer in the PR:

- Does an existing dependency or OpenXR/Android API already solve this?
- What is the exact version and licence of **each** component, including bundled binaries,
  models/weights, data and assets?
- Does it work on Android ARM64 standalone headsets, not just desktop?
- Is it mandatory or optional? Does it introduce a proprietary dependency?
- What is the maintenance/removal cost?

Update the dependency register and SBoM; do not vendor large binaries into the repository.

## Reporting bugs and security issues

- Bugs: open an issue with reproduction steps, expected/actual behaviour, engine version
  and logs. For rendering/spatial bugs include headset, OS build and camera pose.
- Security or privacy issues (camera/mic handling, permission bypass, data exposure): do
  **not** open a public issue; follow [docs/SECURITY_AND_PRIVACY.md](docs/SECURITY_AND_PRIVACY.md).

## Code of conduct

Be respectful, constructive and patient. Harassment, discrimination or personal attacks
are not tolerated. This project follows the spirit of the
[Contributor Covenant v2.1](https://www.contributor-covenant.org/version/2/1/code_of_conduct/).
Report concerns privately to the maintainers.

## Licensing of contributions

By contributing you agree that your contributions are licensed under the project's
Apache-2.0 licence (`LICENSE`) and that you have the right to submit them. Do not paste
code, assets, sound fonts, scores or model weights with incompatible licences.
