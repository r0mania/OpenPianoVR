# Project Charter — OpenPianoVR

| Field | Value |
|---|---|
| Project | OpenPianoVR |
| Document status | Approved baseline (Phase 0) |
| Date | 2026-12-26 |
| Source licence | Apache-2.0 |
| Engine baseline | Godot 4.8-stable + OpenXR (Godot OpenXR Vendors 5.2.1 where required) |
| Initial hardware targets | Meta Quest 3, PICO 4, PICO 4 Ultra |
| Owner | Project Lead / Principal Architect |

## 1. Mission

Build a high-quality, fully open-source VR/MR piano application that understands what a
player's real hands are doing on a real or virtual piano, and helps them learn and play
music. It must work with practically any physical piano or keyboard — acoustic, digital,
MIDI or non-MIDI — and equally well without any physical instrument.

> **Core concept:** the player sees the music, plays the notes with their real hands, and
> OpenPianoVR understands exactly what the player is doing.

> **Final product principle:** the player should not be able to tell whether OpenPianoVR
> is receiving notes from MIDI or recognising them through its own hand and piano
> recognition systems. Both must feel natural, accurate and responsive.

## 2. Product vision

OpenPianoVR combines:

- PianoVision-style piano learning (falling notes aligned to real keys).
- Beat Saber-style rhythm-game engagement.
- osu!-style timing precision and scoring.
- Real-time hand and finger tracking (both hands, ten fingers).
- Physical piano interaction with calibration and world-locked overlays.
- Virtual piano playing without any hardware instrument.
- Musical score interpretation (MusicXML/MIDI, OMR via optional host tool) and fingering guidance.

## 3. Product priorities (binding for architectural trade-offs)

When priorities conflict, the higher item wins:

1. Reliable physical piano interaction.
2. Reliable hand and finger tracking.
3. MIDI hardware integration.
4. Accurate musical note and key detection without MIDI.
5. Spatially stable 3D piano interaction.
6. Virtual piano functionality.
7. Music gameplay and learning modes.
8. Fingering recognition and guidance.
9. Graphics and visual polish.
10. Online music libraries and mod support.

Core interaction quality must never be sacrificed for secondary features. MIDI is mandatory
to support and recommended to users, but must never be a prerequisite for playing.

## 4. Scope

### In scope (through stable release, Phases 0–7)

- Physical piano calibration for 25–88 keys and custom layouts, multiple saved profiles.
- World-locked (not head-locked) keyboard, falling notes, hit zones and indicators.
- OpenXR hand tracking normalized across Quest 3, PICO 4 and PICO 4 Ultra; both hands,
  26-joint skeleton, finger identification and derived confidence.
- MIDI input over USB and Bluetooth LE (plus 5-pin DIN via USB MIDI interfaces), device
  selection, hot-plugging, sustain/pitch bend/CC, low latency.
- No-MIDI recognition: hand-contact estimation, optional visual key detection, optional
  acoustic recognition, sensor fusion with explicit confirmed/estimated/uncertain states.
- Three sound configurations: virtual piano sound; physical piano sound (headset muted but
  recognition continues); hybrid (physical piano + accompaniment tracks).
- Virtual piano usable without any physical instrument, using the same hand pipeline.
- Three environments: MR physical piano (passthrough), VR virtual piano, hybrid VR with
  visible/aligned physical piano.
- Gameplay: falling notes, timeline, judgement (Perfect/Great/Good/Miss), accuracy, combo,
  practice mode, loop A/B, adjustable speed, metronome, hand-specific practice, 25–88+ key
  ranges, greyed unavailable notes, optional extra virtual keyboard.
- Finger Guidance mode and Free Fingering mode using the same tracking/fusion engine.
- OpenPianoVR Score Studio: MusicXML primary, MIDI playback, versioned `.opvr` packages,
  import (MIDI, MusicXML, PDF/image via optional Audiveris), correction, fingering
  assignment/generation, export.
