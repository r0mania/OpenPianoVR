# Licensing Research and Compatibility Analysis — OpenPianoVR

| Field | Value |
|---|---|
| Deliverable | Open-source licence overview, compatibility analysis and special-case guidance |
| Research / access date | **2026-12-26** |
| Project licence | **Apache License 2.0** (`/home/romaniax/OpenPianoVR/LICENSE`, verified locally: Apache-2.0 text, 202 lines, SHA-256 `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`) |
| Distribution targets | Android standalone VR (Meta Quest Store / Horizon Store; PICO Store; sideloading) and desktop dev builds; optional host-side tools |
| Status | Engineering/compliance assessment prepared by the Audio/DSP & Open Source Compliance role. **This is not legal advice.** Licence compatibility statements are assessments, not guarantees; obtain review by qualified counsel before store submission or commercial distribution. |

**Label key.** **Verified** = confirmed on 2026-12-26 in a primary or local source linked inline. **Unverified** = not found or not confirmed; treat as open risk. **Assessment** = engineering/compliance interpretation.

---

## 0. Executive summary

1. **Permissive core is safe:** Apache-2.0 code (Godot 4.8, OpenXR SDK, MediaPipe, OpenCV, LiteRT, Kotlin, Woodpecker CI, Godot Android library) and MIT code (TinySoundFont, ONNX Runtime, gdtoolkit, Godot OpenXR Vendors root, Godot Engine) can be combined with the Apache-2.0 project and redistributed in closed-source Android apps, provided notices/licence texts (and Apache `NOTICE` files where present) are preserved. **Assessment**.
2. **Two copyleft hazards in the optional/research stack:** **AGPL-3.0** (Audiveris, homr) must remain *host-side, optional, separate-process tools only* with no code linking into the app; any modifications offered as a network service trigger source-availability duties. **LGPL-2.1** (FluidSynth) is acceptable only with **dynamic linking, notices, licence text and source availability**; static linking into the app is not acceptable for our default distribution. **Assessment**.
3. **Godot OpenXR Vendors 5.2.1-stable is not a single-licence component:** the upstream repo is MIT, but the addon carries per-vendor licence files. Local copy: `meta/LICENSE-SDK` is a **proprietary Meta/Oculus SDK licence**, `meta/LICENSE-LOADER`, `pico/LICENSE`, `khronos/LICENSE`, `magicleap/LICENSE`, `androidxr/LICENSE` are **Apache-2.0**, and a `lynx` AAR is present **without any licence file**. Prebuilt vendor binaries/AARs are inside the addon. **Verified locally / upstream**.
4. **The Meta SDK licence is proprietary and restrictive** (limited, revocable, non-sublicensable; no modification/reverse engineering; no licence to redistribute the SDK except as incorporated in an approved app; no relicensing as open source; arbitration/governing-law terms). Shipping the Meta vendor path requires legal review of that agreement and store-specific terms. **Verified text / Assessment**.
5. **OpenXR licensing is layered:** OpenXR-SDK is Apache-2.0; OpenXR-Docs source/licence mix is CC-BY-4.0 for specification text, Apache-2.0 for tooling, and "Apache-2.0 OR MIT" for headers/registry/loader; published ratified specifications remain under Khronos' proprietary-style specification copyright licence (free to implement, no patent grant in that document). Implementing OpenXR is royalty-free; Khronos trademarks are not licensed for branding. **Verified**.
6. **Godot Engine is MIT**; shipping a Godot export requires making the MIT notice available (credits/licences screen, printed/accompanying file, or per Godot docs a link to `godotengine.org/license` in docs/credits) and separately addressing Godot's own third-party libraries (`Engine.get_license_info()`, `COPYRIGHT.txt`). **Verified**.
7. **Models, data and content are separate from code:** e.g. `piano_transcription_inference` code is MIT while its pretrained weights are CC-BY-4.0; SoundFonts/sample packs carry their own licences (MIT/CC-BY/CC0/custom/CC Sampling Plus/GPL variants); music scores and fonts are not covered by the app's software licences.
8. **Proprietary hardware adapters must be isolated** in their own folder/provider interface, excluded from default builds, individually documented in `DEPENDENCIES.md`/`LICENSE_AUDIT.md`/`THIRD_PARTY_NOTICES.md`, and gated by a licence review before packaging.

---

## 1. OSI-approved licence overview relevant to OpenPianoVR

