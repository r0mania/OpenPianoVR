#!/usr/bin/env python3
"""Lightweight documentation/compliance completeness check for OpenPianoVR.

This is an engineering guard-rail, not a legal audit. It verifies that the
required planning, research, licensing and architecture documents exist and
that the main license/dependency documents are not empty stubs. Exits non-zero
on missing or suspiciously short files.
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REQUIRED = {
    "LICENSE": 100,
    "README.md": 40,
    "docs/PROJECT_CHARTER.md": 40,
    "docs/PRODUCT_REQUIREMENTS.md": 60,
    "docs/TECHNICAL_REQUIREMENTS.md": 60,
    "docs/ARCHITECTURE.md": 80,
    "docs/ROADMAP.md": 50,
    "docs/PLATFORM_COMPATIBILITY_MATRIX.md": 100,
    "docs/HAND_TRACKING_RESEARCH.md": 80,
    "docs/PIANO_RECOGNITION_RESEARCH.md": 80,
    "docs/COMPUTER_VISION_RESEARCH.md": 60,
    "docs/MIDI_RESEARCH.md": 80,
    "docs/AUDIO_RESEARCH.md": 80,
    "docs/LICENSING_RESEARCH.md": 80,
    "docs/SPATIAL_DESIGN.md": 50,
    "docs/RISK_REGISTER.md": 40,
    "docs/DEPENDENCIES.md": 60,
    "docs/LICENSE_AUDIT.md": 60,
    "docs/THIRD_PARTY_NOTICES.md": 60,
    "docs/SOFTWARE_BILL_OF_MATERIALS.md": 40,
    "docs/DEVELOPMENT_STANDARDS.md": 40,
    "docs/SECURITY_AND_PRIVACY.md": 30,
    "docs/testing/TEST_STRATEGY.md": 40,
    "docs/testing/HARDWARE_TEST_PLAN.md": 50,
    "docs/testing/hardware-test-log.md": 30,
    "docs/interfaces/CORE_CONTRACTS.md": 60,
    "docs/agent-reports/PHASE_0_REPORT.md": 40,
}
# Mandatory dependency sections inside the dependency register / SBoM.
DEPENDENCY_COLUMNS = ["License", "Redistribution", "Commercial", "Optional", "Proprietary"]


def main() -> int:
    errors: list[str] = []
    warnings: list[str] = []
    for rel, min_lines in REQUIRED.items():
        path = ROOT / rel
        if not path.exists():
            errors.append(f"missing required file: {rel}")
            continue
        lines = path.read_text(encoding="utf-8", errors="replace").count("\n") + 1
        if lines < min_lines:
            errors.append(f"{rel}: only {lines} lines (expected >= {min_lines})")

    dep = ROOT / "docs/DEPENDENCIES.md"
    if dep.exists():
        text = dep.read_text(encoding="utf-8", errors="replace").lower()
        for column in DEPENDENCY_COLUMNS:
            if column.lower() not in text:
                errors.append(f"docs/DEPENDENCIES.md: missing audit column keyword '{column}'")

    adr_dir = ROOT / "docs/adr"
    adrs = sorted(adr_dir.glob("ADR-*.md")) if adr_dir.exists() else []
    if len(adrs) < 3:
        errors.append(f"docs/adr: expected >= 3 ADRs, found {len(adrs)}")
    for adr in adrs:
        text = adr.read_text(encoding="utf-8", errors="replace")
        for marker in ("Status", "Context", "Decision", "Consequences"):
            if marker not in text:
                warnings.append(f"{adr.name}: missing '{marker}' section")

    for warning in warnings:
        print(f"WARN  {warning}")
    for error in errors:
        print(f"ERROR {error}")
    if errors:
        print(f"docs-check: FAILED ({len(errors)} errors, {len(warnings)} warnings)")
        return 1
    print(f"docs-check: OK ({len(REQUIRED)} required files, {len(adrs)} ADRs, {len(warnings)} warnings)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
