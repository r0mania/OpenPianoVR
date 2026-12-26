# Audio / DSP Research — OpenPianoVR

| Field | Value |
|---|---|
| Deliverable | Audio playback, audio input recognition, latency and licensing research |
| Research / access date | **2026-12-26** |
| Baseline engine | **Godot 4.8-stable** (released 2026-12-10) |
| Baseline XR plugin | **Godot OpenXR Vendors 5.2.1-stable** (released 2026-12-08) |
| Targets | Meta Quest 3, PICO 4, PICO 4 Ultra (Android ARM64 standalone VR) + desktop development builds |
| Status | Research + engineering/compliance assessment only. **Not legal advice**; obtain legal review before distribution. No application code was written. No headset or audio hardware is attached to this environment — all device-latency figures are **Unverified** until measured. |

**Label key.** **Verified** = confirmed on 2026-12-26 in a primary source linked inline. **Unverified** = not found, not tested, or conflicting; must be measured or confirmed. **Proposed** = OpenPianoVR design decision or target, not an external fact.

---

## 0. Executive summary

1. **Three sound modes are separate product modes over one audio output layer** (**Proposed**): *virtual piano* (SoundFont/GM synth), *physical piano* (sampled acoustic piano), and *hybrid with accompaniment* (piano plus backing track/stems played in sync).
2. **Audio playback and audio input recognition must be independent subsystems** (**Proposed**; hard architectural rule). Muting, pausing, lowering master volume, or switching sound mode in `AudioEngine` must never stop, mute, or degrade `AudioInput`: capture runs on its own bus/stream and the recognizer consumes captured PCM (or MIDI) directly, never speaker loopback.
3. **Godot 4.8-stable on Android still uses its own OpenSL ES driver** (`platform/android/audio_driver_opensl.*`), hard-coded to 44.1 kHz, 16-bit stereo, 1024-frame buffers (queue depth 2). `audio/driver/output_latency` is documented as ignored on Android. Oboe is not in the 4.8 tree; the Oboe replacement PR is open ([godot#109120](https://github.com/godotengine/godot/pull/109120), [proposal #2358](https://github.com/godotengine/godot-proposals/issues/2358)). **Verified**.
4. **Arithmetic baseline latency of the stock path** is 2 × 1024 frames at 44.1 kHz = **46.4 ms of queued output** before HAL/hardware/speaker delay (**arithmetic; device latency Unverified**). Key-to-sound targets below are therefore **not achievable on stock settings alone** without measuring and probably adding an Oboe/AAudio low-latency driver or accepting higher latency. That is the single largest audio risk in the project.
5. **Recommended playback path** (**Proposed**):
   - **Primary (Android ARM64 + desktop):** a thin **TinySoundFont** (MIT, single-header SF2 synth) GDExtension that renders into Godot's audio pipeline, plus a Godot-native sampler (`AudioStreamPolyphonic` + `AudioStreamWAV`) for physical-piano samples. Only permissive licences at runtime.
   - **Optional high-fidelity backend (desktop first; Android after LGPL compliance work):** **FluidSynth 2.6.4** (LGPL-2.1) dynamically linked as `libfluidsynth.so` with notices + source offer. Do **not** statically link into the app.
   - **Fallback:** Godot-native sample playback with a licence-audited sample pack; last resort Karplus-Strong/physical modelling via `AudioStreamGenerator` (poor piano realism, zero sample-licence exposure).
6. **SoundFonts/samples:** FluidR3_GM (MIT), MuseScore_General v0.2 (MIT) and Salamander Grand Piano V3 (CC-BY 3.0) have verified redistribution terms; Upright Piano KW (CC0) and University of Iowa MIS (site permission statement, not an SPDX licence) are viable with attribution/provenance records. GeneralUser GS v2.0.3 has a custom licence with author-acknowledged sample-provenance uncertainty; Sonatina Symphonic Orchestra uses the retired CC Sampling Plus 1.0 (non-commercial redistribution only); FreePats General MIDI is GPL-3.0-or-later with an exception. **Every SoundFont/sample pack must be audited separately and never shipped without verified redistribution terms.**
7. **Polyphonic transcription models are offline, not real-time.** Basic Pitch (Apache-2.0, v0.4.0) is the only model with a credible on-device near-real-time path (lightweight, TFLite/ONNX exports); Kong et al. 2021 / `piano_transcription_inference` (MIT code, CC-BY-4.0 weights) is batch/full-file and reports the best MAESTRO note scores (onset F1 96.72 %); Magenta Onsets and Frames is archived; ByteDance's repo is archived and has **no LICENSE file** (README only claims Apache 2.0). Acoustic recognition is to be used **only where required** (no-MIDI mode), and MVP should be record-then-transcribe. **Verified**.
8. **Android capture caveats:** `RECORD_AUDIO` runtime permission; `audio/driver/enable_input=true`; 44.1 kHz mono 16-bit capture with a 2048-frame record buffer; Godot's OpenSL recorder does not select a recording preset (no `SetConfiguration` call found), so device-default AEC/AGC/NS may apply. Prefer `UNPROCESSED`/`VOICE_RECOGNITION` sources where a custom plugin is used; on Horizon OS, Meta AI listening silences other apps' microphone input. **Verified** (source/docs) / behaviour on headsets **Unverified**.

---

## 1. Sound modes and the independence requirement

### 1.1 Three sound modes

| Mode | Sound source | Engine path (**Proposed**) | Notes |
|---|---|---|---|
| **A. Virtual piano sound** | SF2/SF3 SoundFont synthesis (General MIDI or dedicated piano preset) | TinySoundFont (primary) or FluidSynth (optional) → Godot audio bus | Small download, velocity layers depend on bank, easy patch switching. Quality limited by bank. |
| **B. Physical piano sound** | Recorded multi-samples (velocity layers, release/pedal samples) | Godot-native sampler: `AudioStreamPolyphonic` + `AudioStreamWAV` (or TinySoundFont if an SF2 piano is used) | Higher realism; larger download/RAM; requires per-pack licence audit (e.g. Salamander V3, Upright Piano KW). |
| **C. Hybrid with accompaniment** | Mode A or B piano **plus** backing track/stems/click | Piano bus + accompaniment bus fed by `AudioStreamSynchronized` (≤ 32 streams) or `AudioStreamInteractive` for section transitions | Must stay sample-synchronised with the piano; support start/stop, tempo-map, count-in, per-bus mute of piano while keeping capture alive. |

All three modes produce audio through the same **Master** bus and mute controls; "mute piano", "mute output" and "lower volume" are output-path controls only.

### 1.2 Independence requirement (hard rule)

**Requirement (Proposed):** the audio playback engine (`AudioEngine`) and audio input recognition (`AudioInput`, audio or MIDI) are independent components:

- Muting the output (Master bus mute, volume −80 dB, `AudioServer.set_bus_mute`, pausing playback, switching sound mode, stopping accompaniment) **must not** stop capture, drop captured frames, or change recognition results. Recognition must produce identical results with output unmuted, muted, or never started (**Proposed acceptance test**).
- `AudioInput` consumes **captured microphone PCM** (dedicated capture bus with `AudioEffectCapture`) or MIDI events. It must **never** depend on speaker loopback, `AudioServer.get_output_latency()` from the playback path, or the piano synth's voice state.
- `AudioEngine` must not read `AudioInput` state; coupling, if any, is via the app layer (e.g. turning recognised notes into feedback), not inside either engine.
- Tests must run both engines with the other absent (headless: `AudioInput` unit tests with fixture WAV; `AudioEngine` tests with no input device).
- **Caveat (Verified):** on Meta Horizon OS, when Meta AI is listening, Horizon OS silences other apps' microphone input ([Meta Horizon OS Audio](https://developers.meta.com/vr/essentials/horizon-os-audio/)). That is an OS-level interruption of capture, not an output-mute effect; `AudioInput` must surface it as a capture-interrupted state and resume when permitted.

---

## 2. Godot 4.8 audio architecture and Android latency

### 2.1 What Godot 4.8-stable actually ships on Android — **Verified**

From `platform/android/audio_driver_opensl.{h,cpp}` at tag `4.8-stable` ([header](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/audio_driver_opensl.h), [source](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/audio_driver_opensl.cpp)):

| Property | Output | Input |
|---|---|---|
| API | OpenSL ES (`SL_IID_ANDROIDSIMPLEBUFFERQUEUE`, `SL_IID_BUFFERQUEUE`, `SL_IID_EFFECTSEND`) | OpenSL ES recorder with `SL_IID_ANDROIDCONFIGURATION` requested |
| Sample rate | `SL_SAMPLINGRATE_44_1`; `get_mix_rate()` returns `44100` (hard-coded) | `SL_SAMPLINGRATE_44_1` (44.1 kHz) |
| Format | 16-bit PCM, stereo | 16-bit PCM, mono (duplicated to stereo in the input buffer) |
| Buffer | `buffer_size = 1024` frames, `BUFFER_COUNT = 2` | `rec_buffer_frames = 2048` frames |
| Permission | — | `OS::request_permission("RECORD_AUDIO")` at `input_start()` |
| Preset / effects | No source/effect interfaces added beyond queue + effect send | No `SetConfiguration` call found → **no explicit recording preset**; device default processing applies |
| Latency knob | Project setting `audio/driver/output_latency` is **ignored on Android** | n/a |

Project-setting facts ([ProjectSettings 4.8](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html)): `audio/driver/mix_rate` default 44100, `audio/driver/output_latency` default 15 ms ("ignored on Android"), `audio/driver/enable_input` default `false` ("If true, microphone input will be allowed… requires appropriate permissions"). Reading actual rates: `AudioServer.get_mix_rate()` / `AudioServer.get_input_mix_rate()`.

**Oboe/AAudio status — Verified:** the 4.8-stable `platform/android` tree contains `audio_driver_opensl.cpp/.h` and no Oboe/AAudio driver. Android NDK guidance marks OpenSL ES as deprecated/not recommended for new designs and recommends Oboe ([Android NDK high-performance audio](https://developer.android.com/ndk/guides/audio), [Oboe](https://developer.android.com/games/sdk/oboe)). Godot PR #109120 ("Replace the current audio driver with Oboe on Android", opened 2025-07-30) and proposal #2358 remain the tracking items; status on 2026-12-26 is **not merged into 4.8-stable** (verified by 4.8-stable source tree; PR open state per search result, last update 2025-07-31).

### 2.2 Latency budget — arithmetic vs measured

| Term | Value | Status |
|---|---|---|
| One OpenSL output buffer | 1024 / 44100 s = **23.22 ms** | Verified arithmetic |
| Queued output buffers (depth 2) | 2 × 23.22 = **46.44 ms** | Verified arithmetic (source constants) |
| Godot mix scheduling (`get_time_to_next_mix()`) | ≤ one mix block (depends on mix rate / block) | Verified API; value Unverified on device |
| Android HAL + audio DSP + DAC + speaker path | Not published by Meta/PICO; must be measured | **Unverified** |
| Total key-to-sound on stock path | ≥ 46 ms queued + mix + HAL + hardware (estimate; not measured) | **Unverified — measure** |
| Input capture buffering | 2048 / 44100 = **46.44 ms** per record buffer (plus HAL) | Verified arithmetic; device total Unverified |
| Bluetooth A2DP output | "In most cases, Android itself has a latency between 30–100 ms. Most of the latency comes from buffering on various headsets." ([Oboe Bluetooth note](https://github.com/google/oboe/wiki/TechNote_BluetoothAudio)); some device/codec combinations report 250–320 ms HAL-reported A2DP latency ([Android issue tracker 571407509, 2026-10-08](https://issuetracker.google.com/issues/571407509)) | Verified source statements; headset-specific values **Unverified** |

> **Engineering consequence:** with 1024-frame double-buffered OpenSL output, the stock Godot 4.8 Android path cannot credibly hit musician-grade ≤ 10–20 ms key-to-sound latency. Plan a measurement spike first, then budget an Oboe/AAudio low-latency output driver (custom Godot Android/GDExtension audio backend) if measurements confirm > 40 ms.

### 2.3 Android / Godot timing APIs and guidance — **Verified**

- `AudioServer.get_time_to_next_mix()` and `AudioServer.get_output_latency()` estimate when a sound started now will be heard; `AudioServer.get_time_since_last_mix()` + `get_playback_position()` gives a per-frame playback clock ([Godot 4.8: Sync the gameplay with audio](https://docs.godotengine.org/en/4.8/tutorials/audio/sync_with_audio.html)).
- On Android, `AudioServer.get_output_latency()` is **not guaranteed** to reflect HAL/hardware delay (the stock driver does not query the platform for it); treat it as a lower bound and calibrate acoustically for benchmark claims.
- Android CDD context ([Android NDK audio latency](https://developer.android.com/ndk/guides/audio/audio-latency)): CDD specifies round-trip latency ≤ 20 ms ("even though musicians generally require 10 ms"); `android.hardware.audio.low_latency` = continuous output latency ≤ 45 ms; `android.hardware.audio.pro` = continuous round-trip ≤ 20 ms. Not verified which flags Quest 3 / PICO 4 / PICO 4 Ultra declare.
- Android does not guarantee input/output callbacks are synchronised; nominal 44.1 kHz / 48 kHz clocks drift; typical native buffer sizes 96–512 frames for low-latency AAudio paths ([AOSP app latency](https://source.android.com/docs/core/audio/latency/app)).
- Lowest-latency Android native recipe: Oboe `PerformanceMode::LowLatency` + `SharingMode::Exclusive`, using `AudioManager.PROPERTY_OUTPUT_SAMPLE_RATE` and `PROPERTY_OUTPUT_FRAMES_PER_BUFFER` (equivalent to AAudio exclusive/MMAP on API 27+).
- Bluetooth A2DP is unsuitable for interactive playing; the app should detect a Bluetooth/communication route where possible and show a latency warning (exact route-detection API support in Godot 4.8 **Unverified**; would need a small Android plugin).
- Horizon OS audio focus: system sounds duck or pause app audio; app should request/handle audio focus ([Meta Horizon OS Audio](https://developers.meta.com/vr/essentials/horizon-os-audio/)).

### 2.4 Measuring round-trip and key-to-sound latency — **Proposed benchmark procedure**

1. **Loopback (input+output) latency:** physical jumper from headphone output to mic input (or Android's official loopback dongle procedure described by AOSP); play a click at `t0` (monotonic clock), record input, cross-correlate click onset in captured PCM against `t0`; report median/P95 over ≥ 200 trials. Subtract nothing for a true end-to-end figure; separately report `AudioServer.get_output_latency()` for comparison.
2. **Acoustic output latency:** external USB microphone or oscilloscope/DAW placed near the headset speakers; measure click-to-acoustic-onset. Repeat with wired headphones and Bluetooth.
3. **Key-to-sound (the user-facing number):** simulate a MIDI note-on from the app (timestamped) and measure acoustic onset at the speaker; do **not** use the render thread's frame time as the reference.
4. **Input-detection latency:** metronome click acoustically coupled into the headset mic, or MIDI ground truth vs microphone capture of a real piano; measure onset-to-recognised-note timestamp.
5. **Underruns/glitches:** count `AudioServer` mix dropouts (or audible click detection), test at 32/64 simultaneous voices and 120 Hz XR render load.
6. **Matrix:** Quest 3, PICO 4, PICO 4 Ultra (built-in speakers, wired headphones if supported, external USB-C audio, Bluetooth), desktop Linux + Windows dev machines.

### 2.5 Latency targets — **Proposed, provisional targets (ratify after Phase-0 measurement)**

| Metric | Target (Proposed) | Rationale / source |
|---|---|---|
| Key-to-sound, built-in speakers/headphones (virtual + physical piano) | **P50 ≤ 20 ms, P95 ≤ 35 ms**; stretch P95 ≤ 20 ms | Android "musicians generally require 10 ms"; CDD Pro 20 ms round-trip ([NDK docs](https://developer.android.com/ndk/guides/audio/audio-latency)) |
| Input capture latency (acoustic onset → PCM available in `AudioInput`) | ≤ 30 ms | Needed for feedback/visualisation, not for authoritative timing |
| Bluetooth output | Not accepted for playing modes; show warning; allow accompaniment-only use with user-adjustable sync offset | Oboe/A2DP latency note |
| Voice count | ≥ 64 simultaneous notes (sustain pedal) without dropouts | 88-key piano with pedal held; polyphony tests |
| Offline transcription turnaround (no-MIDI mode) | ≥ 5× faster than real time on headset, or host-side | Depends on model choice; **Unverified** |
| Round-trip (loopback jumper) | Measure and record; target ≤ 40 ms on an AAudio/Oboe backend, ≤ 80 ms stock | Engineering target; **Unverified** |

---

## 3. Playback and synthesis options evaluated

### 3.1 Comparison

| Option | Licence (verified) | Format / capability | Android ARM64 standalone | Desktop dev | Integration cost | Assessment |
|---|---|---|---|---|---|---|
| **Godot built-in `AudioStreamPolyphonic` + `AudioStreamPlaybackPolyphonic`** | MIT (Godot) | Plays up to `polyphony` (default **32**) `AudioStream`s simultaneously from code: `play_stream(stream, from_offset, volume_db, pitch_scale, playback_type, bus)`, `stop_stream(id)`, per-stream volume/pitch | Native, no extra binary | Native | Low | **Primary sampler path** for recorded piano samples; implement velocity-layer mapping/round-robin in a small voice manager |
| **`AudioStreamWAV`** | MIT (Godot) | 8/16-bit PCM, IMA ADPCM, QOA; `mix_rate` (default 44100), `stereo`, loop modes (forward/ping-pong/backward); `load_from_file`/`load_from_buffer` | Native | Native | Low | Sample container; QOA gives lossy compression; note no native velocity mapping |
| **`AudioStreamSynchronized`** | MIT (Godot) | Up to **32** sub-streams started and played in sync; per-sub-stream volume; `MAX_STREAMS = 32` | Native | Native | Low | Accompaniment stems + piano layer sync; no fades/transitions |
| **`AudioStreamInteractive`** | MIT (Godot) | Clips + transition table (next beat/bar/end, fades, filler clips, auto-advance) | Native | Native | Low | Adaptive accompaniment/loop transitions; not a note synth |
| **`AudioStreamGenerator` + `AudioStreamPlaybackPolyphonic.push_frame/push_buffer`** | MIT (Godot) | Procedural PCM generation; default `buffer_length` 0.5 s (lower = less latency, higher CPU/underrun risk); docs recommend C# or GDExtension over GDScript for performance; `mix_rate_mode` custom/input/output | Native | Native | Medium | Glue for synth renderers (Karplus-Strong fallback, or feeding a synth GDExtension) |
| **TinySoundFont** (`tsf.h`, single header) | **MIT** (Copyright 2017–2023 Bernhard Schelling, based on SFZero © 2012 Steve Folta) | SF2 synthesizer; `tsf_load_filename`, `tsf_set_output(mono/44.1k)`, `tsf_note_on`, `tsf_render_short`; no audio I/O; C stdlib + libm only | Feasible via small GDExtension (no official Android build shipped; **Unverified** beyond compile) | Same | Medium | **Primary SF2 synth** — permissive licence, tiny footprint, static linking allowed. Upstream has "Strict No LLM / No AI Policy" for contributions: vendor a pinned copy; do not auto-PR |
| **FluidSynth v2.6.4** | **LGPL-2.1** (repo `LICENSE`; release 2026-12-13) | Full SF2/SF3 synth: reverb, chorus, modulation, MIDI player; prebuilt `fluidsynth-v2.6.4-android24.zip` (API 24+, 16 KB aligned, `c++_shared`, **not** OpenMP); Oboe default driver, OpenSL ES alt; needs all dependency `.so`s + `libc++_shared.so` packaged ([Android README](https://github.com/FluidSynth/fluidsynth/blob/master/doc/android/README.md), [prebuilt libs wiki](https://www.fluidsynth.org/wiki/Using-prebuilt-libraries-on-Android/)) | Official prebuilt exists; Godot GDExtension/JNI wrapper still required; LGPL dynamic-link compliance required | Prebuilt Windows/macOS/Linux libs | Medium–High | **Optional high-fidelity backend** (desktop first, Android later). See §9 for LGPL compliance |
| **In-house sampler (GDScript/C++ voice manager over AudioStreamWAV/Polyphonic)** | MIT (project code) | Velocity layers, round-robin, release samples, pedal noise; streaming from disk if needed | Native | Native | Medium | **Primary physical-piano path**; pairs with licence-audited sample packs |
| **Karplus-Strong / physical modelling** | MIT (project code) | Plucked-string model (delay line + loss filter); poor fit for hammered piano (inharmonicity, soundboard, duplex resonances); cheap RAM/CPU | Native via `AudioStreamGenerator` or pre-rendered QOA/WAV | Same | Low–Medium | **Fallback only** (zero sample-licence exposure, tiny download); not a realism path |

### 3.2 SF2 vs sampled playback

- **SoundFont (SF2/SF3):** compact, GM-compatible, good for virtual-piano parts, accompaniment instruments and patch switching; piano realism depends heavily on the bank (velocity layers, sample length, loop quality). SF2 is a documented open spec; TinySoundFont and FluidSynth are the two practical open-source renderers. **Verified**.
- **Sampler playback:** recorded piano samples (e.g. Salamander Grand V3: 48 kHz/24-bit, 16 velocity layers, sampled in minor thirds, release samples) sound more like a physical instrument but are 100s of MB and need a licence/attribution file plus per-note metadata. Bundle only a curated subset (e.g. 16-bit 44.1 kHz, compressed with QOA or packaged as OGG/FLAC? — **OGG/FLAC runtime loading in Godot 4.8 not verified in this pass**; `AudioStreamWAV` formats are verified) or ship as an optional download pack.
- **Sampler engine gap in Godot:** stock Godot streams have no built-in sampler semantics (key zones, velocity layers, round-robin, release triggers, filter envelopes). Budget a small in-house voice manager implemented on `AudioStreamPolyphonic` (`play_stream` with `pitch_scale`, `volume_db`) or on TinySoundFont for SF2. **Verified gap** from the 4.8 class docs.

### 3.3 Recommendation — **Proposed**

| Platform | Primary path | Secondary / optional | Fallback path |
|---|---|---|---|
| **Mobile standalone VR (Android ARM64)** | **TinySoundFont GDExtension** rendering SF2 into Godot + **Godot-native sampler** (`AudioStreamPolyphonic` + `AudioStreamWAV`) for physical-piano sample sets; accompaniment via `AudioStreamSynchronized`/`AudioStreamInteractive` | **FluidSynth 2.6.4** dynamically linked (`libfluidsynth.so`), only after LGPL notice/source-offer pipeline exists and footprint is acceptable | Godot-native sampler with a CC0/CC-BY/MIT sample pack; if no pack may be bundled → **Karplus-Strong via `AudioStreamGenerator`** |
| **Desktop dev** | Same TinySoundFont GDExtension for behavioural parity | FluidSynth dynamically linked as reference backend, for MIDI-file rendering/quality comparisons | Same fallback |

**Why TinySoundFont primary over FluidSynth:** MIT licence (no LGPL relinking/source-offer obligations), one header, no glib/Oboe/sndfile shared-library chain, smallest APK growth and licence-review surface. **Trade-off:** FluidSynth has richer SF2 rendering (reverb/chorus, generators, robust Android prebuilts); keep it behind the same `AudioEngine` contract so it can be swapped in.

**Explicitly rejected for MVP:** running a Python transcription stack or FluidSynth's MIDI player inside the Godot app; real-time neural synthesis; shipping any SoundFont whose terms are not recorded in `DEPENDENCIES.md` and `LICENSE_AUDIT.md`.

---

## 4. SoundFont and sample-library licensing — verified entries

> Engineering/compliance assessment only, not legal advice. **Every SoundFont/sample pack must be audited separately** before shipping: record exact file name, version/date, source URL, SHA-256, licence text, attribution string and any modification. **Never ship a SoundFont without verified redistribution terms.**

| Pack | Version / size | Licence (verified 2026-12-26) | Commercial redistribution in a paid/closed app | Attribution / obligations | Assessment |
|---|---|---|---|---|---|
| **FluidR3_GM** (Frank Wen) | 3.1 (Debian `fluid-soundfont`); ~148 MB SF2 | **MIT** — "I hereby release Fluid under the MIT license"; Copyright (c) 2000–2002, 2008 Frank Wen ([licence copy](https://github.com/pinkflames/fluid-soundfont/blob/main/LICENSE), [Debian copyright text](https://github.com/badpenguin/arlecchino-soundfonts/blob/main/LICENSES/MIT_FluidR3-GM.txt)) | Permitted | Include copyright + MIT notice | Verified. **Recommended virtual piano / GM bank** (also the base of MuseScore_General). Large size → package/stream consideration |
| **MuseScore_General** | 0.2 (2020-05-13); SF3 35.9 MB, SF2 208 MB (HQ variant exists) | **MIT** ([official licence text](https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General_License.md)) — derived from FluidR3 (MIT), FluidR3Mono (MIT), plus Ethan Winer (Temple Blocks), Michael Schorsch (Drumline Cymbals); "acknowledgements and copyright notices … must be included in any derivative work" | Permitted | Include full acknowledgements + MIT text; sample-sources CSV accompanies the bank | Verified. **Recommended alternative virtual piano / GM bank**; SF3 is much smaller (compressed; TinySoundFont SF3 support **Unverified** — FluidSynth supports SF3) |
| **GeneralUser GS** | 2.0.3 (2025); 32 MB SF2 | **GeneralUser GS License v2.0** (custom, non-SPDX) — use/modify/repack in software projects; attribution "GeneralUser GS by S. Christian Collins"; must include `LICENSE.txt`; author states some samples' origins cannot be 100% traced and "this uncertainty may concern you if you intend to use GeneralUser GS in a commercial software product" ([licence text](https://raw.githubusercontent.com/mrbumpy409/GeneralUser-GS/main/documentation/LICENSE.txt)) | Permitted by licence text | Attribution + unmodified `LICENSE.txt`; no direct hot-linking to author downloads | Verified licence, **residual provenance risk** flagged by author. Usable only with legal sign-off; keep as non-default option |
| **Salamander Grand Piano V3** (Alexander Holm) | V3 (2020-06-02); SFZ FLAC ~707 MiB, SF2 ~296 MiB, 44.1 kHz/16-bit 394 MiB | **CC-BY 3.0 Unported** ([repo LICENSE](https://github.com/sfzinstruments/SalamanderGrandPiano/blob/master/LICENSE), [FreePats page](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html)) | Permitted | Credit "Salamander Grand Piano V3 by Alexander Holm", licence name + link, indicate changes; repo asks derivatives of the mapping to note derivation | Verified. **Recommended physical-piano sample source** (bundle a compressed subset or optional pack). Note: author's 2022 public-domain announcement is **not** reflected in the repo licence — treat as CC-BY 3.0; legal review advised |
| **Upright Piano KW** (FreePats; Gonzalo & Roberto) | 2022-02-21; SF2 27 MiB (small: 5.8 MiB) | **CC0 1.0** ([FreePats page](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html)) | Permitted, no attribution required (courtesy credit recommended) | None legally required | Verified. Best low-risk *physical* piano sample pack (CC0); smaller/short samples than Salamander |
| **YDP Grand Piano** (Zenph/OLPC; FreePats adaptation) | 2016-08-04; SF2 36 MiB | **CC-BY 3.0** ([FreePats page](https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html); samples from OLPC library, recorded by Zenph Studios / Dr. Mikhail Krishtal) | Permitted | Credit Zenph Studios, OLPC donors and FreePats adaptation, licence link | Verified. Viable lightweight alternative |
| **FreePats General MIDI set** | 2022-10-26; SF2 227 MiB (incomplete: 45 melodic + 43 percussion entries) | **GNU GPL v3 or later, with a special exception** ([FreePats GM page](https://freepats.zenvoid.org/SoundSets/general-midi.html), [FreePats policy](https://freepats.zenvoid.org/about.html)); some samples may carry other compatible licences | Copyleft — not suitable for direct bundling in an Apache-2.0/closed app without reading the exception and legal review | GPL source/notice obligations | **Do not bundle** without exception-text review; incomplete set |
| **Sonatina Symphonic Orchestra** | SSO 4.0 / 1.39 GB | **CC Sampling Plus 1.0** (retired licence; [repo](https://github.com/peastman/sso)) | **No for whole-pack redistribution** — verbatim copying/distribution of the whole work is limited to non-commercial purposes; sampling/transformation is allowed; advertising use excluded ([CC deed](https://creativecommons.org/licenses/sampling+/1.0/)) | Attribution; non-commercial only for verbatim copies | **Reject for bundling.** Author also documents uncertain provenance for some legacy soundfont sources |
| **University of Iowa MIS** | Ongoing (pre/post-2012 sets) | **No SPDX licence** — site statement: recordings "are freely available on this website and may be downloaded and used for any projects, without restrictions" ([MIS page](https://theremin.music.uiowa.edu/MIS.html)) | Permission statement supports use; not a standard licence text | Credit "University of Iowa Electronic Music Studios (Lawrence Fritts)" recommended | **Conditional**: archive the page snapshot with the pack hash and obtain legal sign-off on reliance on a website statement; good quality acoustic piano/instruments |

**Practical rule for the repo:** keep any bundled SF2/sample pack under `assets/audio/<pack>/` with `LICENSE.txt` + `ATTRIBUTION.md` + entry in `DEPENDENCIES.md` and `THIRD_PARTY_NOTICES.md`; CI must fail if a SoundFont file lacks a matching manifest record (**Proposed**).

---

## 5. Polyphonic pitch detection / acoustic transcription (no-MIDI mode)

### 5.1 Evaluated systems

| System / repo | Licence (verified) | Version / status (2026-12-26) | Runtime form | Real-time on mobile? | Assessment |
|---|---|---|---|---|---|
| **Onsets and Frames** — Magenta (`magenta/models/onsets_frames_transcription`) | **Apache-2.0** (code; [repo](https://github.com/magenta/magenta)) | Magenta archived **2026-01-06**; last release v2.1.4 (2022-08-01) | TensorFlow (Python); onsets+frames CNN+RNN; 16 kHz features; checkpoints distributed by Google | **No** — offline utterance model, archived, heavy TF runtime; no mobile port verified | Historical baseline; do not build new work on it. Paper: Hawthorne et al., [arXiv:1710.11153](https://arxiv.org/abs/1710.11153) |
| **Basic Pitch** — Spotify (`spotify/basic-pitch`) | **Apache-2.0** ([repo](https://github.com/spotify/basic-pitch)) | v0.4.0 (2024-08-16, PyPI 0.4.0); last push 2025-11-13 | Lightweight instrument-agnostic CNN; resamples to **22,050 Hz mono**; TF, CoreML, TFLite and ONNX model forms; TS sibling `basic-pitch-ts` | **Plausible with work** — TFLite/ONNX makes on-device inference feasible; streaming/sliding-window wrapper not provided; latency/accuracy on Quest/PICO **Unverified** | **Primary candidate** for on-device/offline no-MIDI transcription experiments. Paper: Bittner et al., [arXiv:2203.09893](https://arxiv.org/abs/2203.09893) |
| **Kong et al. 2021 / `piano_transcription_inference`** | Code **MIT** ([repo](https://github.com/qiuqiangkong/piano_transcription_inference)); pretrained weights **CC-BY-4.0** ([Zenodo 4034264](https://zenodo.org/records/4034264), `CRNN_note_F1=0.9677_pedal_F1=0.9186.pth`, 172 MB) | PyPI 0.0.6 (2025-01-26) | PyTorch CRNN; transcribes whole recordings with `PianoTranscription.transcribe(audio, midi_path)`; librosa/ffmpeg | **No** — Python/PyTorch batch design; no streaming/mobile build verified | **Host-side/offline reference** for high-accuracy transcription. Paper reports MAESTRO onset F1 **96.72 %** (vs. Onsets and Frames 94.80 %) and pedal onset F1 91.86 % ([arXiv:2010.01815](https://arxiv.org/abs/2010.01815)) |
| **ByteDance `piano_transcription`** (training code) | README says **Apache 2.0**, but **no `LICENSE` file at repo root** (raw fetch 404 on 2026-12-26); GitHub licence detection: none | Archived **2025-12-08** | PyTorch training code (Python 3.7 / PyTorch 1.4 per README) | No | **Exclude** until licence file ambiguity is resolved; training code not needed for inference (use `piano_transcription_inference`) |
| **oemer** | **MIT** ([repo](https://github.com/BreezeWhite/oemer)) | v0.1.8 (2024-11-16); last push 2025-04-18 | Sheet-music OMR (images → MusicXML), not audio | n/a | Optional host-side OMR; low activity |
| **homr** | **AGPL-3.0** ([repo](https://github.com/liebharc/homr)) | No versioned release verified (tag `onnx_checkpoints`, 2025-08-18); active (push 2026-12-19) | Sheet-music OMR, ONNX models | n/a | Host-side optional tool only; AGPL obligations (see `LICENSING_RESEARCH.md`) |

### 5.2 Real-time feasibility on mobile — **assessment**

- **All evaluated piano transcription systems are offline/utterance-level.** None ships an Android real-time streaming implementation (**Verified**: repos provide file/array batch inference). Real-time use requires a sliding window (≈ 1–2 s of audio), hop (≈ 100–250 ms), overlap-add note stitching, resampling and onset de-duplication; this adds ≥ one window/hop of algorithmic latency (hundreds of ms) before compute latency.
- **Basic Pitch** is the only realistic on-device candidate: its paper positions it as lightweight for low-resource AMT ([arXiv:2203.09893](https://arxiv.org/abs/2203.09893)), and TFLite/ONNX exports exist in-repo. Still **Unverified**: real-time factor on Quest 3 (Snapdragon XR2 Gen 2) or PICO 4/4 Ultra, memory, accuracy on noisy headset-mic piano audio, and whether a streaming wrapper meets the latency target.
- **Kong et al. 2021** has the best reported note accuracy on MAESTRO but is batch PyTorch; on headsets it is not practical. Use it host-side (preparation/assessment) or as an optional server-side analyse-after-recording feature, not as a live detector.
- **Older/archived code** (Magenta, ByteDance) should not be introduced as new runtime dependencies; ByteDance repo also lacks a licence file.

### 5.3 Recommendation — **Proposed**

1. **MIDI-first:** when a MIDI keyboard is present, use MIDI for all authoritative note/timing/velocity/pedal data; never run audio transcription.
2. **No-MIDI MVP:** *record-then-transcribe*: record a phrase (≥ 2–5 s lead-in), then transcribe offline (on-device Basic Pitch via ONNX/TFLite runtime, or host-side `piano_transcription_inference`); show result for confirmation. Latency is not interactive.
3. **Acoustic recognition only where required:** optional live onset/multipitch corroboration (not authoritative timing) only after a device benchmark proves latency/accuracy; treat transcription as assistive and user-correctable.
4. **Do not ship** Magenta, ByteDance training repo, or PyTorch in the headset app.

---

## 6. Audio input path on Android / standalone XR

### 6.1 Godot 4.8 capture path — **Verified**

- Set project setting `audio/driver/enable_input = true` (default `false`) and add Android `RECORD_AUDIO` permission on export; Godot's OpenSL driver requests the runtime permission inside `input_start()` ([audio_driver_opensl.cpp](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/audio_driver_opensl.cpp), [Recording with microphone docs](https://docs.godotengine.org/en/4.8/tutorials/audio/recording_with_microphone.html)).
- Capture format: 44.1 kHz, mono, 16-bit; 2048-frame record buffer (46.4 ms per buffer arithmetic); input is exposed to Godot as stereo frames (duplicated mono) at `AudioServer.get_input_mix_rate()`.
- Godot pipeline for recognition (**Proposed**): input → dedicated audio bus (e.g. `MicCapture`) with `AudioEffectRecord`/`AudioEffectCapture` → ring buffer → `AudioInput` recognizer, **not routed to Master** (or explicitly muted so it never feeds back to speakers).
- `AudioStreamMicrophone` exists for simple monitor/level use, but for analysis prefer `AudioEffectCapture`/`AudioEffectRecord` frames (per docs; verify methods on 4.8 [`AudioEffectCapture`](https://docs.godotengine.org/en/4.8/classes/class_audioeffectcapture.html) / [`AudioEffectRecord`](https://docs.godotengine.org/en/4.8/classes/class_audioeffectrecord.html)).
- Sample-rate mismatch: device/HAL native rate may be 48 kHz (Quest/PICO native rates **Unverified** here; Meta docs elsewhere list 48 kHz capture), while Godot requests 44.1 kHz. The recognizer must read `AudioServer.get_input_mix_rate()` and resample if a custom capture path changes the rate; do not assume 44.1 kHz or 48 kHz.

### 6.2 Android recording source and pre-processing side effects

| Source / effect | Behaviour | Risk for pitch detection | Status |
|---|---|---|---|
| `MediaRecorder.AudioSource.DEFAULT` / `MIC` | Generic mic path; device may apply processing | Unknown processing | [Android docs](https://developer.android.com/reference/android/media/MediaRecorder.AudioSource) |
| `VOICE_COMMUNICATION` | Tuned for VoIP; "will for instance take advantage of echo cancellation or automatic gain control if available" | AEC comb-filtering of sustained piano tones; AGC pumping alters dynamics/onset detection | Verified doc |
| `VOICE_RECOGNITION` | Tuned for voice recognition | Often disables AGC/AEC; still may include NS | Verified doc (tuning unspecified) |
| `UNPROCESSED` (API 24+) | Requests unprocessed raw sound "if available", else behaves like `DEFAULT` | Preferred for pitch analysis when available | Verified doc |
| `VOICE_PERFORMANCE` (API 29+) | Live-performance processing; minimises latency and coupling with playback | Potentially useful for monitor path; may apply processing | Verified doc |
| `AcousticEchoCanceler`, `AutomaticGainControl`, `NoiseSuppressor` (AudioEffect on session) | Audio pre-processors; may be enabled by default depending on source ([AEC docs](https://developer.android.com/reference/android/media/audiofx/AcousticEchoCanceler)) | Can distort spectrum, suppress decaying piano partials, pump gain; must be disabled for analysis where possible | Verified docs |
| Godot 4.8 stock recorder | Requests `SL_IID_ANDROIDCONFIGURATION` but contains **no `SetConfiguration` call** → default source/preset; no API to pick `UNPROCESSED`/`VOICE_RECOGNITION` | Default processing is device-dependent and cannot be tuned from stock Godot | **Verified by source inspection**; audio impact Unverified on headsets |

**Implication:** for accurate pitch detection, a small custom Android capture plugin/GDExtension using `AudioRecord` with `UNPROCESSED` (or `VOICE_RECOGNITION`) and optional 48 kHz plus explicit effect disabling is likely needed (**Proposed**; validate benefit in Phase 0 before building).

### 6.3 Microphone hardware and routes

- Built-in headset mics (Quest 3 / PICO 4 / PICO 4 Ultra), headset-mic arrays, and external USB-C mics differ in frequency response, AGC, noise floor and placement relative to piano; headset mics sit near the user's mouth and may pick up breathing/voice, not the piano.
- Recommend recording calibration/benchmark on each device with both the built-in mic and an external USB mic; report SNR/frequency response and note-detection accuracy per route. **Unverified** on all three headsets.
- Practical user guidance: prefer an external USB microphone or line-in/audio interface where supported; avoid Bluetooth mics (high latency, low quality).
- Horizon OS: Meta AI listening silences other apps' mic capture ([Meta](https://developers.meta.com/vr/essentials/horizon-os-audio/)); handle capture gaps gracefully.

### 6.4 MIDI vs audio independence

- MIDI input (USB/BLE) bypasses Android audio capture entirely and remains available when microphone capture is blocked, muted, or interrupted.
- The app's input abstraction selects exactly one authoritative mode per session: `midi`, `audio_offline`, or `audio_realtime_research` (**Proposed**). Audio and MIDI may run simultaneously for research comparison, but the recognizer never fuses into authoritative note timing without explicit design review.

---

## 7. Recommended engine contracts

> Interface names and method sets below are **Proposed contracts** for the architecture/interface docs; they are not implemented code. Both engines expose status via signals/callbacks and plain data objects; neither references the other.

### 7.1 `AudioEngine` (playback only)

| Member | Signature (proposed) | Contract |
|---|---|---|
| Mode | `set_mode(mode: Enum{PianoVirtual, PianoPhysical, Hybrid})` | Switches synthesis/sampler backend; may crossfade; never touches input |
| Configure | `configure(config: AudioEngineConfig)` | Sets mix rate request, output latency request (desktop), master volume, polyphony limits, mute state |
| Patch | `load_patch(insert_id: int, asset: AssetRef) -> Result` | Loads SF2 preset/sample set; validates licence manifest presence (pack hash + licence id) |
| Note on | `note_on(note: int, velocity: int, channel: int = 0, offset_ms: float = 0.0) -> voice_token` | Starts voice; `offset_ms` allows synced starts to accompaniment |
| Note off | `note_off(note: int, channel: int = 0)` | Releases voice (enters release envelope; release sample) |
| Pedal | `set_pedal(down: bool, channel: int = 0)` | Sustain/soft pedal state; sample-accurate alignment to mix block desired |
| Panic | `all_notes_off()` | Immediate silence of synth voices |
| Accompaniment | `load_accompaniment(track: AssetRef, stems: int) -> Result`; `accompaniment_play(from_beats: float)`; `accompaniment_stop()`; `accompaniment_seek(beats: float)`; `set_stem_mute(stem: int, muted: bool)`; `set_accompaniment_gain_db(db: float)` | Uses `AudioStreamSynchronized` stems or `AudioStreamInteractive`; independent from input |
| Output muting | `set_output_muted(muted: bool)`; `set_master_volume_db(db: float)` | Implemented on output bus/stream gain; **must not** stop or alter `AudioInput` |
| Sync clock | `get_playback_clock_ms() -> float` | `get_playback_position() + get_time_since_last_mix() − get_output_latency()`, monotonic |
| Telemetry | `get_stats() -> AudioStats{output_latency_ms, voices_active, buffers_queued, underruns, patch_load_ms, render_cpu_pct}` | Consumed by benchmark harness |
| Signals | `patch_loaded`, `voice_stolen`, `underrun_detected`, `accompaniment_finished` | Read-only notifications |

### 7.2 `AudioInput` (capture + recognition only)

| Member | Signature (proposed) | Contract |
|---|---|---|
| Enumerate | `list_sources() -> [InputSource{id, kind (Mic or Midi), route, native_rate}]` | Read-only; no playback dependency |
| Configure | `configure(config: AudioInputConfig)` | Selects midi/audio capture, window/hop, pitch range, model, mic route |
| Capture control | `start_capture()`; `stop_capture()` | Idempotent; independent of `AudioEngine` state |
| Poll | `poll_capture()` returns captured frames + capture timestamps | Uses `AudioEffectCapture.get_buffer()` or custom `AudioRecord` bridge; capture bus must not feed Master |
| Events | `note_on_detected(note, velocity_est, t_capture_ms, confidence)`, `note_off_detected`, `onset_detected`, `frame_pitch_estimate`, `capture_interrupted(reason)`, `capture_resumed` | Timestamps in capture-clock domain, not render-frame time |
| Offline job | `transcribe_batch(pcm, sample_rate, model) -> TranscriptionResult{notes, pedals, provenance}` | Runs record-then-transcribe; reports real-time factor |
| Telemetry | `get_stats() -> InputStats{capture_rate, frames_dropped, input_latency_ms, inference_ms, rtf, model}` | For benchmark harness |
| Guarantee | Recognizer core is a pure function of captured PCM (or MIDI) + config; unit tests run headless on fixture WAV; results must be identical when `AudioEngine` is muted, stopped or absent | Acceptance criterion |

### 7.3 Failure isolation rules — **Proposed**

- Engine crash/restart in one subsystem must not block the other. If the microphone permission is denied, `AudioEngine` still plays. If playback backend fails to load, `AudioInput` and MIDI still work.
- Muting output must never call `AudioServer.set_enable_tagging_used_audio_streams`/disable input or stop capture. Master mute via bus volume; capture bus routed to a separate sink or muted at Master only.
- The UI shows output state and capture state separately (e.g. "Output: muted", "Mic: capturing").

---

## 8. Latency and accuracy benchmark plan — **Proposed**

### 8.1 Test matrix

| Factor | Levels |
|---|---|
| Devices | Quest 3, PICO 4, PICO 4 Ultra; desktop Linux and Windows dev machines |
| Output route | Built-in speakers, wired headphones/USB-C audio (if supported), Bluetooth (warning path only) |
| Playback backend | TinySoundFont primary, FluidSynth optional, Godot-native sampler; 1/16/32/64 voices held with pedal |
| Input route | Built-in headset mic, external USB mic (Quest/PICO support **Unverified**), MIDI keyboard |
| Recognition | MIDI ground truth; Basic Pitch TFLite/ONNX on-device; Kong et al. host-side; input acoustic test set + MAESTRO test split |

### 8.2 Metrics and instruments

| Area | Metric | Method | Pass/fail (provisional) |
|---|---|---|---|
| Output latency | P50/P95 click-to-acoustic onset; loopback round-trip; `AudioServer.get_output_latency()` delta | §2.4 procedure; ≥ 200 trials per route | Ratify after Phase 0; target table §2.5 |
| Stability | Underruns/min at 64 voices during 120 Hz XR load; CPU % audio thread | `AudioStats.underruns` + `dumpsys audio_flinger` fast-track check (`F` flag) | 0 audible dropouts in 10-min soak |
| Footprint | APK/AAB size delta, RSS after loading default bank, patch load time | `adb shell dumpsys meminfo`, timestamps | To be set after bank selection |
| Transcription accuracy (offline) | Note onset F1 (±50 ms), onset/offset MAE, note-with-offset F1, frame F1, velocity MAE, pedal onset F1 | Standard MAESTRO test-split protocol (mirrors Kong et al. metrics) on host; on-device parity check | Host-side Kong reference: reproduce published onset F1 96.72 % / pedal 91.86 %; on-device Basic Pitch: no published target — establish baseline |
| Transcription speed | Real-time factor (audio seconds / wall seconds), P95 inference ms per window, memory | On each headset, fixed 30 s / 2 min piano recordings | Offline: RTF ≤ 0.2 (≥ 5× faster than real time) on headset; live: end-to-end note latency ≤ 500 ms for assistive use only |
| Input robustness | Accuracy vs mic route, background noise, AGC/AEC source preset | Recorded fixtures played through speakers in room + real acoustic piano | Compare `UNPROCESSED` vs default capture |
| Independence | Recognition output hash with output unmuted vs muted vs stopped; capture continuity under output mute toggling | Automated headless + on-device test | Bit-identical recognition results across output states |

### 8.3 Test data

- Licence-audited fixture WAVs (own recordings or CC0/CC-BY packs) stored in benchmark harness, not shipped to users unless licensed.
- MAESTRO test split (dataset licence must be checked separately before use — **Unverified** in this pass).
- Synthetic piano tone fixtures for unit tests (Karplus-Strong/sine-additive) requiring no third-party rights.

### 8.4 Deliverables of Phase-0 benchmark

Per-device latency table (raw + summary), underrun logs, memory/APK measurements, Basic Pitch/Kong-style accuracy table on the same fixtures, recommendation whether to build an Oboe/AAudio driver and/or custom `AudioRecord` capture plugin.

---

## 9. Playback licensing notes (summary; full analysis in `LICENSING_RESEARCH.md` and `LICENSE_AUDIT.md`)

### 9.1 FluidSynth (LGPL-2.1)

- If FluidSynth is shipped, ship it as a **separate dynamically linked shared library** (`libfluidsynth.so` on Android, `.so`/`.dll`/`.dylib` on desktop) alongside its bundled dependency libraries — **not** statically linked into the Godot app binary or GDExtension. This is also how FluidSynth's own docs recommend satisfying LGPL: keep it as a separate library file so it can be replaced independently ([FluidSynth Licensing FAQ](https://www.fluidsynth.org/wiki/LicensingFAQ/), [BuildingForAndroid](https://github.com/FluidSynth/fluidsynth/blob/master/doc/wiki/BuildingForAndroid.md)).
- Required when shipping:
  1. Include the **LGPL-2.1 licence text** and FluidSynth copyright notices in the app's licences screen / notices file.
  2. Prominent notice that FluidSynth is used and is covered by LGPL-2.1.
  3. Provide **complete corresponding source code** for the exact FluidSynth build (plus any modifications and build scripts needed to rebuild it), e.g. source archive alongside release or a durable written offer in the notices; include the same for bundled LGPL dependencies.
  4. Allow the user to replace/relink the library (dynamic `.so` satisfies this if packaging/loader permits; avoid locking by hash/signature in app code).
- **Static linking is not acceptable for our default distribution:** LGPL-2.1 §6 requires that the user be able to modify the library and relink the application — with static linking this means shipping the app's relinkable object files or the whole combined work under LGPL terms. For a closed-source or plain Apache-2.0 app this is a material compliance and engineering burden; avoid.
- FluidSynth builds must not enable GPL-only optional dependencies (would turn the build GPL); the official 2.6.4 Android prebuilt is built from the project's own script — verify its configure flags/dependencies before shipping (**Unverified** in this pass).

### 9.2 Godot audio classes

MIT; no extra obligations beyond Godot's own MIT notice.

### 9.3 SoundFonts / samples

As §4: copy licence + attribution into notices and app licences screen; keep per-pack manifest and hash; never bundle an unverified pack.

---

## 10. Open questions / unverified items

| # | Item | Why it matters | Next step |
|---|---|---|---|
| A1 | Actual key-to-sound latency on Quest 3 / PICO 4 / PICO 4 Ultra with Godot 4.8 stock OpenSL path | Determines whether Oboe driver is mandatory | Phase-0 acoustic/loopback measurement |
| A2 | Native output sample rate and buffer properties on each headset | Stock driver hard-codes 44.1 kHz; resampling may add latency | Query `AudioManager`/HAL via adb on devices |
| A3 | Whether Meta/PICO expose low-latency audio features (`android.hardware.audio.low_latency` / `.pro`) | Indicates achievable latency | `adb shell pm list features` |
| A4 | TinySoundFont compile/run on Android ARM64 via GDExtension; CPU/memory at 64 voices | Primary backend feasibility | Build spike + benchmark |
| A5 | TinySoundFont SF3 (Ogg Vorbis) support | MuseScore_General SF3 size advantage | Check `tsf.h` docs/source |
| A6 | FluidSynth 2.6.4 Android prebuilt dependency list and licence notices | LGPL compliance + APK size | Download `fluidsynth-v2.6.4-android24.zip`, inspect `.so`s and licences |
| A7 | Real-time Basic Pitch (ONNX/TFLite) latency/accuracy on headsets | No-MIDI feature scope | On-device spike with fixture recordings |
| A8 | Mic route quality and effect presets on headsets; whether `UNPROCESSED` capture improves accuracy | Recognition accuracy | Android plugin prototype + A/B test |
| A9 | Bluetooth route detection API availability from Godot | Warning UX | Android plugin query of `AudioManager.getDevices()` |
| A10 | MAESTRO dataset licence terms | Benchmark data only, not shipped | Read dataset licence page before download |
| A11 | `AudioStreamWAV` loading of OGG/FLAC/MP3 at runtime vs imported streams | Sample-pack compression pipeline | Verify with 4.8 docs/experiment |
| A12 | Godot 4.8 `AudioEffectCapture` exact API and frame timing | Capture implementation | Read class docs + test |

---

## 11. Sources (all accessed 2026-12-26)

**Godot engine and documentation**

1. Godot 4.8 release notes — https://godotengine.org/releases/4.8 ; release tag 4.8-stable (2026-12-10) — https://github.com/godotengine/godot/releases/tag/4.8-stable
2. Godot 4.8-stable Android OpenSL driver — https://github.com/godotengine/godot/blob/4.8-stable/platform/android/audio_driver_opensl.cpp and https://github.com/godotengine/godot/blob/4.8-stable/platform/android/audio_driver_opensl.h
3. Godot 4.8 ProjectSettings — https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html
4. Godot 4.8 Sync the gameplay with audio and music — https://docs.godotengine.org/en/4.8/tutorials/audio/sync_with_audio.html
5. Godot 4.8 AudioStreamGenerator — https://docs.godotengine.org/en/4.8/classes/class_audiostreamgenerator.html
6. Godot 4.8 AudioStreamPolyphonic / AudioStreamPlaybackPolyphonic — https://docs.godotengine.org/en/4.8/classes/class_audiostreampolyphonic.html , https://docs.godotengine.org/en/4.8/classes/class_audiostreamplaybackpolyphonic.html
7. Godot 4.8 AudioStreamSynchronized — https://docs.godotengine.org/en/4.8/classes/class_audiostreamsynchronized.html
8. Godot 4.8 AudioStreamInteractive — https://docs.godotengine.org/en/4.8/classes/class_audiostreaminteractive.html
9. Godot 4.8 AudioStreamWAV — https://docs.godotengine.org/en/4.8/classes/class_audiostreamwav.html
10. Godot 4.8 Audio streams / Audio buses / Recording with microphone — https://docs.godotengine.org/en/4.8/tutorials/audio/audio_streams.html , https://docs.godotengine.org/en/4.8/tutorials/audio/audio_buses.html , https://docs.godotengine.org/en/4.8/tutorials/audio/recording_with_microphone.html
11. Godot 4.8 Complying with licenses — https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html
12. Godot 4.8 Exporting for Android — https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html
13. Godot proposal #2358 (Oboe on Android) — https://github.com/godotengine/godot-proposals/issues/2358 ; PR #109120 — https://github.com/godotengine/godot/pull/109120
14. Godot 4.8-stable `LICENSE.txt` — https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt

**Android audio and capture**

15. Android NDK — High-performance audio / Audio latency — https://developer.android.com/ndk/guides/audio , https://developer.android.com/ndk/guides/audio/audio-latency
16. AOSP — Audio latency for app developers — https://source.android.com/docs/core/audio/latency/app ; Measure audio latency — https://source.android.com/docs/core/audio/latency/measure
17. Android Developers — Oboe audio library — https://developer.android.com/games/sdk/oboe
18. Oboe wiki — TechNote_BluetoothAudio — https://github.com/google/oboe/wiki/TechNote_BluetoothAudio
19. Android issue tracker 571407509 — https://issuetracker.google.com/issues/571407509 (A2DP latency observations, 2026-10-08)
20. Android Developers — MediaRecorder.AudioSource — https://developer.android.com/reference/android/media/MediaRecorder.AudioSource
21. Android Developers — AcousticEchoCanceler — https://developer.android.com/reference/android/media/audiofx/AcousticEchoCanceler
22. Meta — Horizon OS Audio — https://developers.meta.com/vr/essentials/horizon-os-audio/

**Playback libraries**

23. FluidSynth repository (LGPL-2.1) — https://github.com/FluidSynth/fluidsynth ; release v2.6.4 (2026-12-13) — https://github.com/FluidSynth/fluidsynth/releases/tag/v2.6.4
24. FluidSynth — Android README — https://github.com/FluidSynth/fluidsynth/blob/master/doc/android/README.md
25. FluidSynth wiki — Using prebuilt libraries on Android — https://www.fluidsynth.org/wiki/Using-prebuilt-libraries-on-Android/
26. FluidSynth wiki — Licensing FAQ — https://www.fluidsynth.org/wiki/LicensingFAQ/
27. FluidSynth wiki — Building for Android — https://github.com/FluidSynth/fluidsynth/blob/master/doc/wiki/BuildingForAndroid.md
28. TinySoundFont — https://github.com/schellingb/TinySoundFont ; licence — https://raw.githubusercontent.com/schellingb/TinySoundFont/main/LICENSE

**SoundFonts and samples**

29. FluidR3_GM licence copy — https://github.com/pinkflames/fluid-soundfont/blob/main/LICENSE
30. GeneralUser GS — https://github.com/mrbumpy409/GeneralUser-GS ; licence text — https://raw.githubusercontent.com/mrbumpy409/GeneralUser-GS/main/documentation/LICENSE.txt
31. MuseScore_General licence — https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General_License.md ; MuseScore handbook — https://musescore.org/en/handbook/3/soundfonts-and-sfz-files
32. Salamander Grand Piano — https://github.com/sfzinstruments/SalamanderGrandPiano ; FreePats Acoustic Grand Piano page — https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html
33. FreePats General MIDI set — https://freepats.zenvoid.org/SoundSets/general-midi.html ; FreePats About — https://freepats.zenvoid.org/about.html
34. Sonatina Symphonic Orchestra — https://github.com/peastman/sso ; CC Sampling Plus 1.0 deed — https://creativecommons.org/licenses/sampling+/1.0/
35. University of Iowa Musical Instrument Samples — https://theremin.music.uiowa.edu/MIS.html

**Transcription / OMR**

36. Spotify Basic Pitch — https://github.com/spotify/basic-pitch ; Bittner et al., arXiv:2203.09893 — https://arxiv.org/abs/2203.09893
37. Magenta (Onsets and Frames) — https://github.com/magenta/magenta ; Hawthorne et al., arXiv:1710.11153 — https://arxiv.org/abs/1710.11153
38. piano_transcription_inference — https://github.com/qiuqiangkong/piano_transcription_inference ; PyPI 0.0.6 metadata — https://pypi.org/pypi/piano_transcription_inference/json
39. Kong et al., arXiv:2010.01815 — https://arxiv.org/abs/2010.01815 ; pretrained model, Zenodo 4034264 (CC-BY-4.0) — https://zenodo.org/records/4034264
40. ByteDance piano_transcription — https://github.com/bytedance/piano_transcription
41. oemer — https://github.com/BreezeWhite/oemer ; homr — https://github.com/liebharc/homr
