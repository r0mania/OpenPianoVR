# Agent report — Audio/DSP Engineer + Open Source Compliance Engineer — 2026-12-26

## What was investigated

- Sound modes (virtual piano, physical piano/muted, hybrid), playback/recognition independence.
- Godot 4.8 audio stack (OpenSL ES on Android; 44.1 kHz 16-bit, 1024×2 buffers ≈ 46.4 ms queued;
  AudioStreamGenerator/Polyphonic/Interactive/Synchronized; capture path and AEC/AGC/NS limits).
- Open-source playback candidates: TinySoundFont, FluidSynth 2.6.4 (LGPL-2.1), Godot-native
  samplers; SoundFont/sample licences (FluidR3_GM, MuseScore_General, Salamander, YDP, Upright
  Piano KW, GeneralUser GS, Iowa MIS, Sonatina, FreePats).
- Polyphonic transcription candidates (Basic Pitch, Onsets and Frames, Kong 2021, MT3, ByteDance)
  and real-time feasibility.
- Licensing: OSI licences, Apache-2.0 compatibility, AGPL (Audiveris/homr), LGPL (FluidSynth),
  Meta SDK terms in Vendors 5.2.1, OpenXR licensing layers, ML model/data licences, content assets.
- Dependency register, SBoM, notices and per-vendor licence audit.

## What was implemented

- `docs/AUDIO_RESEARCH.md` (421 lines), `docs/LICENSING_RESEARCH.md` (270), `docs/DEPENDENCIES.md`
  (147), `docs/LICENSE_AUDIT.md` (190), `docs/THIRD_PARTY_NOTICES.md` (320),
  `docs/SOFTWARE_BILL_OF_MATERIALS.md` (153).
- No application code (research/compliance role); informed ADR-0002 and ADR-0008.

## Files changed

- The six documents above. (`docs/LICENSE_AUDIT.md` etc. were not present when the platform agent
  wrote its report; all now exist.)

## Tests performed / passed / failed

- Documentation-only; inspected local Vendors 5.2.1 addon licence files and hashes; verified
  repository versions/licences on 2026-12-26. No audio listening/latency tests possible.

## Key risks / findings

- **Mixed-licence addon:** Meta components proprietary (`meta/LICENSE-SDK` → Oculus/Meta SDK
  licence); Lynx binaries no licence file; root MIT file missing in staged addon. Legal review
  required before Quest distribution; exclude Lynx.
- FluidSynth LGPL requires dynamic linking + notices + source offer; static linking rejected.
- Audiveris/homr AGPL → host-side separate process only.
- SoundFonts: only verified MIT/CC-BY/CC0 candidates may ship; GeneralUser GS provenance caveat;
  Sonatina/FreePats rejected; no SoundFont bundled yet.
- Android audio latency risk (OpenSL ES ~46 ms queued) is the top audio risk.

## Dependencies introduced

- None shipped to repo. Developer-only verification tool: gdtoolkit 4.8.0 (not runtime). No
  SoundFonts, samples, models or binaries added.

## Recommended next steps

1. Measure real key→sound and input latency on all three devices before final audio engine choice.
2. Integrate licensed-clean playback (TinySoundFont MIT and/or audited samples) behind
   `AudioEngine`; add SoundFont manifests and notices before bundling any asset.
3. Before any distribution: legal review of Meta SDK terms, finalise per-vendor build strategy,
   generate SBoM hashes and add in-app third-party notices screen.
