# Agent report — Audio/DSP Engineer (AudioEngine sound modes & hybrid accompaniment) — 2026-12-27

## What was investigated

- Requirements `AUD-01..04`: three sound configurations (virtual piano, physical piano /
  headset-muted, hybrid), independent output/input, muting must not disable recognition,
  independent track volume/mute.
- How to move sound-mode logic out of `Main` into a testable core component while keeping
  the placeholder `PianoSynth` behind a stable policy/mixing boundary for the future
  SoundFont/sampler engine (ADR-0008).

## What was implemented

- **`AudioEngine`** (`src/core/audio/audio_engine.gd`):
  - Composes three independent `PianoSynth` outputs: `piano_synth`, `accompaniment_synth`,
    `click_synth`, with `piano_gain`, `accompaniment_gain`, `click_gain`, `master_gain`
    and independent `piano_muted` / `accompaniment_muted`.
  - Mode policy: `VIRTUAL_PIANO` synthesizes player notes (estimated allowed, uncertain/
    invalid ignored) unless muted; `PHYSICAL_PIANO` cancels piano voices and never
    synthesizes player notes; `HYBRID` never synthesizes player notes and plays a scheduled
    accompaniment timeline on `accompaniment_synth`. Leaving virtual cancels piano voices;
    leaving hybrid stops accompaniment/scheduling.
  - Hybrid scheduler: `set_accompaniment_timeline`, `handle_clock_restart` (skip notes
    started before restart time, trigger note at exact restart time), `sync_accompaniment`
    (release finished notes, trigger due notes, re-anchor backwards time, advance schedule
    silently while muted), `get_accompaniment_active`.
  - Metronome cue `play_metronome_click(accent)` on MIDI 109/110 independent of mode and
    piano/accompaniment mutes. `render_stereo` gated mix with gains, master gain and clamp
    to [−1, 1]. `panic()`, `is_active()`.
- **Prototype integration** (`src/app/main.gd`): audio routing now goes through
  `AudioEngine.handle_detection`, `sync_accompaniment`, `handle_clock_restart`,
  `play_metronome_click` and `render_stereo`; `F1` cycles Virtual → Physical → Hybrid;
  `F8`/`F9` mute piano/accompaniment outputs; HUD shows mode/mutes/practice section.
  HYBRID prototype mapping: physical piano plays the right-hand melody (judged section
  fixed to right hand, F3 ignored in hybrid) and the headset plays the left-hand bass
  accompaniment (loop-sliced when looping); entering/leaving hybrid rebuilds the section
  and restarts; Virtual↔Physical does not restart.
- **Tests** (`tests/test_audio_engine.gd`, 8): virtual notes + status filtering; physical
  mode cancels voices/no synthesis; hybrid schedule + loop restart + no player synthesis;
  restart skip/backwards time/empty timelines; accompaniment mute advances without bursts;
  piano/accompaniment/master gain + piano mute; metronome click independence; mode
  switching, panic, mix clamping.
- **Docs**: ADR-0015, contracts §10, ARCHITECTURE, README features/controls, TEST_STRATEGY,
  ROADMAP, hardware-test-log, counts (125 tests, 13 suites); `gdlintrc` max-file-lines
  raised to 1600 for `main.gd` prototype glue.

## Files changed

- Added: `src/core/audio/audio_engine.gd`, `tests/test_audio_engine.gd`,
  `docs/adr/ADR-0015-audio-engine-sound-modes.md`, `docs/agent-reports/10_audio_engine_sound_modes.md`.
- Modified: `src/app/main.gd`, `gdlintrc`, `README.md`, `docs/ARCHITECTURE.md`,
  `docs/interfaces/CORE_CONTRACTS.md`, `docs/ROADMAP.md`, `docs/testing/TEST_STRATEGY.md`,
  `docs/testing/hardware-test-log.md`, `.forgejo/workflows/ci.yml`, `docs/adr/ADR-0011`,
  `docs/adr/ADR-0012`.

## Tests performed

- `scripts/test.sh` → **125/125 passing** (~1.0 s), including 8 new AudioEngine tests.
- `scripts/smoke.sh` → PASS, including new self-test checks: HYBRID active → 16 RH melody
  notes judged + 8 LH accompaniment notes scheduled, no piano synthesis; leaving HYBRID →
  24 notes restored, accompaniment inactive; F8/F9 mute toggles independent; muted phase
  all outputs silent while recognition continues.
- `scripts/benchmark.sh` → PASS (0 extras, F1 1.000 all modes; unchanged).
- `gdformat --check src tests` + `gdlint src tests` clean; `tools/check_docs.py` OK.

## Known limitations & unverified items

- Synth backend is still the placeholder wavetable synth; no SoundFont/samples bundled,
  no production playback engine, no audio listening test.
- HYBRID is a prototype mapping (fixed RH main + LH accompaniment) rather than a general
  accompaniment-track editor; entering/leaving HYBRID restarts the section; F3 is ignored
  in hybrid. Speed changes do not time-stretch/pitch-shift audio (same as ADR-0013).
- No volume/mute UI beyond F8/F9 toggles; no persistence of mute/gain settings.
- No device audio latency/key→sound tests, no audio-input recognition, no test of physical
  piano + headset acoustic blending.

## Dependencies introduced

- None (existing `PianoSynth`/core only).

## Recommended next steps

1. On hardware: measure key→sound latency and verify virtual/physical/hybrid behaviour and
   mute semantics on Quest 3 / PICO 4 / PICO 4 Ultra (T7).
2. Production audio backend behind `AudioEngine` (audited SoundFont/sampler; TinySoundFont
   MIT and/or sampled piano) plus SoundFont manifest/notices before bundling.
3. Score Studio groundwork next (`.opvr` package, Standard MIDI File + MusicXML import,
   fingering optimizer) while remaining hardware-blocked items wait for devices.