- Open-source compliance artifacts and reproducible builds/CI.

### Out of scope for initial release

- Online music library, community uploads, accounts, cloud services (Phase 8 only, after
  core stability).
- Guaranteed support for headsets beyond Quest 3 / PICO 4 / PICO 4 Ultra (architecture stays
  vendor-neutral via OpenXR).
- Full score engraving/editing (we import/correct/export, not replace MuseScore).
- Proprietary paid engines, SDKs, services or AI APIs.
- Accurate polyphonic acoustic transcription on-device as a day-one guarantee; it is
  investigated and introduced only where measured benchmarks justify it.

## 5. Constraints

- **Open source:** every technology used to develop, build, test and operate OpenPianoVR
  must be free and open source (OSI-approved preferred). Optional isolated hardware
  adapters may use a manufacturer SDK only when unavoidable, must be documented and must
  not be mandatory for the common core.
- **Engine:** Godot 4.x + OpenXR; Unity is not used (not open source).
- **Hardware truth:** no compatibility claim is valid without a real-device test; research
  distinguishes officially supported / restricted / experimental / not available / not yet
  verified.
- **Independence:** the project must remain developable without paid services; CI is
  self-hostable (Forgejo Actions / Woodpecker).
- **Licensing risk:** AGPL (Audiveris), LGPL (FluidSynth) and proprietary Meta components
  must be isolated and audited (see `LICENSE_AUDIT.md`).

## 6. Governance and roles

The **Principal Architect / Technical Lead** is the single source of architectural
authority. Specialized roles (activated per phase as needed):

1. Principal Architect / Technical Lead
2. XR Platform Engineer
3. Hand Tracking Research Engineer
4. Computer Vision Engineer
5. Piano Recognition Engineer
6. MIDI Engineer
7. Audio & DSP Engineer
8. Music Theory / Fingering Engineer
9. Gameplay Engineer
10. UI/UX Engineer
11. QA & Performance Engineer
12. Open Source Compliance Engineer

Rules:

- Agents may propose alternatives but cannot change shared contracts unilaterally.
- Significant decisions are recorded as ADRs in `docs/adr/`.
- Agents work on separate branches/worktrees; one contribution merges at a time; the main
  branch must remain buildable.
- Structured agent reports are stored in `docs/agent-reports/`; the Project Lead updates
  the single source of truth (`docs/`) after review.
- Decision categories: reversible technical choices are made and documented; high-risk
  architecture choices need alternatives + prototype; licensing/compatibility decisions
  need explicit review; minor missing details become documented assumptions.

## 7. Success criteria

OpenPianoVR cannot be declared ready until the acceptance criteria in
`PRODUCT_REQUIREMENTS.md` and `TECHNICAL_REQUIREMENTS.md` are verified, including:

- Physical keyboard calibration works; falling notes stay aligned while the player moves
  naturally; multiple keyboard sizes work.
- Both hands and all ten fingers are represented; finger-to-key mapping works; tracking
  recovery is handled; chords and simultaneous playing work.
- MIDI USB and BLE input work on verified hardware with low latency; hot-plug and
  reconnect work; sustain and device selection work.
- No-MIDI recognition is measured against MIDI ground truth; parity claims are supported by
  experimental data, not asserted.
- Virtual piano works without hardware using the same musical input architecture.
- Audio can be muted (physical-piano mode) without affecting recognition.
- Every mandatory dependency has a verified licence; the app builds locally; no paid
  service is required; documentation and third-party notices are complete.

## 8. Phase gates (summary)

Phase 0 Research & Architecture → Phase 1 Physical Piano Prototype → Phase 2 No-MIDI
Recognition → Phase 3 Virtual Piano → Phase 4 Complete Gameplay → Phase 5 Score Studio &
Fingering → Phase 6 Complete MR/VR Experience → Phase 7 Optimization & Stable Release →
Phase 8 Online Music Mod. Detailed deliverables and exit gates are in `ROADMAP.md`.
