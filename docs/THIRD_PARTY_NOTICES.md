# Third-Party Notices — OpenPianoVR

| Field | Value |
|---|---|
| Deliverable | Third-party attribution and licence notice templates |
| Last updated | **2026-12-26** |
| Project | OpenPianoVR (project source licensed under **Apache-2.0**, see `LICENSE`) |
| Maintained alongside | `docs/DEPENDENCIES.md`, `docs/SOFTWARE_BILL_OF_MATERIALS.md`, `docs/LICENSE_AUDIT.md` |
| Status | Engineering/compliance document — **not legal advice**; legal review required before distribution |

**Status key**

- **BUNDLED** — actually included in the current repository/prototype, or unavoidably included in every exported build of this Godot project (e.g. the Godot Engine runtime compiled into export templates).
- **REQUIRED WHEN VENDORED/BUILT** — notice text is ready and must be included once the component is added to a shipped build.
- **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** — optional/research dependency; nothing from it is currently distributed.

> **Current repository fact (2026-12-26):** the repository contains only project code, project-created assets (`icon.svg`), docs and the Apache-2.0 `LICENSE`. No third-party addon, SoundFont, sample pack, ML model or library is committed yet, and the Godot OpenXR Vendors addon is staged outside the repo (`/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors`) rather than vendored. The Godot Engine runtime itself is included in any exported build via the Godot export templates.

---

## 1. Status summary

| Component | Status | Notice in this document |
|---|---|---|
| Godot Engine 4.8-stable | **BUNDLED** (in every exported build via export template; not in repo source) | §2 — full MIT notice |
| Godot Engine third-party libraries (FreeType, HarfBuzz, etc. as compiled into the engine) | **BUNDLED** with engine | §2.2 — retrieved via `Engine.get_license_info()` / `GODOT_COPYRIGHT.txt` |
| Godot OpenXR Vendors 5.2.1-stable (MIT plugin code; Apache-2.0 PICO/Khronos/Magic Leap/Android XR/Meta-loader components; proprietary Meta components) | **REQUIRED WHEN VENDORED** (staged only, not yet in repo; required for Quest/PICO XR exports) | §3 — full MIT notice + per-vendor references |
| TinySoundFont | **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** (recommended primary SF2 synth) | §4.1 |
| FluidSynth 2.6.4 (LGPL-2.1) | **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** (optional dynamic backend) | §4.2 |
| MuseScore_General 0.2 / FluidR3_GM 3.1 / Salamander Grand Piano V3 / Upright Piano KW / YDP Grand Piano / GeneralUser GS / Iowa MIS | **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** (no SoundFont/sample pack is in the repo) | §4.3 |
| Basic Pitch, piano_transcription_inference (MIT code + CC-BY-4.0 weights), Magenta, oemer | **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** | §4.4 |
| Audiveris, homr (AGPL-3.0) | **NOT BUNDLED IN APP** (host-side optional tools only; notices below if redistributed as host tools) | §4.5 |
| MediaPipe, OpenCV, LiteRT, ONNX Runtime, OpenXR SDK | **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED** | §4.6 |
| Sonatina Symphonic Orchestra, FreePats General MIDI, ByteDance `piano_transcription`, Lynx addon binaries | **REJECTED / EXCLUDED — do not bundle** | §5 |

---

## 2. Godot Engine — MIT (BUNDLED in every exported build)

