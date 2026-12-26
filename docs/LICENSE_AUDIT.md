# Licence Audit — OpenPianoVR (repository, vendor addon and planned dependencies)

| Field | Value |
|---|---|
| Deliverable | Per-component and per-vendor licence audit with risks and required pre-distribution actions |
| Audit / access date | **2026-12-26** |
| Auditor role | Audio/DSP & Open Source Compliance Engineer (engineering/compliance assessment) |
| Project licence | **Apache-2.0** — `/home/romaniax/OpenPianoVR/LICENSE` (202 lines; SHA-256 `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`) |
| Vendor addon audited | Godot OpenXR Vendors **5.2.1-stable** (upstream commit `20d6183c82a3133fec91a1b9b82df40562d5fd29`, released 2026-12-08), staged copy at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors` (archive `/tmp/opencode/research/vendors/addon.zip`, 28,310,763 bytes, SHA-256 `feeac18cae3274b007607ddd032bdf4aaf3f1f60cba13619b7d7e02019dee2f8`; extracted 2026-12-08 14:20) |
| **Not legal advice** | This audit is an engineering/compliance assessment. Legal review by qualified counsel is **required** before any store submission or commercial distribution, especially for Meta SDK terms, LGPL/GPL/AGPL obligations and content licences. |

---

## 1. Scope, method and evidence

**Method.** (1) Inspected the project repository working tree; (2) inspected every licence and manifest file, and listed the binary contents, of the locally staged Godot OpenXR Vendors addon; (3) verified upstream licence files at tag `5.2.1-stable` (`LICENSE`, `config.gradle`, `plugin/build.gradle`); (4) verified licences and versions for each planned/considered dependency from upstream repositories, official docs and package indexes on 2026-12-26; (5) classified risk and assigned required actions.

**Repository state at audit time (`/home/romaniax/OpenPianoVR`).**
- `LICENSE` — Apache-2.0; `project.godot` targets Godot **4.8** (`config/features=PackedStringArray("4.8", "Mobile")`), Mobile renderer, OpenXR enabled; prototype GDScript exists under `src/core/**`, `tests/`, `scripts/`; docs under `docs/`.
- **No `addons/` directory exists in the repo** → the Godot OpenXR Vendors addon is **not yet vendored**; no SoundFont, sample pack, ML runtime, FluidSynth, TinySoundFont or third-party code is bundled yet.
- `.gitignore` excludes `.godot/`, `/android/`, `*.keystore`, build/dist and venv outputs (no licence impact).
- No third-party fonts/images verified in repo; project asset `icon.svg` is project-created (authorship/licence record still recommended in repo docs).

**Evidence hashes (local staging copy, 2026-12-26):**

| Path under staged addon | Size (bytes) | SHA-256 |
|---|---|---|
| `meta/LICENSE-SDK` | 221 | `83c6e24324fb6ecf0f4ca430833f8cb059f06604a0a5d4aa6c252f97cf71c99a` |
| `meta/LICENSE-LOADER` | 11,359 | `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` |
| `pico/LICENSE` | 11,359 | `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` |
| `khronos/LICENSE` | 11,359 | `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` |
| `magicleap/LICENSE` | 11,359 | `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` |
| `androidxr/LICENSE` | 11,359 | `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` |
| root `LICENSE` | **absent** | — (upstream `LICENSE` is MIT, verified at raw GitHub URL for `5.2.1-stable`) |
| `lynx/LICENSE` | **absent** | — (no licence file for Lynx anywhere in addon) |

The five identical 11,359-byte files are the unmodified Apache License 2.0 text (203 lines, `wc -l`); `meta/LICENSE-SDK` is a 3-line proprietary notice:

> `Copyright © Facebook Technologies, LLC and its affiliates. All rights reserved.`
> `Your use of this SDK or tool is subject to the Oculus SDK License Agreement, available at https://developer.oculus.com/licenses/oculussdk/`

---

## 2. Godot OpenXR Vendors 5.2.1-stable — per-vendor breakdown

**Upstream facts.** Repo root `LICENSE` = MIT ("Copyright (c) 2022-present Godot XR contributors (see CONTRIBUTORS.md)"); README: "Unless specified otherwise, sources in this repository are licensed under MIT… some vendor-specific components are licensed under separate license terms, which are listed in their corresponding folders." Upstream `config.gradle`: compileSdk 36, minSdk 24, targetSdk 36, Java 17, Kotlin 2.1.21, AGP 8.13.2, NDK 29.0.14206865, `godotAndroidLib: org.godotengine:godot:4.6.0.stable`. Release notes: "for Godot 4.6 and later only"; changes in 5.2.1: hybrid-app detection fixes. `plugin/build.gradle` defines six vendor flavors: `androidxr`, `khronos`, `lynx`, `magicleap`, `meta`, `pico` (plus `androidx.fragment:fragment:1.8.6`, `androidx.core:core-splashscreen:1.0.1`).

| Component / path (relative to `addons/godotopenxrvendors/`) | Local evidence (staged copy) | Licence (**verified**) | Commercial redistribution / obligations | Risk |
|---|---|---|---|---|
| Plugin root (code, scripts, `plugin.gdextension`, desktop libs) | Root `LICENSE` missing locally; upstream `LICENSE` MIT | **MIT** (upstream) | Allowed; include MIT notice + copyright | Low — fix missing local licence text |
| `meta/` — `meta/LICENSE-SDK` | 221-byte notice; SHA-256 `83c6e243…1c99a` | **Proprietary** — Oculus SDK License Agreement → now *Meta Platform Technologies SDK License Agreement* (effective 2022-10-25; fetched from https://developer.oculus.com/licenses/oculussdk/) | Limited, revocable, non-exclusive, non-transferable, non-sublicensable licence for apps on MPT Approved Products; no modification/derivative works or reverse engineering; no relicensing as open source; redistribution only as incorporated in app with required notice; indemnity, arbitration, California law | **High** — legal review required before Quest distribution |
| `meta/LICENSE-LOADER` | 11,359-byte Apache-2.0; SHA-256 `8c6db340…083dac` | **Apache-2.0** | Allowed; licence text + NOTICE (none present) | Low |
| `pico/LICENSE` | 11,359-byte Apache-2.0 | **Apache-2.0** | Same | Low |
| `khronos/LICENSE` | 11,359-byte Apache-2.0; manifest comments "Khronos OpenXR loader manifest content (v1.0.34)" | **Apache-2.0** | Same | Low |
| `magicleap/LICENSE` | 11,359-byte Apache-2.0 | **Apache-2.0** | Same | Low |
| `androidxr/LICENSE` | 11,359-byte Apache-2.0 | **Apache-2.0** | Same | Low |
| **Lynx** (`*.aar` only, no folder/licence) | `godotopenxr-lynx-debug.aar` (864,695 B), `godotopenxr-lynx-release.aar` (821,414 B) contain `classes.jar` + `jni/arm64-v8a/libgodotopenxrvendors.so`; no licence file | **Unknown / Unverified** | Cannot be redistributed without verified terms | **High** — exclude |

**Binary inventory (local staging copy).**

| Binary path | Observed content / size |
|---|---|
| `.bin/android/debug/godotopenxr-{androidxr,khronos,lynx,magicleap,meta,pico}-debug.aar` | 6 AARs (0.86–1.73 MB each). `godotopenxr-lynx-debug.aar` and `godotopenxr-pico-debug.aar` are smaller (~0.86 MB, implying arm64-only payload as in their release counterparts); `unzip -l` listing of each AAR showed `AndroidManifest.xml`, `classes.jar` (`org.godotengine.openxr.vendors.*`), `assets/addons/godotopenxrvendors/plugin.gdextension`, `jni/{arm64-v8a,x86_64}/libgodotopenxrvendors.so` (release listings inspected for all six; debug contents inferred for the two small AARs) |
| `.bin/android/release/godotopenxr-{androidxr,khronos,lynx,magicleap,meta,pico}-release.aar` | 6 AARs (0.82–1.64 MB each); `unzip -l` inspected for all six: PICO and Lynx release AARs contain `jni/arm64-v8a/libgodotopenxrvendors.so` only; the other four contain arm64-v8a + x86_64 |
| `.bin/android/template_debug/{arm64,x86_64}/libgodotopenxrvendors.so`, `.bin/android/template_release/{arm64,x86_64}/libgodotopenxrvendors.so` | arm64 release 2,570,496 B; arm64 debug 2,617,256 B |
| `.bin/linux/template_{debug,release}/{arm64,x86_64}/libgodotopenxrvendors.so`, `.bin/windows/template_{debug,release}/x86_64/libgodotopenxrvendors.dll`, `.bin/macos/template_{debug,release}/libgodotopenxrvendors.macos.framework` | Desktop editor/game libraries present |
| `plugin.gdextension` | `compatibility_minimum = "4.6"`, `android_aar_plugin = true`, library paths for Android/Windows/Linux/macOS |

**Manifest observations.** All AAR manifests use package `org.godotengine.openxr.vendors`, `minSdkVersion 24`; PICO/Khronos manifests declare Khronos OpenXR permissions (`org.khronos.openxr.permission.OPENXR`, `OPENXR_SYSTEM`); the Meta AAR manifest declares `horizonos:uses-horizonos-sdk` min/target version 69. The prebuilt `.so` files in the staging copy are byte-similar across vendors (2,570,496 B release arm64 in every AAR, with `classes.jar` the main difference); **the actual composition of each vendor binary relative to upstream build outputs was not verified**. `GodotOpenXRVendors_CHANGES.md` records that Meta and Lynx were switched to the Khronos loader in plugin 4.0.0 and PICO in 3.0.0, and 5.2.0 "Switch to the OpenXR developer API layers provided by Khronos" and "Update OpenXR to version 1.1.63". The continued presence of `meta/LICENSE-SDK` means Meta-specific components/headers are still part of the addon and must be treated as proprietary until counsel confirms otherwise.

**Required actions (Godot OpenXR Vendors):**
1. When vendoring the addon into the repo, copy the upstream MIT `LICENSE` into `addons/godotopenxrvendors/LICENSE` and record it in notices.
2. Export per-vendor presets only (e.g. Meta preset for Quest, PICO preset for PICO builds); ensure the Lynx flavor is **not** selected and remove `godotopenxr-lynx-*.aar` from any distributed build; request licence clarification from upstream for Lynx.
3. Legal review of the Meta Platform Technologies SDK License Agreement before Quest Store submission; archive a dated copy with the release evidence; include the required copyright notice ("Copyright © Meta Platform Technologies, LLC and its affiliates. All rights reserved" — align with the current online agreement) and link to the licence in notices.
4. Include Apache-2.0 notice/licence text for Khronos/PICO/Magic Leap/Android XR components and retain any NOTICE files (none found locally).
5. Verify per-vendor AAR/so contents before first store upload (hash them into the SBOM); do not redistribute unused vendor AARs.
6. Confirm Godot Android library compatibility: plugin 5.2.1 is built against `org.godotengine:godot:4.6.0.stable` while the project targets Godot 4.8 — test the exported build and record the resolved library versions.

---

## 3. Component-by-component audit

Risk scale: **Low** = permissive, obligations easily met; **Medium** = conditions/attribution/version ambiguity; **High** = copyleft, proprietary or unknown terms requiring legal action.

| # | Component | Version (2026-12-26) | Licence | Evidence | In current repo / build? | Risk | Required action before distribution |
|---|---|---|---|---|---|---|---|
| 1 | **Godot Engine** | 4.8-stable (2026-12-10) | MIT | Local `project.godot` targets 4.8; upstream `LICENSE.txt`; Godot docs | Used at build/export; not vendored in repo | **Low** | Ship MIT notice (in-app licences screen via `Engine.get_license_text()`); include engine third-party info (`Engine.get_license_info()`) / `GODOT_COPYRIGHT.txt`; keep export template version recorded in SBOM |
| 2 | **Godot Android plugin library** | 4.8.0.stable (Maven latest); vendors 5.2.1 pins 4.6.0.stable | MIT | Maven metadata; Godot repo | Android Gradle builds only | **Low** | Include in Godot notice; record resolved version |
| 3 | **Godot OpenXR Vendors** | 5.2.1-stable (2026-12-08) | MIT + Apache-2.0 + proprietary Meta + Lynx unknown | §2 above | **No** (staged only) | **High** | See §2 actions; legal review Meta; exclude Lynx; copy root MIT licence |
| 4 | **OpenXR SDK / loader / spec** | release-1.1.65 (2026-10-16); plugin uses 1.1.63 headers; loader manifest v1.0.34 | Apache-2.0 (SDK); Apache-2.0 OR MIT (headers/xr.xml/loader); CC-BY-4.0 (spec source); Khronos spec copyright for ratified specs | Khronos repos | Indirect (via Godot/vendors) | **Low** | Apache-2.0 notice; no Khronos trademark branding |
| 5 | **TinySoundFont** | No releases; latest push 2026-11-16 | MIT | Repo `LICENSE` | No (recommended) | **Low** | Include copyright + MIT notice when bundled; pin commit; vendor copy (upstream contribution policy forbids LLM-generated PRs — only relevant if contributing) |
| 6 | **FluidSynth** | 2.6.4 (2026-12-13) | LGPL-2.1 (or-later per packaging; verify headers) | Repo `LICENSE`; Licensing FAQ; Android build docs | No (optional backend) | **High** (if statically linked) / **Medium** (dynamic) | Dynamic linking only; LGPL-2.1 text + notices + exact source/build scripts + source offer; inventory and license bundled `.so`s; verify no GPL-only build options; legal review of source-offer/store mechanism |
| 7 | **MuseScore_General** | 0.2 (2020-05-13) | MIT + acknowledgements | Official licence file | No | **Low** | Include MIT text + full acknowledgements; keep sample-sources CSV; record hash |
| 8 | **FluidR3_GM** | 3.1 | MIT | Debian copyright / upstream licence copy | No | **Low** | Include copyright + MIT notice; record hash |
| 9 | **GeneralUser GS** | 2.0.3 | GeneralUser GS License v2.0 (custom) | Upstream `documentation/LICENSE.txt` | No | **Medium–High** | Legal sign-off on commercial bundling given author's provenance caveat; attribution + unmodified licence file; record hash |
| 10 | **Salamander Grand Piano V3** | V3 (2020-06-02) | CC-BY 3.0 | Repo `LICENSE`; FreePats | No | **Medium** | Attribution text, licence link, changes note; legal check of author's 2022 announcement vs repo licence; record hash |
| 11 | **YDP Grand Piano** | 2016-08-04 | CC-BY 3.0 | FreePats page | No | **Low–Medium** | Attribution (Zenph Studios / OLPC / FreePats) + licence link |
| 12 | **Upright Piano KW** | 2022-02-21 | CC0 1.0 | FreePats page | No | **Low** | Courtesy credit; record hash |
| 13 | **FreePats General MIDI set** | 2022-10-26 | GPL-3.0-or-later with exception | FreePats page | No | **High** (copyleft) | **Do not bundle** without exception-text legal review; incomplete set |
| 14 | **Sonatina Symphonic Orchestra** | SSO 4.0 | CC Sampling Plus 1.0 (retired) | Repo `LICENSE`; CC deed | No | **High** | **Reject** for bundling (non-commercial verbatim redistribution; advertising excluded; provenance caveat) |
| 15 | **University of Iowa MIS** | Ongoing | Website permission statement (no SPDX) | MIS page | No | **Medium** | Archive page snapshot + hash; obtain legal sign-off; credit University of Iowa EMS |
| 16 | **MediaPipe** | 1.5.0 (2026-12-18) | Apache-2.0 | Repo | No | **Low** (code) / **Medium** (models) | Apache-2.0 notice; verify each model bundle licence separately |
| 17 | **OpenCV** | 5.1.0 (2026-11-06) | Apache-2.0 | Repo | No | **Low** | Apache-2.0 notice |
| 18 | **ONNX Runtime** | 1.32.0 (2026-11-13) | MIT | Repo | No | **Low** | MIT notice |
| 19 | **LiteRT (TensorFlow Lite successor)** | 2.5.0 (2026-12-17) | Apache-2.0 | Repo | No | **Low** | Apache-2.0 notice; do not pull vendor NPU packages without separate review |
| 20 | **Basic Pitch** | 0.4.0 (2024-08-16) | Apache-2.0 | Repo `LICENSE`; README | No | **Low–Medium** | Apache-2.0 notice; confirm model-weight terms; verify on-device performance before adoption |
| 21 | **piano_transcription_inference** | 0.0.6 (2025-01-26) | MIT (code) + CC-BY-4.0 (weights) | Repo; PyPI; Zenodo record | No | **Medium** | Host-side only; MIT notice + CC-BY attribution + licence link + indicate changes if modified; host tool must not ship in APK |
| 22 | **Magenta / Onsets and Frames** | 2.1.4 (2022-08-01); archived 2026-01-06 | Apache-2.0 | Repo | No | **Medium** | Not adopted; if ever used, Apache notice + separate checkpoint terms verification |
| 23 | **ByteDance `piano_transcription`** | Archived 2025-12-08 | **Unverified** (README only) | Repo; raw LICENSE 404 | No | **High** | Exclude; do not copy training code |
| 24 | **Audiveris** | 5.11.0 (2026-07-11) | AGPL-3.0 | Repo `LICENSE` | No | **High** (if linked) / **Medium** (host-only) | Host-side optional separate-process tool only; no code/linking into app; AGPL notice + source offer if redistributed; publish source of any modifications exposed over network; CI check |
| 25 | **homr** | No release verified (active 2026-12-19) | AGPL-3.0 | Repo | No | **High** (if linked) / **Medium** (host-only) | Same as Audiveris; research only |
| 26 | **oemer** | 0.1.8 (2024-11-16) | MIT | Repo; PyPI | No | **Low** | Host-side only recommended; MIT notice if redistributed |
| 27 | **Python** | 3.15.3 / 3.14.11 (2026-12-08) | PSF-2.0 | python.org; docs licence page | No (host tools) | **Low** | Not in app; if redistributed with desktop helper, include PSF licence notice |
| 28 | **gdtoolkit** | 4.8.0 (2026-12-13) | MIT | Repo; PyPI | No | **Low** | Dev tool only |
| 29 | **Git** | 2.98.0 | GPL-2.0-only | `COPYING` | No | **Low** (tool) | Dev tool only; not linked/bundled |
| 30 | **Forgejo / Forgejo Actions** | 17.0.5 (2026-12-23) | GPL-3.0-or-later (v9.0+) | Forgejo FAQ/Codeberg | No | **Low** (service) | Self-hosted service only; comply with GPL if modified & hosted |
| 31 | **Woodpecker CI** | 3.21.0 (2026-11-25) | Apache-2.0 | Repo `LICENSE` | No | **Low** | CI only |
| 32 | **Android SDK cmdline-tools / build-tools 36.1.0 / platform android-36 / NDK 29.0.14206865 / CMake 3.22.1** | Per Godot 4.8 docs | Android SDK License Agreement (proprietary) + component OSS licences | Android terms | No (build hosts) | **Medium** (terms, not OSS) | Build-time only; do not redistribute; accept terms on build machines; record versions in SBOM |
| 33 | **OpenJDK 17 (Temurin)** | OpenJDK 17 LTS | GPL-2.0-with-Classpath-exception | Adoptium FAQ | No (build) | **Low** | Build tool; notice/source offer only if redistributed |
| 34 | **Kotlin (stdlib/compiler)** | 2.5.0; plugin build uses 2.1.21 | Apache-2.0 | Repo `license/LICENSE.txt` | No (only when building vendors plugin) | **Low** | Apache-2.0 notice for stdlib if bundled |
| 35 | **AndroidX Fragment / Core Splashscreen** | 1.8.6 / 1.0.1 (vendors pin) | Apache-2.0 (typical; verify) | Vendors `config.gradle` | Transitive with vendors Android build | **Low** | Verify and add Apache-2.0 notice |

---

## 4. Principal risks

| Risk | Severity | Why | Trigger |
|---|---|---|---|
| **R1 — Proprietary Meta SDK terms inside Godot OpenXR Vendors** | High | `meta/LICENSE-SDK` is not OSS; agreement restricts use/modification/redistribution and includes arbitration/indemnity; the plugin is the standard path to Quest features | Bundling the addon / building the Quest artefact |
| **R2 — Unknown-licence Lynx AAR** | High | Binary present in addon with no licence file (upstream or local) | Selecting Lynx flavor or shipping the full addon unfiltered |
| **R3 — AGPL-3.0 tools (Audiveris, homr)** | High if linked / Medium if isolated | Copyleft + network clause; any linking/copying into app would force AGPL on combined work | Installing as dependency, importing classes, copying code, or exposing modified versions over network |
| **R4 — LGPL-2.1 FluidSynth static linking** | High if static / Medium if dynamic | Static linking requires relinkable app objects or LGPL-compatible whole work; dynamic linking plus notices/source offer is manageable | Embedding FluidSynth source in a closed GDExtension/engine binary |
| **R5 — SoundFont / sample licences** | Medium–High | Custom/retired/CC-BY/provenance-limited content; a "free soundfont" may not be redistributable in a commercial app | Bundling GeneralUser GS, Sonatina, FreePats GM, or any unmanifested SF2/sample pack |
| **R6 — ByteDance repo licence ambiguity** | Medium | README claims Apache-2.0, no LICENSE file | Copying code or checkpoints |
| **R7 — Model weights separate from code** | Medium | Basic Pitch/Magenta/MediaPipe model bundles not explicitly licensed in repo; CC-BY-4.0 weights for Kong et al. | Shipping `.tflite`/`.onnx`/`.pth` bundles without records |
| **R8 — Attribution gaps** | Medium | Godot MIT notice, engine third-party notices, Apache-2.0 component notices, CC-BY texts not yet assembled in-app | First distributed build |
| **R9 — Proprietary/terms build toolchain** | Low–Medium | Android SDK tools are proprietary build tools; not for redistribution; licence acceptance on CI | CI images / build packaging |
| **R10 — Store terms (LGPL source offer, privacy/RECORD_AUDIO)** | Medium | Store policies and data-safety declarations for microphone; LGPL source-offer mechanics vary by store | First store submission |

---

## 5. Required actions before distribution

Status legend: ☐ open · (Owner and acceptance criteria; all open as of 2026-12-26.)

| # | Action | Risk | Acceptance evidence |
|---|---|---|---|
| ☐ A1 | Obtain legal review of **Meta Platform Technologies SDK License Agreement** for the Quest build; archive dated copy + review memo | R1 | Signed review covering distribution, attribution, privacy/data clauses, termination |
| ☐ A2 | When vendoring addon, include upstream MIT `LICENSE`; add per-vendor notices to `THIRD_PARTY_NOTICES.md`; export one vendor preset per artefact; **exclude `godotopenxr-lynx-*.aar`** until licence is clarified with upstream | R1, R2, R8 | Vendored tree diff, export preset screenshots/config, Lynx exclusion test on AAB contents |
| ☐ A3 | Audit actual contents of each shipped vendor AAR/`.so` (hash, strings/symbols) and record in SBOM | R1, R2 | SBOM hashes + audit note |
| ☐ A4 | Enforce AGPL isolation for Audiveris/homr: host-side install docs, no Java/Kotlin imports, no AGPL code in app tree; add CI grep/path check | R3 | CI check + written workflow showing separate process invocation |
| ☐ A5 | Decide audio backend by benchmark: if FluidSynth is used → dynamic `.so` only + LGPL text + notices + complete source archive/build scripts + source offer; inventory dependency `.so` licences; if not → TinySoundFont + native sampler path | R4 | Licence/notice bundle + source archive URL + APK content listing showing separate `.so`s |
| ☐ A6 | Select and audit final SoundFont/sample pack(s): licence file, attribution, provenance, SHA-256, modification notes; legal sign-off for GeneralUser GS/Iowa MIS/Salamander; reject Sonatina/FreePats GM | R5 | `assets/audio/<pack>/LICENSE.txt` + `ATTRIBUTION.md` + `DEPENDENCIES.md` rows + manifest check in CI |
| ☐ A7 | Confirm model-weight licences for any ML model shipped (Basic Pitch / MediaPipe / ONNX runtime is MIT but models separate); keep ByteDance code excluded; record CC-BY-4.0 obligations for Kong et al. weights if used | R6, R7 | Model manifest with source URL, licence, hash |
| ☐ A8 | Implement in-app "Open Source Licences" screen (Godot `Engine.get_license_text()` + `Engine.get_license_info()` + generated `THIRD_PARTY_NOTICES.md` content) and web licences page | R8 | Screenshot/manual test at export; generated file checked in CI |
| ☐ A9 | Add licence metadata to `DEPENDENCIES.md` / SBOM / notices in the same PR for every new dependency; CI gate for missing entries | R5–R8 | PR template + CI check (proposed) |
| ☐ A10 | Verify Android SDK tool terms acceptance on build hosts/CI; never package SDK tools or AGPL binaries in app artefacts; add data-safety/privacy declarations for `RECORD_AUDIO` if microphone recognition enabled | R9, R10 | Build-host checklist; store listing draft |
| ☐ A11 | Pin exact versions/commits and hashes for every bundled artefact; replace "Unverified" rows in `DEPENDENCIES.md` | R6, R7, R8 | SBOM with hashes; updated register |

---

## 6. What remains unverified

- Actual provenance/composition of vendor AAR/`.so` binaries in the staged 5.2.1 addon; whether Meta proprietary code is active in the Meta preset given the switch to the Khronos loader (changelog 4.0.0).
- Lynx component licence (none found).
- Exact SPDX variant of FluidSynth (LGPL-2.1-only vs -or-later) and the licences of its Android prebuilt dependencies.
- Basic Pitch / Magenta / MediaPipe model weight licences as separate artefacts.
- Salamander Grand Piano 2022 public-domain statement vs CC-BY 3.0 repository licence.
- Legal acceptability of GeneralUser GS provenance statement and Iowa MIS website permission for commercial bundled distribution.
- AndroidX Fragment/Core Splashscreen, Android Gradle Plugin and Gradle licences (not individually verified).
- Store-specific rules for LGPL source offers and microphone data-safety declarations.
- MAESTRO dataset licence (benchmark use only).
- Godot OpenXR Vendors `thirdparty/` submodule licences (e.g. `godot-cpp` at `cedbd9e`) as bundled upstream; assume repo MIT unless stated, but audit when building from source.

---

## 7. Sources (accessed 2026-12-26)

1. Local staged addon: `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/**` and `/tmp/opencode/research/vendors/addon.zip` (hash above). Files inspected: `meta/LICENSE-SDK`, `meta/LICENSE-LOADER`, `pico/LICENSE`, `khronos/LICENSE`, `magicleap/LICENSE`, `androidxr/LICENSE`, `plugin.gdextension`, `GodotOpenXRVendors_CHANGES.md`, `.bin/**`.
2. Upstream Godot OpenXR Vendors 5.2.1-stable: https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable ; `LICENSE` https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/LICENSE ; `README.md` ; `config.gradle` https://raw.githubusercontent.com/GodotVR/godot_openxr_vendors/5.2.1-stable/config.gradle ; `plugin/build.gradle` ; `plugin/src/main/AndroidManifest.xml` ; release page https://github.com/GodotVR/godot_openxr_vendors/releases/tag/5.2.1-stable
3. Meta Platform Technologies SDK License Agreement (formerly Oculus SDK License Agreement): https://developer.oculus.com/licenses/oculussdk/ (redirects to https://developers.meta.com/vr/licenses/oculussdk/)
4. Khronos OpenXR-Docs COPYING: https://github.com/KhronosGroup/OpenXR-Docs/blob/main/COPYING.adoc ; Khronos OpenXR-SDK LICENSE: https://raw.githubusercontent.com/KhronosGroup/OpenXR-SDK/main/LICENSE ; OpenXR-SDK release: https://github.com/KhronosGroup/OpenXR-SDK/releases/tag/release-1.1.65
5. Godot: 4.8-stable tag https://github.com/godotengine/godot/releases/tag/4.8-stable ; `LICENSE.txt` https://raw.githubusercontent.com/godotengine/godot/4.8-stable/LICENSE.txt ; Complying with licenses https://docs.godotengine.org/en/4.8/tutorials/legal/complying_with_licenses.html ; Android export https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html ; Maven metadata https://repo1.maven.org/maven2/org/godotengine/godot/maven-metadata.xml
6. FluidSynth: https://github.com/FluidSynth/fluidsynth ; https://github.com/FluidSynth/fluidsynth/releases/tag/v2.6.4 ; https://www.fluidsynth.org/wiki/LicensingFAQ/ ; https://github.com/FluidSynth/fluidsynth/blob/master/doc/wiki/BuildingForAndroid.md ; https://www.fluidsynth.org/wiki/Using-prebuilt-libraries-on-Android/
7. TinySoundFont: https://github.com/schellingb/TinySoundFont ; https://raw.githubusercontent.com/schellingb/TinySoundFont/main/LICENSE
8. SoundFonts: see `AUDIO_RESEARCH.md` §11 items 29–35 (FluidR3 licence copy, GeneralUser GS licence text, MuseScore_General licence, Salamander/FreePats pages, Sonatina repo + CC Sampling Plus deed, University of Iowa MIS page)
9. ML/OMR: https://github.com/spotify/basic-pitch ; https://github.com/qiuqiangkong/piano_transcription_inference ; https://zenodo.org/records/4034264 ; https://github.com/magenta/magenta ; https://github.com/bytedance/piano_transcription ; https://github.com/Audiveris/audiveris ; https://github.com/liebharc/homr ; https://github.com/BreezeWhite/oemer ; https://github.com/google-ai-edge/mediapipe ; https://github.com/opencv/opencv ; https://github.com/microsoft/onnxruntime ; https://github.com/google-ai-edge/LiteRT
10. Toolchain/CI: https://developer.android.com/studio/terms ; https://adoptium.net/docs/faq/ ; https://www.python.org/downloads/ ; https://docs.python.org/3/license.html ; https://github.com/Scony/godot-gdscript-toolkit/releases/tag/4.8.0 ; https://git-scm.com/install/ ; https://raw.githubusercontent.com/git/git/master/COPYING ; https://forgejo.org/faq ; https://forgejo.org/releases/17.x ; https://github.com/woodpecker-ci/woodpecker/releases/tag/v3.21.0 ; https://raw.githubusercontent.com/woodpecker-ci/woodpecker/main/LICENSE ; https://github.com/JetBrains/kotlin/releases/tag/v2.5.0 ; https://raw.githubusercontent.com/JetBrains/kotlin/v2.5.0/license/LICENSE.txt
11. Local repository: `/home/romaniax/OpenPianoVR/LICENSE`, `project.godot`, `.gitignore`, `src/core/**` (inspected 2026-12-26).
