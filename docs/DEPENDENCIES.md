# Dependencies Register — OpenPianoVR

| Field | Value |
|---|---|
| Deliverable | Verified dependency register (licence, redistribution, commercial use, runtime, mandatory/optional, proprietary flag, status) |
| Access date | **2026-12-26** |
| Baseline | Godot **4.8-stable** (2026-12-10), Godot OpenXR Vendors **5.2.1-stable** (2026-12-08) |
| Project licence | Apache-2.0 (`LICENSE`) |
| Status | Engineering/compliance assessment only — **not legal advice**; obtain legal review before distribution |
| Companion documents | `AUDIO_RESEARCH.md`, `LICENSING_RESEARCH.md`, `LICENSE_AUDIT.md`, `THIRD_PARTY_NOTICES.md`, `SOFTWARE_BILL_OF_MATERIALS.md` |

## Legend and verification policy

- **Verified** = version/licence confirmed on 2026-12-26 in the upstream repository/release page, package index or local staging copy (URLs in the row or in `LICENSING_RESEARCH.md` §8). **Unverified** / **Not verified** = not confirmed; treat as a risk.
- **Redistribution** = whether the component may be redistributed inside an Apache-2.0 app distributed through Android app stores (engineering/compliance assessment; conditions in parentheses).
- **Commercial use** = whether commercial use is permitted by the licence (Yes / Yes, with conditions / No / Unverified).
- **Runtime requirement**: `app` = ships in the built application; `app (optional)` = only when feature enabled; `build` = needed to produce the export; `dev/CI` = developer tooling only; `host/offline` = outside the app, not shipped.
- **Mandatory?** = `Mandatory` for every build of the stated type; `Optional` = feature/route dependent; `Research only`; `Rejected`; `Not adopted`.
- **Proprietary?** = introduces a proprietary/non-open-source licence dependency.
- **Latest verified version** = latest stable release confirmed by 2026-12-26. Where the repo has no release tags this is stated explicitly.

---

## 1. Engine, XR and Android runtime

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **Godot Engine** | https://github.com/godotengine/godot | **4.8-stable** (2026-12-10) | **MIT** | Yes (include MIT notice + engine third-party copyright info) | Yes | app (export template) | **Mandatory** | No | Baseline engine; project.godot targets 4.8 Mobile renderer with OpenXR enabled. Export templates are downloaded per project, not committed. See `LICENSE_AUDIT.md` |
| **Godot OpenXR Vendors plugin** | https://github.com/GodotVR/godot_openxr_vendors (`5.2.1-stable`, commit `20d6183c82a3133fec91a1b9b82df40562d5fd29`) | **5.2.1-stable** (2026-12-08) | **Mixed:** repo root **MIT**; `meta/LICENSE-LOADER`, `pico/LICENSE`, `khronos/LICENSE`, `magicleap/LICENSE`, `androidxr/LICENSE` = **Apache-2.0**; `meta/LICENSE-SDK` = **proprietary Meta/Oculus SDK licence**; `lynx` = **no licence file found** | MIT/Apache parts: Yes (notices); Meta components: only per Meta SDK agreement + store terms; **Lynx AARs: No until licence clarified**; ship root MIT `LICENSE` (absent from staged addon copy) | MIT/Apache parts: Yes; Meta components: conditional on agreement | app (XR targets) | **Mandatory for the planned Quest/PICO vendor presets and vendor extensions** (plugin 5.2.1 requires Godot ≥ 4.6); not required if core OpenXR-only builds were used instead | **Yes — Meta components** | Staged at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors` (from `addon.zip`, SHA-256 `feeac18cae3274b007607ddd032bdf4aaf3f1f60cba13619b7d7e02019dee2f8`); **not yet vendored into repo**. Verify per-vendor binary contents and licence before export; exclude Lynx; legal review for Meta (see `LICENSE_AUDIT.md`) |
| **Godot Android plugin library** (`org.godotengine:godot`) | Maven Central https://repo1.maven.org/maven2/org/godotengine/godot/ ; https://github.com/godotengine/godot | **4.8.0.stable** (Maven metadata latest); OpenXR Vendors 5.2.1 `config.gradle` pins `4.6.0.stable` | **MIT** | Yes (notice) | Yes | build + app (Android Gradle export) | Mandatory for Android Gradle/custom builds | No | Vendors plugin is compiled against 4.6.0.stable; verify compatibility when combining with 4.8 project exports |
| **OpenXR Loader / SDK** (Khronos) | https://github.com/KhronosGroup/OpenXR-SDK ; https://github.com/KhronosGroup/OpenXR-Docs | **release-1.1.65** (2026-10-16); OpenXR Vendors 5.2.0 changelog: "Update OpenXR to version 1.1.63"; Android manifest comments: Khronos OpenXR loader manifest v1.0.34 | **Apache-2.0** (SDK `LICENSE`); headers/xr.xml/loader dual **Apache-2.0 OR MIT**; spec source **CC-BY-4.0**; published ratified spec under Khronos Specification Copyright License | Yes (notices; no Khronos trademark use) | Yes | app (loader ships via Godot/AAR/vendor runtime; not directly vendored by us) | Mandatory for XR | No | Implementing OpenXR is royalty-free; see `LICENSING_RESEARCH.md` §2.4 |
| **AndroidX Fragment / Core Splashscreen** | AndroidX (pinned in OpenXR Vendors `config.gradle`) | **1.8.6 / 1.0.1** (as pinned by vendors 5.2.1) | Apache-2.0 (typical; **not individually verified** in this pass) | Yes (notice) | Yes | app (transitive, only with vendors plugin Android build) | Optional (transitive) | No | Verify licences via Gradle dependency report when build is pinned |
| **Kotlin stdlib** | https://github.com/JetBrains/kotlin | **2.5.0** (2026-12-02); OpenXR Vendors 5.2.1 pins Kotlin **2.1.21** | **Apache-2.0** | Yes (notice) | Yes | build + app (stdlib in Android plugin builds) | Optional (only if building vendors plugin/Kotlin Android code) | No | Compiler is build-time; stdlib is runtime |