**Component:** Godot Engine 4.8-stable (https://godotengine.org, https://github.com/godotengine/godot, release tag `4.8-stable`, 2026-12-10).
**Licence:** MIT. Source of text: `LICENSE.txt` at tag `4.8-stable` (https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt).

### 2.1 Full MIT notice (ship verbatim)

```text
This game uses Godot Engine, available under the following license:

Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

**How to include at runtime (Godot 4.8):** show the text of `Engine.get_license_text()` in the in-app **Open Source Licences** screen (or credits); Godot's [Complying with licenses](https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html) documentation lists credits screen, licences screen, output log, accompanying file, printed manual, or a link to `godotengine.org/license` in the game's documentation/credits as acceptable placements. Using `Engine.get_license_text()` guarantees the text matches the exact engine build.

### 2.2 Godot Engine third-party libraries (BUNDLED with the engine; separate from MIT)

Godot's documentation states that the engine incorporates third-party libraries "compatible with, but not covered by Godot's MIT license", which require their own copyright statements and licence texts. Include:

- `Engine.get_license_info()` and `Engine.get_copyright_info()` output in the licences screen; and
- Godot's `COPYRIGHT.txt` from the matching release (e.g. saved in the distribution as `GODOT_COPYRIGHT.txt`), as suggested by the Godot docs.

**Template line for the licences screen:**

```text
Godot Engine includes third-party components under their own licenses.
The full list and license texts for this build are available below (Engine.get_license_info())
and in the accompanying GODOT_COPYRIGHT.txt file.
```

---

## 3. Godot OpenXR Vendors 5.2.1-stable — MIT + Apache-2.0 + proprietary Meta components (REQUIRED WHEN VENDORED — currently staged only, not in repo)

**Component:** Godot OpenXR Vendors plugin `5.2.1-stable` (released 2026-12-08; upstream commit `20d6183c82a3133fec91a1b9b82df40562d5fd29`; https://github.com/GodotVR/godot_openxr_vendors). Staged locally at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors` (archive SHA-256 `feeac18cae3274b007607ddd032bdf4aaf3f1f60cba13619b7d7e02019dee2f8`).

**Status:** Not yet committed to this repository. **Include this section in the app's licences screen and notices file for any build that includes the addon.**

### 3.1 Full MIT notice for the plugin (ship verbatim with any build using the addon)

Source: upstream `LICENSE` at tag `5.2.1-stable` (note: this file is **missing** from the staged addon copy; restore it when vendoring).

```text
MIT License

Copyright (c) 2022-present Godot XR contributors (see CONTRIBUTORS.md)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### 3.2 Apache-2.0 components (ship licence text + attribution)

The staged addon contains Apache License 2.0 texts (unmodified standard text, SHA-256 `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac`) in:

- `meta/LICENSE-LOADER` (Meta OpenXR loader component)
- `pico/LICENSE` (PICO components)
- `khronos/LICENSE` (Khronos OpenXR loader component; manifest comments: "Khronos OpenXR loader manifest content (v1.0.34)")
- `magicleap/LICENSE` (Magic Leap components)
- `androidxr/LICENSE` (Android XR components)

**Template notice:**

```text
Godot OpenXR Vendors includes components from the Khronos Group, PICO, Magic Leap
and Android XR, and a Meta OpenXR loader component, licensed under the Apache
License, Version 2.0 (https://www.apache.org/licenses/LICENSE-2.0).
Copies of the license texts are included with the plugin (meta/LICENSE-LOADER,
pico/LICENSE, khronos/LICENSE, magicleap/LICENSE, androidxr/LICENSE) and in this
application's open-source license texts.
```

(Retain any `NOTICE` file supplied upstream; none were present in the staged copy.)

### 3.3 Meta proprietary SDK component (include notice + link; requires legal review)

The staged addon includes `meta/LICENSE-SDK` (SHA-256 `83c6e24324fb6ecf0f4ca430833f8cb059f06604a0a5d4aa6c252f97cf71c99a`), which reads verbatim:

```text
Copyright © Facebook Technologies, LLC and its affiliates. All rights reserved.

Your use of this SDK or tool is subject to the Oculus SDK License Agreement, available at https://developer.oculus.com/licenses/oculussdk/
```

**Template notice for builds containing Meta components (verbatim local text; add the current agreement title/link as well):**

```text
Portions of this application include components provided by Meta Platforms
Technologies, LLC and its affiliates.
Copyright © Meta Platform Technologies, LLC and its affiliates. All rights reserved.

Use of these components is subject to the Meta Platform Technologies SDK
License Agreement (formerly the Oculus SDK License Agreement), available at
https://developer.oculus.com/licenses/oculussdk/ (https://developers.meta.com/vr/licenses/oculussdk/).
```

Notes for release engineers:
- Local `LICENSE-SDK` says "Facebook Technologies, LLC"; the online agreement now says "Meta Platform Technologies, LLC" — reproduce the local file verbatim in notices and consult counsel on the exact required wording for the current agreement.
- Do **not** describe the addon as wholly MIT; the upstream README states some vendor-specific components have separate terms.
- Exclude `lynx` binaries until a licence is confirmed (see §5).

---

## 4. Optional / unshipped dependencies — NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED

> Every item in this section is **NOT BUNDLED YET — NOTICE TO BE ADDED WHEN BUNDLED**. The text below is the ready-to-enable notice to copy into the app's licences screen and `THIRD_PARTY_NOTICES.md` at the moment the component is added to a shipped build, together with its verified commit/version and file hash in the SBOM.

### 4.1 TinySoundFont (MIT) — *Not bundled yet — notice to be added when bundled*

Recommended primary SF2 synthesiser. **Source:** https://github.com/schellingb/TinySoundFont; `LICENSE` file (Copyright (C) 2017–2023 Bernhard Schelling; based on SFZero, Copyright (C) 2012 Steve Folta).

```text
TinySoundFont
Copyright (C) 2017-2023 Bernhard Schelling
Based on SFZero, Copyright (C) 2012 Steve Folta (https://github.com/stevefolta/SFZero)

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the "Software"), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
of the Software, and to permit persons to whom the Software is furnished to do
so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### 4.2 FluidSynth 2.6.4 (LGPL-2.1) — *Not bundled yet — notice to be added when bundled*

Only if the optional high-fidelity backend is shipped (dynamic linking only). **Source:** https://github.com/FluidSynth/fluidsynth (tag `v2.6.4`, 2026-12-13).

**Required when bundled:**
1. The complete **GNU Lesser General Public License v2.1** text (from FluidSynth's `LICENSE` or https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html).
2. FluidSynth copyright/author notices (see upstream `AUTHORS`).
3. A written offer / URL for the complete corresponding source of the exact `libfluidsynth.so` build, its build scripts, and any modifications (and the LGPL/other open-source licences of bundled dependency `.so` files such as `libc++_shared.so`).
4. Statement that the library is dynamically linked and can be replaced.

**Template notice:**

```text
This application uses FluidSynth <version/build-id>, a real-time software
synthesizer, dynamically linked as a separate library.

FluidSynth is free software: you can redistribute it and/or modify it under the
terms of the GNU Lesser General Public License as published by the Free Software
Foundation, either version 2.1 of the License, or (at your option) any later
version. FluidSynth is distributed WITHOUT ANY WARRANTY; see the GNU Lesser
General Public License for more details.

A copy of the GNU Lesser General Public License v2.1 is included in this
application's license screen. Corresponding source code for FluidSynth
<version/build-id>, including build scripts and any modifications, is available
at <source archive URL / written offer contact>, valid for at least three years.
```

### 4.3 SoundFonts and sample packs — *Not bundled yet — notice to be added when bundled*

No SoundFont or sample pack is currently committed. Add **only** packs that passed the audit in `LICENSE_AUDIT.md`; copy the pack's `LICENSE.txt`/`ATTRIBUTION.md` into the app licences screen and ship the exact notices below.

| Pack | Status | Ready-to-enable notice |
|---|---|---|
| **MuseScore_General 0.2** (MIT) | Not bundled yet — notice to be added when bundled | `MuseScore_General.sf2/.sf3 (v0.2) — FluidR3 (original) by Frank Wen Copyright (c) 2000-02; Mono conversion (FluidR3Mono) by Michael Cowgill Copyright (c) 2014-17; Adaptation for MuseScore_General by S. Christian Collins Copyright (c) 2018-19; Temple Blocks provided by Ethan Winer Copyright (c) 2002; Drumline Cymbals provided by Michael Schorsch Copyright (c) 2016. Licensed under the MIT License.` + full MIT text + upstream `MuseScore_General_License.md` |
| **FluidR3_GM 3.1** (MIT) | Not bundled yet — notice to be added when bundled | `Fluid (R3) General MIDI SoundFont. Copyright (c) 2000-2002, 2008 Frank Wen <getfrank@gmail.com>. Released under the MIT License.` + full MIT text |
| **Salamander Grand Piano V3** (CC-BY 3.0) | Not bundled yet — notice to be added when bundled | `"Salamander Grand Piano V3" by Alexander Holm, licensed under Creative Commons Attribution 3.0 Unported (CC BY 3.0) — https://creativecommons.org/licenses/by/3.0/. Changes: <subset/re-encoding if any>.` |
| **YDP Grand Piano** (CC-BY 3.0) | Not bundled yet — notice to be added when bundled | `YDP Grand Piano — built from Zenph Studios Yamaha Disklavier Pro multisamples for OLPC (recordings by Dr. Mikhail Krishtal and team, Zenph Studios; OLPC sample library), SoundFont adaptation by Roberto for FreePats (2016-08-04). Licensed under CC BY 3.0 — https://creativecommons.org/licenses/by/3.0/. Changes: <if any>.` |
| **Upright Piano KW** (CC0 1.0) | Not bundled yet — notice to be added when bundled | `Upright Piano KW (2022-02-21) recorded by Gonzalo and Roberto, processed by Roberto for FreePats; dedicated to the public domain under CC0 1.0 — https://creativecommons.org/publicdomain/zero/1.0/.` |
| **GeneralUser GS 2.0.3** (GeneralUser GS License v2.0) | Not bundled yet — **legal sign-off pending**; notice to be added only if approved | `GeneralUser GS by S. Christian Collins — https://schristiancollins.com/generaluser — used under the GeneralUser GS License v2.0 (full LICENSE.txt reproduced in the license screen).` |
| **University of Iowa MIS** | Not bundled yet — **legal sign-off pending**; notice to be added only if approved | `Recordings courtesy of the University of Iowa Electronic Music Studios (Lawrence Fritts) — https://theremin.music.uiowa.edu/MIS.html.` |

### 4.4 Transcription / ML research tools — *Not bundled yet — notice to be added when bundled*

| Component | Licence | Status | Ready-to-enable notice |
|---|---|---|---|
| **Basic Pitch 0.4.0** (Spotify) | Apache-2.0 | Not bundled yet — notice to be added when bundled | `Basic Pitch — Copyright 2022 Spotify AB. Licensed under the Apache License, Version 2.0 (https://www.apache.org/licenses/LICENSE-2.0).` + Apache-2.0 text; add model-file licence record (unverified as separate terms) |
| **piano_transcription_inference 0.0.6** (Kong et al.) | MIT (code) + CC-BY-4.0 (weights, Zenodo 4034264) | Not bundled yet — notice to be added when bundled; host-side/offline only | `piano_transcription_inference — Copyright (c) Qiuqiang Kong and contributors. MIT License.` + MIT text + `Pretrained model: "High-resolution Piano Transcription with Pedals..." by Qiuqiang Kong, Zenodo record 4034264 (https://zenodo.org/records/4034264), licensed CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).` + indicate changes if any |
| **Magenta / Onsets and Frames 2.1.4** | Apache-2.0 | Not adopted; if ever bundled: notice to be added | `Magenta — Copyright Google LLC. Licensed under the Apache License, Version 2.0.` + verify checkpoint terms first |
| **oemer 0.1.8** | MIT | Not bundled yet — notice to be added when bundled (host-side only recommended) | `oemer — MIT License` (copy upstream `LICENSE`) |

### 4.5 Host-side OMR tools (AGPL-3.0) — *Not bundled in app*

| Component | Licence | Status | Notice if redistributed as host-side tool |
|---|---|---|---|
| **Audiveris 5.11.0** | AGPL-3.0 | Not bundled in app; optional host-side separate tool | `Audiveris — Copyright (c) Audiveris contributors. Licensed under the GNU Affero General Public License v3.0 (https://www.gnu.org/licenses/agpl-3.0.html). Corresponding source for version 5.11.0 is available at https://github.com/Audiveris/audiveris/tree/5.11.0.` + AGPL-3.0 text + source offer for any modifications; publish source if a modified version is offered over a network |
| **homr** | AGPL-3.0 | Not bundled in app; optional research tool | `homr — Licensed under the GNU Affero General Public License v3.0. Source: https://github.com/liebharc/homr (commit <hash>).` + AGPL-3.0 text + source offer |

### 4.6 Runtimes and SDKs — *Not bundled yet — notice to be added when bundled*

| Component | Licence | Ready-to-enable notice |
|---|---|---|
| **MediaPipe 1.5.0** | Apache-2.0 | `MediaPipe — Copyright Google LLC. Licensed under the Apache License, Version 2.0.` + Apache-2.0 text; model bundle notices per model card |
| **OpenCV 5.1.0** | Apache-2.0 | `OpenCV — Licensed under the Apache License, Version 2.0.` + Apache-2.0 text |
| **LiteRT 2.5.0** (TensorFlow Lite successor) | Apache-2.0 | `LiteRT (TensorFlow Lite) — Copyright Google LLC. Licensed under the Apache License, Version 2.0.` + Apache-2.0 text |
| **ONNX Runtime 1.32.0** | MIT | `ONNX Runtime — Copyright (c) Microsoft Corporation. MIT License.` + MIT text |
| **OpenXR SDK / Loader (Khronos) 1.1.65 / 1.1.63 headers** | Apache-2.0 (dual Apache-2.0 OR MIT for headers/loader files; spec sources CC-BY-4.0) | `OpenXR SDK — Copyright 2017-2026 The Khronos Group Inc. Licensed under the Apache License, Version 2.0 (certain files dual-licensed Apache-2.0 OR MIT).` + Apache-2.0 text; no Khronos logo/trademark branding |
| **AndroidX Fragment 1.8.6 / Core Splashscreen 1.0.1** | Apache-2.0 (verify at pin) | `AndroidX libraries — Copyright The Android Open Source Project. Licensed under the Apache License, Version 2.0.` |

---

## 5. Explicitly excluded components (do not add notices; do not bundle)

| Component | Reason |
|---|---|
| **Sonatina Symphonic Orchestra** | CC Sampling Plus 1.0 (retired; verbatim whole-work redistribution limited to non-commercial; advertising excluded; uncertain legacy provenance) |
| **FreePats General MIDI set** | GPL-3.0-or-later with exception (copyleft); incomplete set |
| **ByteDance `piano_transcription`** | Archived; README claims Apache-2.0 but no LICENSE file — licence unverified |
| **Lynx AAR (`godotopenxr-lynx-*.aar`)** | No licence file in addon copy; exclude from builds and from distributed addon folders until clarified |
| **Magenta / ByteDance training code in-app** | Archived/ambiguous; not adopted for runtime |

---

## 6. How notices are generated and updated

**Single source of truth.** `docs/DEPENDENCIES.md` (what/why/licence) + `docs/SOFTWARE_BILL_OF_MATERIALS.md` (exact versions, scope, bundled flag, hashes) + this file (user-facing notice texts) + upstream licence files copied under `licenses/` (proposed). These four must change in the same pull request whenever a dependency is added, upgraded, bundled or removed.

**Update procedure (proposed, to be enforced in CI):**

1. **Add/upgrade a dependency:** complete the licence review checklist (`LICENSING_RESEARCH.md` §4); update `DEPENDENCIES.md`, `SOFTWARE_BILL_OF_MATERIALS.md`, `LICENSE_AUDIT.md` (if risk changes) and this file.
2. **Promote from "Not bundled yet" to "Bundled":** insert the component's full licence text (or copy under `licenses/` and link it), add the exact version/commit + SHA-256 to the SBOM, move the entry into the bundled section, and re-verify the notice against upstream at the pinned version.
3. **Vendoring/copying licence files:** copy upstream `LICENSE`, `NOTICE`, `COPYING` and asset `LICENSE.txt`/`ATTRIBUTION.md` files verbatim into the repo (e.g. `addons/godotopenxrvendors/LICENSE`, `assets/audio/<pack>/LICENSE.txt`, `licenses/<component>/`).
4. **Build-time generation of the in-app licence screen:** a Godot autoload/scene (to be implemented) should render (a) `Engine.get_license_text()` + `Engine.get_license_info()` + `Engine.get_copyright_info()` from the engine build, and (b) the bundled notices from this file (converted to plain text/JSON at build time by a script, e.g. `tools/export_licenses.py` — **proposed, not yet implemented**).
5. **CI gate (proposed):** a check fails the build if (a) a dependency in the SBOM is marked `bundled: yes` without a notice section here, (b) an audio/SoundFont file exists without a manifest entry and `LICENSE.txt`, (c) any AGPL/GPL/Lynx path appears under app export directories, or (d) notice text for Godot / Godot OpenXR Vendors is missing.
6. **Release checklist:** re-run licence audit; export licences screen screenshot; attach `THIRD_PARTY_NOTICES.md`, `SOFTWARE_BILL_OF_MATERIALS.md` and source offer (if FluidSynth) to the release record; bump "Last updated" date.
7. **Keep a dated snapshot:** archive the rendered notices and upstream licence files (with hashes) per release tag.

**Formatting rule for notices in this file.** Full licence texts for MIT/TinySoundFont are embedded directly; Apache-2.0 and LGPL-2.1 texts may be included by reference to a shipped copy under `licenses/` as long as the app's licences screen displays the complete text. When in doubt, ship the full text.

---

## 7. Sources (accessed 2026-12-26)

1. Godot 4.8-stable `LICENSE.txt` — https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt ; release — https://github.com/godotengine/godot/releases/tag/4.8-stable ; Complying with licenses — https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html
2. Godot OpenXR Vendors 5.2.1-stable upstream `LICENSE` — https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/LICENSE ; repo/README — https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable ; release — https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable
3. Local staged addon files — `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/{meta/LICENSE-SDK,meta/LICENSE-LOADER,pico/LICENSE,khronos/LICENSE,magicleap/LICENSE,androidxr/LICENSE,plugin.gdextension}`; archive `/tmp/opencode/research/vendors/addon.zip` (SHA-256 `feeac18c…dee2f8`)
4. Meta Platform Technologies SDK License Agreement — https://developer.oculus.com/licenses/oculussdk/ (redirects to https://developers.meta.com/vr/licenses/oculussdk/)
5. TinySoundFont `LICENSE` — https://raw.githubusercontent.com/schellingb/TinySoundFont/main/LICENSE ; repo — https://github.com/schellingb/TinySoundFont
6. FluidSynth — https://github.com/FluidSynth/fluidsynth ; release — https://github.com/FluidSynth/fluidsynth/releases/tag/v2.6.4 ; Licensing FAQ — https://www.fluidsynth.org/wiki/LicensingFAQ/ ; LGPL-2.1 — https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html
7. MuseScore_General licence — https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/MuseScore_General_License.md ; FluidR3_GM licence copy — https://github.com/pinkflames/fluid-soundfont/blob/main/LICENSE ; GeneralUser GS licence — https://raw.githubusercontent.com/mrbumpy409/GeneralUser-GS/main/documentation/LICENSE.txt ; Salamander Grand Piano — https://github.com/sfzinstruments/SalamanderGrandPiano ; FreePats acoustic grand piano (Upright Piano KW, YDP, Salamander) — https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html ; University of Iowa MIS — https://theremin.music.uiowa.edu/MIS.html
8. Basic Pitch — https://github.com/spotify/basic-pitch ; piano_transcription_inference — https://github.com/qiuqiangkong/piano_transcription_inference ; Zenodo weights — https://zenodo.org/records/4034264 ; Magenta — https://github.com/magenta/magenta ; oemer — https://github.com/BreezeWhite/oemer ; Audiveris — https://github.com/Audiveris/audiveris ; homr — https://github.com/liebharc/homr
9. MediaPipe — https://github.com/google-ai-edge/mediapipe ; OpenCV — https://github.com/opencv/opencv ; LiteRT — https://github.com/google-ai-edge/LiteRT ; ONNX Runtime — https://github.com/microsoft/onnxruntime ; OpenXR-SDK — https://github.com/KhronosGroup/OpenXR-SDK ; OpenXR-Docs COPYING — https://github.com/KhronosGroup/OpenXR-Docs/blob/main/COPYING.adoc
10. Local repository inspection: `/home/romaniax/OpenPianoVR` (LICENSE, project.godot, src/, docs/) — 2026-12-26.