| Licence (SPDX) | Category / key obligations | Compatible with Apache-2.0 project + closed Android app? | App-store distribution notes (**Assessment**) |
|---|---|---|---|
| **Apache-2.0** | Permissive; copyright + patent grant; retain notices/licence; state changes; include `NOTICE` if provided; no trademark grant | Yes — inbound/outbound same licence; can be combined with MIT/BSD/ISC and proprietary code | Safe for store; include `NOTICE`/licence in app licences screen or accompanying docs |
| **MIT** | Permissive; include copyright + permission notice; no endorsement implied | Yes | Safe; include licence text |
| **BSD-2-Clause / BSD-3-Clause** | Permissive; attribution + disclaimer; BSD-3 adds no-endorsement clause | Yes | Safe; include licence text; do not use names for promotion (BSD-3) |
| **ISC** | Permissive; equivalent to simplified BSD/MIT; retain copyright + permission | Yes | Safe; include licence text |
| **MPL-2.0** | Weak/file-level copyleft: modifications to MPL files must be released under MPL; source of MPL files available; can be combined with proprietary/Apache files in a larger work; patent grant | Yes, with file-level obligations (keep MPL files separate and comply) | Safe if MPL file obligations met; no MPL-licensed runtime component currently selected |
| **LGPL-2.1** (and LGPL-3.0) | Weak copyleft for libraries: allow use in proprietary work; must allow replacement/relinking (dynamic library), provide licence, notices, and library source (including modifications) | Yes **if dynamically linked and complied with**; **no** for static linking into the app without relinkable objects or whole-work LGPL | FluidSynth case (§3). Store OK if notices + source offer/availability are provided; static linking rejected for default distribution |
| **GPL-3.0** (also GPL-2.0) | Strong copyleft: distributing a combined work/derivative requires whole work under GPL; source availability; no additional restrictions | **No** for code linked or combined into the app (would compel GPL for the combined work). Separate independent host tools are fine (arm's-length use) | Cannot bundle GPL runtime libraries in the Apache-2.0/closed app. Tooling run as separate programs (Git, Forgejo) is OK |
| **AGPL-3.0** | Strong copyleft + network use: if modified and offered to users remotely, corresponding source must be offered; otherwise GPL-style source obligations on distribution | **No** for code linked/copied into the app. **Conditional** for optional host-side separate tools (Audiveris, homr) | Keep out of app package; optionally run on host/server; if modified & network-exposed, publish corresponding source under AGPL-3.0 |
| **PSF-2.0** | Permissive; retain PSF licence/copyright notice; summary of changes if derivative distributed | Yes | Python build-time tooling only; not in APK |
| **GPL-2.0-with-classpath-exception** | GPL-2.0 plus exception permitting linking with independent modules (JDK) | Yes for running/compiling; JDK is a build tool and not bundled in app | Not redistributed as part of APK; Godot recommends OpenJDK 17 |
| **CC0-1.0 / CC-BY-3.0 / CC-BY-4.0** (not OSI software licences; content licences) | Public-domain dedication / attribution (and link to licence; indicate changes) | Yes with attribution obligations for CC-BY | Asset/content only; include attribution in notices/licences screen |

**Apache-2.0 compatibility matrix (quick reference, Assessment):**

| Combined with | Result |
|---|---|
| MIT, BSD-2/3, ISC, PSF-2.0, CC0, CC-BY-3.0/4.0 (content) | Compatible; retain notices/attributions |
| Apache-2.0 | Compatible |
| MPL-2.0 | Compatible if MPL file-level obligations are honoured; no relicensing of MPL files |
| LGPL-2.1/3.0 library | Compatible with dynamic linking + LGPL compliance; static linking requires relinkable objects or LGPL for the combined work |
| GPL-2.0 | **Incompatible** with Apache-2.0 combined code (Apache-2.0 patent/notice terms conflict with GPL-2.0); avoid combining |
| GPL-3.0 / AGPL-3.0 | Apache-2.0 code can be incorporated into a GPLv3/AGPLv3 work (that work then is GPL/AGPL); for our app, linking GPL/AGPL code is de facto unacceptable because it would force the combined app under GPL/AGPL |
| Proprietary SDK (Meta) | Separate proprietary agreement governs the SDK; keep isolated, review its restrictions; must not contaminate open-source licensing claims |

> Source for licence texts: OSI licence pages (https://opensource.org/licenses/Apache-2.0, /MIT, /BSD-3-Clause, /ISC, /MPL-2.0, /LGPL-2.1, /GPL-3.0, /AGPL-3.0) and repository `LICENSE` files listed in §10. Compatibility conclusions are **engineering/compliance assessments**, not legal opinions.

---

## 2. Special cases: AGPL, LGPL, proprietary SDKs, OpenXR, Godot

### 2.1 AGPL-3.0 implications — Audiveris and homr

**Verified facts**
- **Audiveris** is licensed **AGPL-3.0** (GitHub licence, `LICENSE` in repo; latest release 5.11.0, 2026-07-11). It is a Java desktop OMR engine + editor (Windows/Linux/macOS installers).
- **homr** is **AGPL-3.0** (GitHub licence; ONNX-based OMR; no versioned release verified; active 2026-12-19). **oemer** is MIT (v0.1.8) and is not AGPL.

**Assessment / required handling**
- **Host-side optional tool only:** Audiveris/homr run on a developer/preparation machine or a separate server process; they are never linked, imported, embedded, or translated into app code, and no AGPL source files are copied into the Apache-2.0 repository.
- **Arm's-length invocation:** if integrated into a pipeline, invoke the unmodified tool as a separate executable/service (CLI/API over process boundary) and treat its output (MusicXML/OMR JSON) as data. Whether a particular pipeline is a derivative work is a legal question — keep the boundary clean, document it, and get counsel review if it becomes productised.
- **No linking:** do not write Java/Kotlin code that imports Audiveris classes unless that host-side component is itself distributed under AGPL-3.0 with complete corresponding source.
- **Distribution:** if a prebuilt Audiveris binary is redistributed with a desktop helper, include its AGPL-3.0 licence, copyright notices and a corresponding-source offer/URL for the exact build; unmodified upstream releases satisfy this by linking to the upstream source tag.
- **Network use:** if OpenPianoVR or a companion service modifies Audiveris/homr and exposes it over a network for users, the modified version's complete corresponding source must be offered to those users (AGPL-3.0 §13). Running an unmodified copy as a local CLI does not trigger that obligation, but distribution obligations still apply if the binary is passed on.
- **Contamination risk is low only if isolated:** add a CI check that no AGPL-licensed paths/modules are inside the Android/app export tree; record Audiveris/homr in `SOFTWARE_BILL_OF_MATERIALS.md` with scope `optional (host-side only)` and `bundled: no`.

### 2.2 LGPL implications — FluidSynth

**Verified facts**
- FluidSynth is **LGPL-2.1** (repo `LICENSE` is LGPL-2.1 text; v2.6.4 released 2026-12-13; Arch/other packaging label it LGPL-2.1-or-later). Official Android prebuilt (`fluidsynth-v2.6.4-android24.zip`) is a separate shared library (`libfluidsynth.so`) with additional shared dependencies and `libc++_shared.so` requirements.
- FluidSynth's own Licensing FAQ states that closed-source commercial use is possible with LGPL if (a) the end user can change/upgrade the FluidSynth part independently — "usually solved by shipping FluidSynth as a separate library (so/dll) file instead of linking the source code directly" — and (b) changes to FluidSynth are made available under LGPL. It also warns that building with GPL-licensed optional dependencies makes the resulting binaries GPL.
- FluidSynth's Android build guide warns that many dependencies are LGPL too and that **statically linking** LGPL dependencies into a proprietary closed-source app violates the LGPL.

**Assessment / required handling**
- **Allowed mode:** dynamic linking only — ship `libfluidsynth.so` (plus its LGPL/other open-source dependency `.so`s) as separate files in `jniLibs`, loaded at runtime; do not statically compile FluidSynth source into `libgodotopenxrvendors.so`, `libopvr_audio.so`, the Godot template, or any project GDExtension.
- **Static linking:** not acceptable for the default app. LGPL-2.1 §6 allows static linking only if the distributor provides the app in a form that lets the user relink it with a modified library (complete relinkable object files/source for the app, or the whole work under LGPL). That conflicts with closed-source distribution and adds heavy engineering burden. If a future platform forces static linking (e.g. iOS-style single binary), re-open the licence decision (replace with TinySoundFont, or obtain permission/relicense, or accept LGPL for the combined work).
- **Notice obligations when shipping:** (1) copy of LGPL-2.1; (2) prominent notice that FluidSynth is used and covered by LGPL-2.1; (3) copyright notice; (4) reference to where the licence/source can be obtained; (5) complete corresponding source for the exact FluidSynth build and any modifications plus build scripts (written offer valid ≥ 3 years or same-place source download); (6) do not prevent replacement/reverse engineering for debugging modifications.
- **Build flags:** confirm the Android build does not enable GPL-only optional dependencies (e.g. LADSPA/GPL components); record configure flags/versions for the source offer.
- **App store:** Google Play/Horizon/PICO do not prohibit LGPL libraries per se, but the store terms and the source-offer mechanism must be reviewed with counsel; provide the source archive/offer in-app and on the website.

### 2.3 Proprietary vendor SDKs and the Godot OpenXR Vendors plugin

**Verified from the locally staged addon copy** at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors` (from `/tmp/opencode/research/vendors/addon.zip`, SHA-256 `feeac18cae3274b007607ddd032bdf4aaf3f1f60cba13619b7d7e02019dee2f8`; upstream release `5.2.1-stable`, commit `20d6183c82a3133fec91a1b9b82df40562d5fd29`, 2026-12-08):

| Addon path | Local file / evidence | Licence / terms (**Verified**) |
|---|---|---|
| Addon root `LICENSE` | **Missing in the local addon copy**; upstream `LICENSE` at `5.2.1-stable` | **MIT** "Copyright (c) 2022-present Godot XR contributors (see CONTRIBUTORS.md)" — upstream raw file verified |
| `meta/LICENSE-SDK` | Exists (3 lines; SHA-256 `83c6e24324fb6ecf0f4ca430833f8cb059f06604a0a5d4aa6c252f97cf71c99a`) | **Proprietary**: "Copyright © Facebook Technologies, LLC and its affiliates. All rights reserved. Your use of this SDK or tool is subject to the Oculus SDK License Agreement, available at https://developer.oculus.com/licenses/oculussdk/" |
| `meta/LICENSE-LOADER` | Exists (203 lines; SHA-256 `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac`) | **Apache-2.0** (standard text) |
| `pico/LICENSE` | Exists (SHA-256 `8c6db340…6083dac`) | **Apache-2.0** |
| `khronos/LICENSE` | Exists (SHA-256 `8c6db340…6083dac`) | **Apache-2.0** |
| `magicleap/LICENSE` | Exists (SHA-256 `8c6db340…6083dac`) | **Apache-2.0** |
| `androidxr/LICENSE` | Exists (SHA-256 `8c6db340…6083dac`) | **Apache-2.0** |
| `lynx/` licence | **No Lynx licence file exists in the addon**, yet `.bin/android/{debug,release}/godotopenxr-lynx-{debug,release}.aar` exist | **Unverified** — no licence found; treat as unlicensed/unknown until clarified with upstream |
| `.bin/android/{debug,release}/*.aar` | 6 vendor AARs each for debug and release (androidxr, khronos, lynx, magicleap, meta, pico); each contains `classes.jar` (`org.godotengine.openxr.vendors.*`) and `jni/{arm64-v8a,x86_64}/libgodotopenxrvendors.so` (arm64-only for pico/lynx in release) | Binary licensing follows per-vendor terms above; **binary provenance not independently audited** |
| `plugin.gdextension` | Present | `compatibility_minimum = "4.6"`, `android_aar_plugin = true`; loads desktop + Android binaries from `.bin/` |

**Meta / Oculus SDK License Agreement** (fetched 2026-12-26; effective **2022-10-25**, now titled *Meta Platform Technologies SDK License Agreement*, formerly Oculus SDK License Agreement): key terms verified from the published text:
- Limited, royalty-free, non-exclusive, non-transferable, non-sublicensable, **revocable** copyright licence to use/reproduce the SDK solely to develop, test and distribute applications for MPT Approved Products.
- No modification or derivative works of the SDK (beyond sample code/authorised materials); no reverse engineering/decompilation; no interfering with Meta hardware/software features.
- No use/redistribution that would cause the SDK or Meta to become subject to an open-source licence; redistribution of sample source/materials only as part of the application with the specified copyright notice and any Licence/Notice file.
- Extensive data/privacy obligations (GDPR/CCPA/HIPAA-related clauses); indemnification by developer; disclaimers; liability capped at US$100 or amounts paid; California law and arbitration/governing-law provisions.
- Local `LICENSE-SDK` names "Facebook Technologies, LLC" while the online agreement now says "Meta Platform Technologies, LLC" (rebranded agreement, same URL redirect) — confirm current wording before submission.

**PICO / Khronos / Magic Leap / Android XR**: Apache-2.0 in the local addon. Apache-2.0 permits commercial redistribution in the app with licence text and any `NOTICE` file retained (no separate NOTICE files were found in the addon folders). The manifest comments describe the Khronos OpenXR loader manifest v1.0.34; the plugin changelog shows Meta and Lynx presets switched to the Khronos loader in 4.0.0 and PICO in 3.0.0 (`GodotOpenXRVendors_CHANGES.md`, local copy). The Meta preset's presence in Android builds therefore is governed by the plugin's code/binaries as well as the `meta/LICENSE-SDK` terms; keep the Meta licence notice with any build that includes Meta components.

**Assessment / required handling**
- Treat **Godot OpenXR Vendors** as **MIT (plugin code) + Apache-2.0 (PICO/Khronos/Magic Leap/Android XR/Meta loader components) + proprietary Meta SDK terms (Meta components)**; record all four in notices.
- Do **not** describe the whole addon as "MIT" in project docs. Upstream README says "Unless specified otherwise, sources … are licensed under MIT … some vendor-specific components are licensed under separate license terms, which are listed in their corresponding folders."
- **Before distribution:** legal review of Meta SDK agreement for the Quest Store build; confirm build does not pull in `lynx` AARs (or obtain licence clarification); keep a copy of the addon's `meta/LICENSE-SDK` and the online agreement snapshot in the release evidence folder; include Apache-2.0 notice and MIT text for all builds.
- **Optional proprietary hardware adapters rule:** Meta-specific/other vendor-specific integrations live under `addons/godotopenxrvendors/` (or a future `src/adapters/<vendor>/`) only, are selected per export preset (one vendor per preset), are excluded from default/desktop builds, carry their own licence file, and are listed with `introduces proprietary dependency? = yes` in `DEPENDENCIES.md` and in `LICENSE_AUDIT.md`. No proprietary vendor code is copied into core app modules or `src/core/`.

### 2.4 OpenXR specification and SDK licences — **Verified**

From `KhronosGroup/OpenXR-Docs/COPYING.adoc` and repository licences (fetched 2026-12-26):
- **Specification source files** (AsciiDoc, reference pages, supporting docs): **CC-BY-4.0**.
- **Header files, scripts, programs, XML tooling**: **Apache-2.0**.
- **Dual-licensed compatibility files** — main OpenXR headers (`openxr.h`, `openxr_platform.h`, `openxr_reflection.h`), `specification/registry/xr.xml`, loader source in `src/loader/` and some `src/common/` files: **"Apache-2.0 OR MIT"**.
- **Published ratified specifications on the Khronos registry** remain under the Khronos Specification Copyright License (proprietary-style; free to view/implement, no patent or trademark licence granted in that document); implementers do not need to be Khronos members/adopters to implement and ship OpenXR; Khronos word marks/logos are governed by trademark guidelines.
- **OpenXR-SDK** repository (`KhronosGroup/OpenXR-SDK`, latest release `release-1.1.65`, 2026-10-16): top-level `LICENSE` is **Apache-2.0**; generated loader files inherit the dual Apache-2.0 OR MIT terms per COPYING.
- **OpenPianoVR use:** we consume headers/loader indirectly (via Godot and the vendors plugin) and link/ ship under Apache-2.0/MIT terms; no Khronos trademarks are used as branding; no need to redistribute spec documents. Record OpenXR SDK/loader as Apache-2.0 (dual-licensed files Apache-2.0 OR MIT).

### 2.5 Godot Engine — MIT and export/attribution requirements — **Verified**

- **Licence:** MIT — "Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md). Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur." (`LICENSE.txt` at `4.8-stable`).
- **Export requirements** ([Godot 4.8 Complying with licenses](https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html)): MIT requires the copyright and permission notice be included in all copies or substantial portions; Godot docs list acceptable placements — credits screen, licences screen (e.g. "Third-party Licenses"), output log (`print()`), accompanying file on desktop, printed manual, or a link to `godotengine.org/license` in game docs/credits (the Godot maintainers accept the link as satisfying the terms). Recommended: in-app "Open Source Licences" screen containing the full MIT text; easily done at runtime via `Engine.get_license_text()`.
- **Engine third-party libraries are separate:** `Engine.get_license_info()` / `Engine.get_copyright_info()` enumerate them; Godot's `COPYRIGHT.txt` documents them; Godot docs suggest including that file (e.g. renamed `GODOT_COPYRIGHT.txt`) in the distribution. They are compatible but not covered by Godot's MIT licence.
- **Project code stays Apache-2.0**; exported games need not be MIT or under Godot's licence.
- **Godot Android library (`org.godotengine:godot:4.8.0.stable`, Maven Central verified; vendors 5.2.1 `config.gradle` pins 4.6.0.stable)** is part of Godot, MIT.

### 2.6 ML/CV runtimes and model weights

| Component | Code licence (**Verified**) | Model weights / data licence | Notes |
|---|---|---|---|
| **MediaPipe** (google-ai-edge/mediapipe, v1.5.0, 2026-12-18) | Apache-2.0 | **Separate per model card / model bundle** — not automatically Apache-2.0; each downloaded `.task`/`.tflite` must be verified | Keep models out of repo until verified |
| **ONNX Runtime** (microsoft/onnxruntime, v1.32.0, 2026-11-13) | MIT | n/a | Runtime only; compatible |
| **OpenCV** (opencv/opencv, 5.1.0, 2026-11-06; 4.x branch Apache-2.0 since 4.5.0) | Apache-2.0 | n/a | Include licence; no bundled 3rd-party SIFT patent issue on 4.x+ |
| **TensorFlow Lite → LiteRT** (google-ai-edge/LiteRT, v2.5.0, 2026-12-17) | Apache-2.0 | n/a | TFLite is the former name; treat LiteRT as successor; note vendor NPU SDK packages may have separate terms (not needed for CPU/XNNPACK) |
| **Basic Pitch** (v0.4.0) | Apache-2.0 | Repo ships model files; no separate weights licence found (**Unverified** as separate terms; assumed same repo licence pending confirmation) | README mentions "Apache License… or the GPL License" wording anomaly; actual `LICENSE` file is Apache-2.0 |
| **piano_transcription_inference** (0.0.6) | MIT | **CC-BY-4.0** (Zenodo 4034264, 172 MB `.pth`) | Attribution required if weights are used; host-side only recommended |
| **Magenta** (v2.1.4, archived 2026-01-06) | Apache-2.0 | Model checkpoints distributed separately by Google; terms not independently verified (**Unverified**) | Archived; avoid new use |
| **ByteDance piano_transcription** | README claims Apache-2.0 but **no LICENSE file** (**Unverified**) | n/a | Do not use until clarified |

**Rule (Assessment):** a permissive code licence does not automatically cover pretrained weights, model cards, datasets or generated indexes. Every model artefact added to the app must list its own source URL, SHA-256, licence and attribution in `DEPENDENCIES.md` / `SOFTWARE_BILL_OF_MATERIALS.md`.

### 2.7 SoundFonts, sample packs, music scores, fonts and other assets

- **SoundFonts and sample libraries** are creative works with their own terms; verified details are in `AUDIO_RESEARCH.md` §4 and `DEPENDENCIES.md`. Summary:
  - MIT: FluidR3_GM 3.1, MuseScore_General 0.2 → bundle with copyright + MIT text + acknowledgements.
  - CC-BY 3.0: Salamander Grand Piano V3, YDP Grand Piano → attribution, licence link, indicate changes; legal check on Salamander provenance/public-domain nuance.
  - CC0 1.0: Upright Piano KW → no obligations (courtesy credit).
  - Custom: GeneralUser GS License v2.0 (attribution + `LICENSE.txt`; author-acknowledged sample-provenance uncertainty → legal sign-off required for commercial shipping).
  - Permission statement only: University of Iowa MIS ("used for any projects, without restrictions") → archive snapshot, legal sign-off.
  - **Rejected for bundling:** Sonatina Symphonic Orchestra (retired CC Sampling Plus 1.0; non-commercial verbatim redistribution + uncertain legacy sample provenance); FreePats General MIDI (GPL-3.0-or-later with exception — copyleft; incomplete).
- **Music scores / MIDI files:** each score edition has its own copyright status (public domain, CC0, CC-BY, CC-BY-SA, publisher editions, IMSLP disclaimers, Mutopia, OpenScore, MuseScore user uploads). Do not ship any score or MIDI file without recording source, edition, licence and attribution; prefer CC0/public-domain/OpenScore-cleared content, and note that CC-BY-SA scores impose share-alike on adaptations. **Verified principle, per-score audit required.** MAESTRO dataset (benchmark only) terms must be checked before download (**Unverified**).
- **Fonts:** Godot default font and any additional font files each have their own licence (SIL OFL, Apache-2.0, etc.). The current repo has only project-created assets (`icon.svg`); no third-party fonts verified. Every added font needs its licence text in notices. **Verified** (no third-party fonts in repo at audit time).
- **Icons/sounds/3D assets:** same rule — record source, author, licence, attribution, SHA-256; avoid random web assets.

---

## 3. Tooling and platform licence notes (build-time / CI)

| Component | Licence (**Verified**) | Distribution impact |
|---|---|---|
| **Git 2.98.0** | GPL-2.0-only (COPYING: GPL v2 only) | Developer tool; not linked or distributed with app → no app impact |
| **Forgejo v17.0.5** (2026-12-23) | GPL-3.0-or-later (v9.0+; ≤ v8.0 MIT) | Self-hosted forge/CI; separate service → no app impact; if we modify & host, GPL source obligations apply to the Forgejo instance |
| **Forgejo Actions** | Part of Forgejo → GPL-3.0-or-later | CI only |
| **Woodpecker CI 3.21.0** (2026-11-25) | Apache-2.0 | CI server/agents; not bundled in app |
| **Python 3.15.3 / 3.14.11** | PSF-2.0 | Host tooling only |
| **gdtoolkit 4.8.0** (2026-12-13) | MIT | Host tooling only |
| **OpenJDK 17 (Eclipse Temurin)** | GPL-2.0-with-Classpath-exception (Adoptium FAQ) | Build tool (Godot recommends JDK 17); not bundled in APK; if redistributed with a desktop helper, ship GPLv2+CE notice/source offer |
| **Kotlin 2.5.0** (+ kotlin-stdlib) | Apache-2.0 | Compiler build-time; stdlib bundled in Android build → include Apache-2.0 notice |
| **Android SDK command-line tools / build-tools 36.1.0 / platform android-36 / NDK 29.0.14206865 / CMake 3.22.1** | **Android Software Development Kit License Agreement** (proprietary; limited licence to develop apps for compatible Android implementations) — not Apache-2.0; individual SDK components may carry their own OSS licences | Build-time only; do not redistribute SDK tools in app; accept SDK licences on build machines |
| **Gradle 8.x / Android Gradle Plugin 8.13.2** (versions pinned in vendors 5.2.1 `config.gradle`) | Not independently verified in this pass (typically Apache-2.0) | Build-time; pin & verify before CI use |
| **AndroidX Fragment 1.8.6 / Core Splashscreen 1.0.1** (pinned by vendors plugin) | Apache-2.0 (typical; not individually verified in this pass) | Transitive in Android build using vendors plugin → Apache-2.0 notice |

---

## 4. Licence review checklist for adding a new dependency — **Required process**

1. **Identify exactly what is being added:** code, binary, model weights, dataset, SoundFont, sample, font, score or icon — separately; list source URL, version/tag/commit, file name and SHA-256.
2. **Read the actual licence file** at the pinned version (not the README badge or GitHub sidebar only); record SPDX identifier or `LicenseRef-*`; note "or later" vs fixed version.
3. **Check for additional terms:** `NOTICE`, `COPYING`, `LEGAL`, `PATENTS`, `TRADEMARK`, model cards, dataset terms, sample provenance statements.
4. **Classify:** permissive (Apache/MIT/BSD/ISC/PSF), weak copyleft (MPL/LGPL), strong copyleft (GPL/AGPL), content licence (CC0/CC-BY/CC-BY-SA), proprietary (EULA/SDK terms), or unknown.
5. **Check compatibility** with Apache-2.0 project + closed Android app-store distribution using §1 matrix; flag GPL/AGPL/LGPL-static/proprietary for review; never merge unknown-licence assets.
6. **Confirm runtime location:** build-time only / host-side only / bundled in APK/AAB / downloaded at runtime; verify it does not enter the app through transitive dependencies.
7. **Define obligations:** attribution text, licence text copy, NOTICE reproduction, source offer/availability, relinking, state-changes statement, non-endorsement.
8. **Update artefacts in the same PR:** `docs/DEPENDENCIES.md`, `docs/SOFTWARE_BILL_OF_MATERIALS.md`, `docs/THIRD_PARTY_NOTICES.md`, `docs/LICENSE_AUDIT.md` (if new risk); add licence text under `licenses/` (proposed location).
9. **Record evidence:** commit/tag, checksum, URL, access date, reviewer; for binaries keep the downloaded archive hash.
10. **Legal escalation triggers:** AGPL/GPL, LGPL static linking, proprietary vendor agreements (Meta), custom content licences (GeneralUser GS), permission-statement assets (Iowa MIS), model weights without explicit licence, store-specific terms, or anything unclear → do not ship until resolved in writing.
11. **Release gate:** CI/licence audit confirms every bundled file maps to a reviewed record and every licence text/attribution is present in the app's licences screen; no AGPL/GPL code inside the app tree; no unlicensed vendor AARs (e.g. Lynx).
12. **Re-review on upgrade:** a version bump is a new licence review; check licence changes, new NOTICE files, new transitive dependencies and new model weights.

---

## 5. Optional proprietary hardware adapters — isolation rule (**Required**)

- Vendor-specific proprietary adapters (e.g. Meta SDK components, future vendor NPU SDKs) live in isolated directories with their own `LICENSE*` files and an explicit adapter manifest (vendor, component, version, licence type, source, hash).
- Core modules (`src/core/**`) must not import vendor-specific names/types directly; they depend only on neutral interfaces. Vendor adapters implement those interfaces behind compile-time/build-flag selection.
- Default/desktop builds and non-target vendor presets must exclude proprietary adapters. Build only one proprietary vendor preset per store artefact (e.g. Meta vs PICO), and document which vendor terms apply to each shipped artefact.
- No proprietary SDK code is copied into Apache-2.0-licensed files; keep licence boundaries clear to avoid misrepresentation and to keep the open-source core reusable.
- Every proprietary adapter requires an entry with **"introduces proprietary dependency? = yes"** in `DEPENDENCIES.md` and an audit line in `LICENSE_AUDIT.md`, plus a terms summary in `THIRD_PARTY_NOTICES.md` (notice text/URL, not necessarily full proprietary EULA unless required).
- Remove or gate adapters behind flags if licence review fails; never bundle unknown-licence binaries (currently: `lynx` AARs must be excluded until clarified).

---

## 6. Store-distribution considerations (**Assessment, not legal advice**)

| Topic | Consideration |
|---|---|
| Licence texts | Provide in-app "Open Source Licences" screen (Godot's `Engine.get_license_text()`, `Engine.get_license_info()`, plus project `THIRD_PARTY_NOTICES.md` content) and a web page at a stable URL |
| LGPL source offer | If FluidSynth ships: source archive/offer for exact build + dependencies; notice in-app; verify store terms allow dynamic libraries and source-offer mechanism |
| AGPL tools | Never included in app; host-side only; if hosted as modified network service, publish corresponding source |
| Meta SDK | Quest build must comply with Meta Platform Technologies SDK License Agreement + Horizon Store developer terms; do not claim endorsement; include required copyright notice; review arbitration/privacy clauses with counsel |
| PICO / Android XR / Khronos | Apache-2.0 notices and licence text; keep vendor manifests/permissions minimal |
| Content | SoundFonts/samples/scores/fonts each with attribution in notices; no unverified content in store packages |
| Model weights | Separate licence records; CC-BY-4.0 (piano_transcription weights) attribution if ever shipped; verify any MediaPipe/Basic Pitch model artefacts |
| Privacy / RECORD_AUDIO | Play/Store data-safety declarations must disclose microphone use if audio recognition is enabled; request permission at first use with rationale |

---

## 7. Open risks and unverified items

| # | Item | Status |
|---|---|---|
| L1 | Exact SPDX of FluidSynth ("LGPL-2.1-only" vs "LGPL-2.1-or-later"): repo `LICENSE` shows LGPL-2.1 text; Arch labels LGPL-2.1-or-later; source headers should be checked | Partially verified — confirm from headers and document |
| L2 | Which vendor binaries are actually linked into each 5.2.1 AAR and whether Meta proprietary code remains when the Meta preset uses the Khronos loader (per changelog 4.0.0) | **Unverified** — needs binary/source audit by counsel + engineering |
| L3 | Licence of `lynx` AARs (no LICENSE file in addon) | **Unverified** — exclude until resolved with upstream |
| L4 | ByteDance `piano_transcription` code licence (README only) | **Unverified** — exclude |
| L5 | Separate model-weight terms for Basic Pitch / Magenta / MediaPipe models | **Unverified** — verify per artefact |
| L6 | Salamander Grand Piano 2022 public-domain announcement vs repo CC-BY 3.0 | **Unverified** — treat as CC-BY 3.0; legal review |
| L7 | GeneralUser GS provenance uncertainty; University of Iowa MIS permission statement | **Verified text; legal sign-off pending** |
| L8 | Gradle/AGP/AndroidX transitive licences; FluidSynth Android prebuilt dependency licences | **Unverified** — audit when pinned |
| L9 | Store-specific terms for LGPL dynamic libraries and source-offer (Google Play, Horizon Store, PICO Store) | **Unverified** — legal review before submission |
| L10 | MAESTRO dataset licence (benchmark use only) | **Unverified** |

---

## 8. Sources (accessed 2026-12-26)

1. Local addon staging copy `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/` and archive `/tmp/opencode/research/vendors/addon.zip` (SHA-256 `feeac18c…dee2f8`): `meta/LICENSE-SDK`, `meta/LICENSE-LOADER`, `pico/LICENSE`, `khronos/LICENSE`, `magicleap/LICENSE`, `androidxr/LICENSE`, `plugin.gdextension`, `GodotOpenXRVendors_CHANGES.md`, `.bin/**`.
2. Godot OpenXR Vendors 5.2.1-stable upstream — https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable ; `LICENSE` — https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/LICENSE ; release — https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable ; `config.gradle` — https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/config.gradle
3. Meta Platform Technologies SDK License Agreement (formerly Oculus SDK License Agreement), effective 2022-10-25 — https://developer.oculus.com/licenses/oculussdk/ (redirects to https://developers.meta.com/vr/licenses/oculussdk/)
4. Khronos OpenXR-Docs `COPYING.adoc` — https://github.com/KhronosGroup/OpenXR-Docs/blob/main/COPYING.adoc ; OpenXR-Docs repository — https://github.com/KhronosGroup/OpenXR-Docs
5. Khronos OpenXR-SDK `LICENSE` — https://raw.githubusercontent.com/KhronosGroup/OpenXR-SDK/main/LICENSE ; repository/release — https://github.com/KhronosGroup/OpenXR-SDK/releases/tag/release-1.1.65
6. Khronos OpenXR standardization FAQ / IP framework — https://www.khronos.org/openxr/openxr-standardization-process-faq ; https://www.khronos.org/members/ip-framework
7. Godot 4.8 Complying with licenses — https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html ; Godot `LICENSE.txt` (4.8-stable) — https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt
8. Godot 4.8 Exporting for Android — https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html
9. Audiveris — https://github.com/Audiveris/audiveris (AGPL-3.0; release 5.11.0); homr — https://github.com/liebharc/homr (AGPL-3.0); oemer — https://github.com/BreezeWhite/oemer (MIT)
10. FluidSynth — https://github.com/FluidSynth/fluidsynth (LGPL-2.1; v2.6.4) ; Licensing FAQ — https://www.fluidsynth.org/wiki/LicensingFAQ/ ; BuildingForAndroid — https://github.com/FluidSynth/fluidsynth/blob/master/doc/wiki/BuildingForAndroid.md ; prebuilt libs wiki — https://www.fluidsynth.org/wiki/Using-prebuilt-libraries-on-Android/
11. MediaPipe — https://github.com/google-ai-edge/mediapipe (Apache-2.0, v1.5.0); ONNX Runtime — https://github.com/microsoft/onnxruntime (MIT, v1.32.0); OpenCV — https://github.com/opencv/opencv (Apache-2.0, 5.1.0); LiteRT — https://github.com/google-ai-edge/LiteRT (Apache-2.0, v2.5.0)
12. Basic Pitch — https://github.com/spotify/basic-pitch (Apache-2.0, v0.4.0); piano_transcription_inference — https://github.com/qiuqiangkong/piano_transcription_inference (MIT, 0.0.6); weights — https://zenodo.org/records/4034264 (CC-BY-4.0); Magenta — https://github.com/magenta/magenta (Apache-2.0, v2.1.4, archived); ByteDance piano_transcription — https://github.com/bytedance/piano_transcription (no LICENSE file verified)
13. Android Studio Terms and Conditions (Android SDK License Agreement) — https://developer.android.com/studio/terms
14. Adoptium FAQ (Temurin licence: GPLv2 with Classpath Exception) — https://adoptium.net/docs/faq/
15. Python licence — https://docs.python.org/3/license.html ; PyPI metadata for gdtoolkit/oemer/piano_transcription_inference/basic-pitch — https://pypi.org/pypi/<package>/json
16. Git licence (`COPYING`) — https://raw.githubusercontent.com/git/git/master/COPYING ; git-scm install page (2.98.0) — https://git-scm.com/install/
17. Forgejo licence/FAQ/releases — https://forgejo.org/faq , https://forgejo.org/releases/17.x ; Woodpecker CI — https://github.com/woodpecker-ci/woodpecker/releases/tag/v3.21.0 , https://raw.githubusercontent.com/woodpecker-ci/woodpecker/main/LICENSE (Apache-2.0); Kotlin — https://github.com/JetBrains/kotlin/releases/tag/v2.5.0 , https://raw.githubusercontent.com/JetBrains/kotlin/v2.5.0/license/LICENSE.txt (Apache-2.0)
18. SoundFont/sample licences as listed in `AUDIO_RESEARCH.md` §11 (FluidR3_GM, GeneralUser GS, MuseScore_General, Salamander Grand Piano, FreePats, Sonatina Symphonic Orchestra, University of Iowa MIS)
19. OSI licence pages — https://opensource.org/licenses/Apache-2.0 , https://opensource.org/licenses/MIT , https://opensource.org/licenses/BSD-3-Clause , https://opensource.org/licenses/ISC , https://opensource.org/licenses/MPL-2.0 , https://opensource.org/licenses/LGPL-2.1 , https://opensource.org/licenses/GPL-3.0 , https://opensource.org/licenses/AGPL-3.0
20. Local repository files: `/home/romaniax/OpenPianoVR/LICENSE` (Apache-2.0), `project.godot` (Godot 4.8, Mobile renderer, OpenXR enabled), no `addons/` directory in repo at audit time.