---

## 2. Audio / DSP (see `AUDIO_RESEARCH.md`)

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **FluidSynth** | https://github.com/FluidSynth/fluidsynth | **v2.6.4** (2026-12-13; Android prebuilt `fluidsynth-v2.6.4-android24.zip`) | **LGPL-2.1** (repo `LICENSE` = LGPL-2.1 text; packaging commonly LGPL-2.1-or-later — verify source headers) | **Yes only dynamically linked** (`libfluidsynth.so` + deps) with LGPL text, notices, source availability/offer; **No for static linking** in default closed distribution | Yes, with LGPL compliance | app (optional high-fidelity SF2/SF3 backend; desktop first) | Optional | No (copyleft library) | Not bundled yet. Official Android prebuilt API 24+, 16 KB aligned, `c++_shared`; package all dependency `.so`s. Confirm no GPL-only optional deps enabled. See `LICENSING_RESEARCH.md` §2.2 |
| **TinySoundFont** | https://github.com/schellingb/TinySoundFont | **No tagged releases**; latest push 2026-11-16 (pin commit) | **MIT** (single-header `tsf.h`) | Yes (include copyright + MIT notice) | Yes | app (recommended SF2 synth via GDExtension; no audio I/O) | Optional — **recommended primary SF2 renderer** | No | Not bundled yet. Small C/C++ header; SF2 only; Android build via GDExtension **Unverified** (compile spike needed). Upstream "No LLM/AI" contribution policy → vendor a pinned copy upstream only by hand |
| **Godot audio classes** (`AudioStreamGenerator`, `AudioStreamWAV`, `AudioStreamPolyphonic`, `AudioStreamSynchronized`, `AudioStreamInteractive`, `AudioStreamPlaybackPolyphonic`) | https://docs.godotengine.org/en/4.8/classes/class_audiostream.html | **4.8** (in engine) | **MIT** (Godot) | Yes (covered by Godot notice) | Yes | app | Mandatory (engine) / used by sampler & generator paths | No | Verified APIs and limits: polyphony default 32, synchronized max 32 streams, generator default buffer 0.5 s, WAV formats PCM 8/16, IMA ADPCM, QOA |
| **Karplus-Strong / physical-modelling fallback** | In-project (to be written if needed) | n/a | MIT (project) | Yes | Yes | app (fallback only) | Fallback | No | Proposed via `AudioStreamGenerator` or offline pre-render; not implemented |

---

