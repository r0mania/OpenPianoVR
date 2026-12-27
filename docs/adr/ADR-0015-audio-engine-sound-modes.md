# ADR-0015: AudioEngine sound modes, independent outputs and hybrid accompaniment scheduling

- **Status:** Accepted
- **Date:** 2026-12-27
- **Deciders:** Principal Architect / Audio & DSP Engineer
- **Related:** ADR-0008, `AUDIO_RESEARCH.md`, `TECHNICAL_REQUIREMENTS.md` §3.7, `interfaces/CORE_CONTRACTS.md` §10, `tests/test_audio_engine.gd`

## Context

The product requires three sound configurations (`AUD-01..04`): Virtual Piano Sound (headset
generates the piano audio), Physical Piano Sound (headset does not reproduce played notes;
recognition continues; no accidental duplication) and Hybrid Sound (physical piano plays the
main part, headset plays accompaniment tracks, independent track volume/mute controls).
Output playback and input recognition must be independent, and muting output must never
disable analysis. Previously the prototype had only two modes and branching audio logic
inside `Main`, making mute/mode semantics untestable without a scene and offering no hybrid
path. The placeholder wavetable synth (`PianoSynth`) remains the only synthesis backend
until real SoundFont/sampler engines are selected (ADR-0008).

## Decision

1. **`AudioEngine` (core, `src/core/audio/audio_engine.gd`)** owns output policy and mixing.
   It composes three independent `PianoSynth` instances: `piano_synth` (player/virtual
   piano), `accompaniment_synth` (hybrid accompaniment track) and `click_synth` (metronome
   practice cue), plus linear gains `piano_gain`, `accompaniment_gain`, `click_gain`,
   `master_gain` and independent mutes `piano_muted`, `accompaniment_muted`. `render_stereo`
   sums only the gated synths and clamps to `[-1, 1]`.
2. **Mode semantics:**
   - `VIRTUAL_PIANO`: fused player onsets/offs are synthesized by `piano_synth` unless
     `piano_muted`; `ESTIMATED` onsets may sound, `UNCERTAIN`/`INVALID` onsets are ignored;
     releases are always forwarded.
   - `PHYSICAL_PIANO`: player notes are never synthesized (no headset duplication). Entering
     the mode cancels sounding virtual piano voices immediately.
   - `HYBRID`: player notes are not synthesized (physical piano supplies the main part);
     `accompaniment_synth` plays a scheduled accompaniment timeline.
   - Leaving `VIRTUAL_PIANO` cancels piano voices; leaving `HYBRID` (or switching to any
     non-hybrid mode) stops accompaniment and scheduling.
3. **Recognition independence:** `AudioEngine` only receives fused detections/note events
   for output. No recognition, fusion or gameplay code reads audio state, so muting or
   switching modes cannot alter detection or scoring. Muting cancels currently sounding
   voices of the affected output only.
4. **Hybrid accompaniment scheduling (prototype):** `set_accompaniment_timeline(timeline)`
   supplies absolute-time notes (normally `source.filter_by_hand(LEFT)`, loop-sliced when
   looping). `handle_clock_restart(song_time_us)` silences outputs and re-anchors the
   schedule, skipping notes that started before `song_time_us` (a note starting exactly at
   that time still triggers). `sync_accompaniment(song_time_us)` releases finished notes
   and triggers scheduled onsets; it re-anchors if time moves backwards. While
   `accompaniment_muted`, the cursor still advances without triggering, so unmuting never
   bursts old notes. The scheduler view `get_accompaniment_active()` exposes held midis.
5. **Prototype mapping of HYBRID:** the demo has two parts, so HYBRID means the physical
   piano plays the right-hand melody (main part) while the headset plays the left-hand bass
   as accompaniment. Entering/leaving HYBRID therefore rebuilds the practice section with
   the effective hand fixed to `RIGHT` (restoring the user's hand selection outside HYBRID)
   and restarts the section; `F3` (practice hand) is ignored while HYBRID is active. Loop
   and speed controls still work: the accompaniment timeline is sliced with the loop and
   scheduled on song time. VIRTUAL <-> PHYSICAL switches only output gating and does not
   restart the section.
6. **Metronome cue:** `play_metronome_click(accent)` uses `click_synth` at MIDI 109/110
   (outside the 88-key range) and is audible in every sound mode regardless of piano or
   accompaniment mutes; it is a practice cue, not a reproduction of played notes.
7. **Prototype controls:** `F1` cycles VIRTUAL → PHYSICAL → HYBRID → VIRTUAL; `F8` toggles
   piano-output mute; `F9` toggles accompaniment-output mute; the HUD shows the active mode
   and mute tags.

## Consequences

- Sound-mode, mute, gain and accompaniment semantics are covered by 8 headless unit tests
  (`tests/test_audio_engine.gd`); `Main` audio routing is reduced to `handle_detection`,
  `sync_accompaniment`, `handle_clock_restart`, `play_metronome_click` and `render_stereo`.
  The scripted self-test exercises HYBRID section/ accompaniment configuration and F8/F9.
- HYBRID playback uses the placeholder synth for accompaniment; sound quality remains
  placeholder until the SoundFont/sampler engine replaces the synths behind the same
  `AudioEngine` gating and scheduling (or an `AudioEngine` backend swap).
- The prototype's fixed "RH main / LH accompaniment" mapping is a product simplification,
  not the final hybrid editor: future score/backing-track work must allow arbitrary
  accompaniment tracks and per-track volume/mute (a natural extension of the existing
  gains/mute gates).
- HYBRID auto-plays LH accompaniment, so LH notes are not judged there; entering/leaving
  HYBRID restarts the section (a UI may later make this seamless).

## Alternatives considered

- **Keep audio branching in `Main`:** untestable without scenes and already causing
  duplicated mode checks. Rejected.
- **Use one synth and mute via per-note filters:** cannot independently control piano vs
  accompaniment voices/gains or cancel only one track. Rejected.
- **In HYBRID, synthesize player notes softly or duplicate both hands:** violates the
  "physical piano plays the main part" requirement and risks doubling acoustic sound.
  Rejected.
- **Auto-play skipped accompaniment notes on unmute:** would burst stale notes. Rejected;
  the schedule advances silently while muted.

## References

- `src/core/audio/audio_engine.gd`, `src/core/audio/piano_synth.gd`, `tests/test_audio_engine.gd`
- `src/app/main.gd` (`_set_sound_mode`, `_build_accompaniment_timeline`, `_pump_audio`)
- `docs/AUDIO_RESEARCH.md`, ADR-0008, `docs/interfaces/CORE_CONTRACTS.md` §10
