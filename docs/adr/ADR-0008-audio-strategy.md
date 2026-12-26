# ADR-0008: Audio strategy — placeholder synth now, audited SoundFont/sampler engine later

- **Status:** Accepted (production engine choice deferred until device measurements)
- **Date:** 2026-12-26
- **Deciders:** Principal Architect / Audio & DSP Engineer / Open Source Compliance
- **Related:** `AUDIO_RESEARCH.md`, `LICENSE_AUDIT.md`, `PRODUCT_REQUIREMENTS.md` AUD-01..06

## Context

The player chooses three sound configurations: virtual piano sound (headset synthesizes
piano audio), physical piano sound (headset plays nothing for played notes; recognition
continues), and hybrid (headset adds accompaniment). Audio output must be independent of
audio input recognition. Core functionality cannot depend on paid audio middleware or
unlicensed SoundFonts. Godot 4.8 on Android uses an OpenSL ES driver with ~46 ms of queued
output, making latency a primary risk. Device latency and performance are not yet measured.

## Decision

1. **Prototype (current):** use a licence-clean pure GDScript wavetable synth
   (`PianoSynth`: 8 harmonics, 24 voices, attack/decay/release envelopes, sustain CC64
   semantics, soft voice stealing, gain 0.15, clamp to [−1, 1]) fed into
   `AudioStreamGenerator`. Clearly labelled a placeholder, not a realistic piano.
2. **Modes in prototype:** Mode 1 virtual synth and Mode 2 physical muted (skip synth
   note calls, keep recognition/gameplay/visuals identical). Hybrid accompaniment is not
   implemented yet.
3. **Production target (deferred choice):** introduce an `AudioEngine` abstraction with:
   - primary candidate **TinySoundFont (MIT)** SF2 playback through a small GDExtension
     and/or Godot-native sampler using audited samples;
   - optional high-fidelity **FluidSynth 2.6.x (LGPL-2.1)** dynamically linked with
     notices/source offer (no static linking, no GPL-only optional deps);
   - Godot-native sample playback (`AudioStreamWAV`/`AudioStreamPolyphonic`) as fallback.
   Final selection requires measured key-to-sound latency, CPU and stability on all three
   headsets.
4. **Asset policy:** no SoundFont/sample pack ships without verified licence + attribution
   + SHA-256 manifest. Candidates verified so far: FluidR3_GM 3.1 (MIT), MuseScore_General
   0.2 (MIT, acknowledgements), Salamander Grand Piano V3 / YDP Grand Piano (CC-BY 3.0),
   Upright Piano KW (CC0). Excluded: Sonatina (non-commercial sampling-plus), FreePats GM
   (GPL with exception), GeneralUser GS / Iowa MIS until terms are cleared.
5. **Independence:** playback rendering and input/recognition analysis are separate
   components; muting output never disables recognition. Audio input/transcription is not
   required for core play and will be evaluated separately (Basic Pitch/Kong models are
   offline, not real-time as shipped).
6. **Low-latency contingency:** if Godot's Android audio output/capture cannot meet
   targets, evaluate a GDExtension/native Oboe/AAudio backend and unprocessed `AudioRecord`
   capture for recognition, keeping the same `AudioEngine` contract.

## Consequences

- Prototype works with zero external audio assets and no licence exposure; self-tests can
  verify mute behaviour and recognition independence.
- Sound quality is placeholder until Phase 1/7 integration; no parity claims for acoustic
  sound.
- Audio latency risk (R-05) stays open and requires device measurement and possibly a
  native audio path.
- Choosing FluidSynth would trigger LGPL compliance work (dynamic linking, source offer).

## Alternatives considered

- **FluidSynth immediately:** LGPL obligations + unknown Android build/latency; deferred
  until measured need.
- **Bundle a nice-sounding SoundFont now (e.g. GeneralUser GS/FreePats):** licence
  uncertainty/incompatibility; rejected.
- **Commercial audio middleware:** violates open-source requirement. Rejected.

## References

- `docs/AUDIO_RESEARCH.md`, `docs/LICENSING_RESEARCH.md`, `docs/LICENSE_AUDIT.md`
- `src/core/audio/piano_synth.gd`, `tests/test_piano_synth.gd`