## 3. ML / computer vision / audio transcription

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **MediaPipe** | https://github.com/google-ai-edge/mediapipe | **v1.5.0** (2026-12-18) | **Apache-2.0** | Yes (notice) | Yes | app (optional: hand/vision pipelines) | Optional | No | Not bundled yet. Model bundles (`.task`/`.tflite`) must be verified separately |
| **OpenCV** | https://github.com/opencv/opencv | **5.1.0** (2026-11-06) | **Apache-2.0** | Yes (notice) | Yes | app (optional CV) | Optional | No | Not bundled yet |
| **ONNX Runtime** | https://github.com/microsoft/onnxruntime | **v1.32.0** (2026-11-13) | **MIT** | Yes (notice) | Yes | app (optional model inference) | Optional | No | Not bundled yet; leading candidate runtime for on-device Basic Pitch ONNX (Unverified performance) |
| **LiteRT (TensorFlow Lite successor)** | https://github.com/google-ai-edge/LiteRT | **v2.5.0** (2026-12-17) | **Apache-2.0** | Yes (notice) | Yes | app (optional model inference) | Optional | No | Not bundled yet; TFLite-style `.tflite` models; vendor NPU SDK sub-packages may have separate terms |
| **TensorFlow Lite (legacy name)** | superseded by LiteRT | — | Apache-2.0 | — | — | — | Use LiteRT | No | Tracked as same lineage |
| **Basic Pitch** | https://github.com/spotify/basic-pitch | **v0.4.0** (2024-08-16; PyPI 0.4.0) | **Apache-2.0** | Yes (notice) | Yes | host/offline or app (optional on-device transcription) | Optional | No | Best real-time candidate; 22.05 kHz mono; exports TF/CoreML/TFLite/ONNX. Separate licence for model weights **Unverified** (repo file licence Apache-2.0); mobile latency **Unverified** |
| **piano_transcription_inference** (Kong et al. 2021) | https://github.com/qiuqiangkong/piano_transcription_inference | **0.0.6** (PyPI, 2025-01-26) | **MIT** (code) | Yes (notice) | Yes | host/offline only | Optional | No | Not suitable in-app (PyTorch). Pretrained weights **CC-BY-4.0** via Zenodo 4034264 — attribution required |
| **Kong et al. pretrained model** | https://zenodo.org/records/4034264 | v1 (2020-09-17), 172 MB `.pth` | **CC-BY-4.0** | Yes (attribution) | Yes | host/offline | Optional | No | See above |
| **Magenta / Onsets and Frames** | https://github.com/magenta/magenta | **v2.1.4** (2022-08-01); archived 2026-01-06 | **Apache-2.0** | Yes (notice) | Yes | host/offline | Not adopted (reference only) | No | Archived; checkpoints distributed separately (terms **Unverified**) |
| **ByteDance `piano_transcription`** | https://github.com/bytedance/piano_transcription | No releases; archived 2025-12-08 | **Unverified** — README says "Apache 2.0", **no LICENSE file at repo root** | **No** until clarified | Unverified | host/offline | **Not adopted** | No | Excluded from dependency set; optional replacement is `piano_transcription_inference` |

---

## 4. OMR / host-side research tools

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **Audiveris** | https://github.com/Audiveris/audiveris | **5.11.0** (2026-07-11) | **AGPL-3.0** | **No** in app; host-side separate tool only (AGPL source obligations if redistributed/modified & network-exposed) | Yes under AGPL terms (host-side) | host/offline | Optional | No (copyleft) | Never link/copy into app; source offer if redistributed; see `LICENSING_RESEARCH.md` §2.1 |
| **oemer** | https://github.com/BreezeWhite/oemer | **v0.1.8** (2024-11-16; PyPI 0.1.8) | **MIT** | Yes if ever bundled (host-only recommended) | Yes | host/offline | Optional (research) | No | Low activity (last push 2025-04-18) |
| **homr** | https://github.com/liebharc/homr | **No versioned release verified** (tag `onnx_checkpoints`, 2025-08-18; active 2026-12-19) | **AGPL-3.0** | **No** in app; host-side only, AGPL obligations | Yes under AGPL terms (host-side) | host/offline | Optional (research) | No (copyleft) | Same isolation rules as Audiveris |

---

## 5. Build toolchain, developer tools and CI

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **Android SDK command-line tools** | https://developer.android.com/tools ; https://developer.android.com/tools/releases/cmdline-tools | `cmdline-tools/latest` per Godot 4.8 docs | **Android SDK License Agreement (proprietary)** | No (build machine only) | Yes (to develop apps) | build | **Mandatory for Android export** | **Yes (proprietary SDK terms)** | Not Apache-2.0; accept terms on build hosts; do not redistribute tools |
| **Android SDK Build-Tools / Platform** | Android SDK repository | **build-tools 36.1.0**, **platforms/android-36** (per Godot 4.8 docs) | Same SDK terms + component OSS licences | No | Yes | build | Mandatory for Android export | Yes (terms) | Individual component licences not audited |
| **Android NDK** | Android SDK repository | **29.0.14206865** (per Godot 4.8 docs; OpenXR Vendors `config.gradle` ndkVersion) | Same SDK terms + component OSS licences | No | Yes | build (custom GDExtension/native plugin builds) | Mandatory for native plugin/GDExtension builds | Yes (terms) | Required if building TinySoundFont/Oboe extensions |
| **CMake (Android SDK)** | Android SDK repository | **3.22.1** (per Godot 4.8 docs) | Android SDK terms / upstream BSD-3-Clause (CMake) — **combined not individually verified** | No | Yes | build | Mandatory for native builds | Partly | Pin version |
| **OpenJDK 17 (Eclipse Temurin)** | https://adoptium.net/ | **OpenJDK 17 LTS** (Godot 4.8 recommends JDK 17) | **GPL-2.0-with-Classpath-exception** | Build tool; if redistributed, include GPL notice + source offer | Yes | build | Mandatory for Android Gradle builds | No | Adoptium FAQ confirms GPLv2+CE |
| **Android Gradle Plugin / Gradle** | OpenXR Vendors `config.gradle` pins AGP **8.13.2** | AGP 8.13.2 (wrapper version pinned in repo — **not verified here**) | **Not verified** (typically Apache-2.0) | Build tool only | Unverified pending | build | Optional (only with Gradle/vendors builds) | Not verified | Audit when CI is pinned |
| **Python** | https://www.python.org/ ; https://github.com/python/cpython | **3.15.3** (2026-12-08); also 3.14.11 | **PSF-2.0** | Yes if redistributed (not in app) | Yes | host/build tooling | Optional | No | ML/OMR/scripts host tooling |
| **gdtoolkit** | https://github.com/Scony/godot-gdscript-toolkit | **4.8.0** (2026-12-13; PyPI 4.8.0) | **MIT** | Yes (if ever bundled; host tool) | Yes | dev/CI | Optional | No | GDScript formatter/linter |
| **Git** | https://git-scm.com/ ; https://github.com/git/git | **2.98.0** | **GPL-2.0-only** (COPYING) | No (dev tool, not bundled) | Yes | dev/CI | Mandatory for development | No | Developer tool only |
| **Forgejo** (+ Forgejo Actions) | https://codeberg.org/forgejo/forgejo ; https://forgejo.org/ | **17.0.5** (2026-12-23; per Codeberg release-notes commit and version tracker — official releases page returned HTTP 403 during research) | **GPL-3.0-or-later** (v9.0+; v≤8.0 MIT) | No (self-hosted service, not in app) | Yes | dev/CI (optional hosting) | Optional | No | If modified and hosted, GPL source obligations apply to the service |
| **Woodpecker CI** | https://github.com/woodpecker-ci/woodpecker | **3.21.0** (2026-11-25) | **Apache-2.0** | No (CI service) | Yes | dev/CI | Optional | No | Alternative CI |
| **Syft / Trivy / cdxgen** (future SBOM generators) | n/a | **Not evaluated** | Not verified | n/a | n/a | dev/CI | Optional (proposed) | Not verified | To be evaluated when SBOM automation is added |

---

## 6. Content assets: SoundFonts, sample packs, datasets (see `AUDIO_RESEARCH.md` §4)

> **Rule:** never ship a SoundFont or sample pack without verified redistribution terms, exact file hash, licence text and attribution record. All rows below are **Not bundled yet**.

| Name | Repository / source | Version (verified 2026-12-26) | Licence | Redistribution in app | Commercial use | Runtime requirement | Mandatory? | Proprietary? | Notes / status |
|---|---|---|---|---|---|---|---|---|---|
| **MuseScore_General** | https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/ | **0.2** (2020-05-13); SF3 35.9 MB / SF2 208 MB | **MIT** + acknowledgement obligations | Yes (include MIT text + full acknowledgements) | Yes | app (virtual piano / GM) | Optional — recommended SF2/SF3 bank | No | Derived from FluidR3 (MIT)/FluidR3Mono (MIT); SF3 needs FluidSynth (TinySoundFont SF3 support Unverified) |
| **FluidR3_GM** | Debian `fluid-soundfont` 3.1; licence copy https://github.com/pinkflames/fluid-soundfont/blob/main/LICENSE | **3.1** (~148 MB SF2) | **MIT** (Frank Wen, 2000–2002, 2008) | Yes (copyright + MIT notice) | Yes | app (virtual piano / GM) | Optional — recommended | No | Large; consider subset/streaming |
| **GeneralUser GS** | https://github.com/mrbumpy409/GeneralUser-GS | **2.0.3** (32 MB SF2) | **GeneralUser GS License v2.0** (custom) | Yes with attribution + unmodified `LICENSE.txt` | Yes per licence text, **but author flags sample provenance uncertainty** | app (virtual piano / GM) | Optional — **legal sign-off required** | No | Author: "This uncertainty may concern you if you intend to use GeneralUser GS in a commercial software product" |
| **Salamander Grand Piano V3** | https://github.com/sfzinstruments/SalamanderGrandPiano ; https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html | **V3** (2020-06-02); SF2 ~296 MiB; 44.1k/16-bit pack ~394 MiB | **CC-BY 3.0** | Yes (attribution, licence link, indicate changes) | Yes | app (physical piano samples) | Optional — recommended physical piano source | No | Author's 2022 public-domain announcement not reflected in repo licence → treat as CC-BY 3.0; legal review advised |
| **YDP Grand Piano** | https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html | **2016-08-04** (SF2 36 MiB) | **CC-BY 3.0** | Yes (attribution) | Yes | app (physical piano) | Optional | No | Samples from OLPC library (Zenph Studios/Dr. Mikhail Krishtal) |
| **Upright Piano KW** | https://freepats.zenvoid.org/Piano/acoustic-grand-piano.html | **2022-02-21** (SF2 27 MiB; small 5.8 MiB) | **CC0 1.0** | Yes (no obligations) | Yes | app (physical piano) | Optional — lowest-risk physical piano | No | 2 velocity layers; loops on bass notes |
| **FreePats General MIDI set** | https://freepats.zenvoid.org/SoundSets/general-midi.html | **2022-10-26** (SF2 227 MiB; incomplete: 45 melodic + 43 percussion) | **GPL-3.0-or-later with special exception** | **No** for default bundling (copyleft; exception text must be reviewed) | Conditional on GPL/exception | app (would be) | Rejected for bundling | No | Incomplete set |
| **Sonatina Symphonic Orchestra** | https://github.com/peastman/sso | SSO 4.0 (1.39 GB) | **CC Sampling Plus 1.0** (retired) | **No** for whole-pack redistribution in commercial app (non-commercial verbatim copies only) | Sampling/transformation allowed; verbatim whole-work copies non-commercial only; advertising excluded | app (would be) | **Rejected** | No | Uncertain provenance of legacy sources documented by author |
| **University of Iowa MIS** | https://theremin.music.uiowa.edu/MIS.html | Ongoing sets (pre/post-2012) | **No SPDX licence** — website permission statement ("used for any projects, without restrictions") | Conditional — permission statement supports use; legal sign-off + snapshot needed | Yes per statement | app (would be) | Optional — **pending legal sign-off** | No | Archive page snapshot + pack hash with distribution records |
| **MAESTRO dataset** (benchmark only) | https://magenta.tensorflow.org/datasets/maestro | v2.0.0 / v3.0.0 (as cited by transcription papers) | **Unverified** in this pass | No (benchmark use; not shipped) | Unverified | host/offline | Research only | Not verified | Read dataset licence before download/use |

---

## 7. Items explicitly marked uncertain

| Item | Uncertainty | Handling |
|---|---|---|
| Godot OpenXR Vendors `lynx` AAR | No licence file in addon copy; AARs present in `.bin/android/` | Exclude from builds; request licence clarification from upstream; record in `LICENSE_AUDIT.md` |
| Godot OpenXR Vendors Meta components | Proprietary SDK agreement; exact binary composition of Meta AAR not audited; Meta preset reportedly uses Khronos loader since plugin 4.0.0 | Legal review of Meta SDK agreement; binary/source audit; keep vendor-isolated |
| FluidSynth "only" vs "or later" | Repo `LICENSE` shows LGPL-2.1 text; packaging labels `LGPL-2.1-or-later`; source headers not inspected | Confirm from headers; record in SBOM |
| FluidSynth Android prebuilt dependencies | `libfluidsynth.so` needs other `.so`s + `libc++_shared.so`; their exact versions/licences not inventoried | Inventory when/if adopted |
| ByteDance `piano_transcription` | README claims Apache-2.0; no LICENSE file | Excluded |
| Basic Pitch / Magenta / MediaPipe model weights | Separate model terms not verified | Verify model card/bundle licence per artefact before shipping |
| AndroidX Fragment/Splashscreen, AGP/Gradle | Licences assumed Apache-2.0/typical but not individually verified | Verify via Gradle dependency report when build pinned |
| Android SDK component sub-licences | SDK terms proprietary overall; individual components not audited | Build-time only; no redistribution |
| Salamander Grand Piano public-domain announcement | Not reflected in repo licence | Treat as CC-BY 3.0; legal review |
| GeneralUser GS provenance; Iowa MIS permission statement | Author/site statements, not standard OSS licences | Legal sign-off before shipping |
| MAESTRO dataset licence | Not checked | Check before any benchmark download |
| Exact `Godot OpenXR Vendors` git submodule content (`thirdparty/godot-cpp` @ `cedbd9e`, `thirdparty/khronos_openxr_sdk`, etc.) | Not fully audited individually; covered by upstream repo MIT unless otherwise stated | Audit when vendored/built from source |

---

## 8. Sources

All URLs accessed **2026-12-26**; full citation list (49 items) is in `LICENSING_RESEARCH.md` §8 and `AUDIO_RESEARCH.md` §11. Primary version evidence used for this register:

- Godot 4.8-stable release — https://github.com/godotengine/godot/releases/tag/4.8-stable ; licence — https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt ; Maven metadata — https://repo1.maven.org/maven2/org/godotengine/godot/maven-metadata.xml
- Godot OpenXR Vendors 5.2.1-stable — https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable ; repo — https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable ; `config.gradle` — https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/config.gradle ; local staged addon `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/`
- Khronos OpenXR-SDK — https://github.com/KhronosGroup/OpenXR-SDK/releases/tag/release-1.1.65 ; OpenXR-Docs COPYING — https://github.com/KhronosGroup/OpenXR-Docs/blob/main/COPYING.adoc
- FluidSynth v2.6.4 — https://github.com/FluidSynth/fluidsynth/releases/tag/v2.6.4 ; TinySoundFont — https://github.com/schellingb/TinySoundFont
- MediaPipe — https://github.com/google-ai-edge/mediapipe/releases/tag/v1.5.0 ; OpenCV — https://github.com/opencv/opencv/releases/tag/5.1.0 ; ONNX Runtime — https://github.com/microsoft/onnxruntime/releases/tag/v1.32.0 ; LiteRT — https://github.com/google-ai-edge/LiteRT/releases/tag/v2.5.0
- Basic Pitch — https://github.com/spotify/basic-pitch/releases/tag/v0.4.0 ; piano_transcription_inference — https://pypi.org/pypi/piano_transcription_inference/json ; Zenodo 4034264 — https://zenodo.org/records/4034264 ; Magenta — https://github.com/magenta/magenta/releases/tag/v2.1.4 ; ByteDance — https://github.com/bytedance/piano_transcription
- Audiveris — https://github.com/Audiveris/audiveris/releases/tag/5.11.0 ; oemer — https://github.com/BreezeWhite/oemer/releases/tag/v0.1.8 ; homr — https://github.com/liebharc/homr
- Python downloads (3.15.3 / 3.14.11) — https://www.python.org/downloads/ ; gdtoolkit 4.8.0 — https://github.com/Scony/godot-gdscript-toolkit/releases/tag/4.8.0 ; PyPI — https://pypi.org/pypi/gdtoolkit/json
- Git 2.98.0 — https://git-scm.com/install/ ; Forgejo v17.0.5 — https://codeberg.org/forgejo/forgejo/releases ; Woodpecker 3.21.0 — https://github.com/woodpecker-ci/woodpecker/releases/tag/v3.21.0
- Android SDK terms — https://developer.android.com/studio/terms ; Godot 4.8 Android export versions — https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html ; Adoptium FAQ — https://adoptium.net/docs/faq/ ; Kotlin 2.5.0 — https://github.com/JetBrains/kotlin/releases/tag/v2.5.0
- SoundFonts/samples — URLs in table §6 and `AUDIO_RESEARCH.md` §11.
