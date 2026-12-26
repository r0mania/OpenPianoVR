# Software Bill of Materials (SBoM) — OpenPianoVR

| Field | Value |
|---|---|
| Deliverable | Hand-authored software bill of materials (CycloneDX-style fields) |
| Generated / access date | **2026-12-26** |
| Baseline | Godot **4.8-stable** (2026-12-10); Godot OpenXR Vendors **5.2.1-stable** (2026-12-08) |
| Project licence | Apache-2.0 |
| Format | Table form modelled on CycloneDX 1.6 component fields (`name`, `version`, `supplier`, `licenses`, `scope`, plus OpenPianoVR fields `bundled?`, `hash`). **A machine-readable CycloneDX JSON/XML file is not yet generated** (proposed once dependencies are pinned and CI is set up). |
| Hash policy | **Hashes are absent until dependencies are pinned/vendored.** Only locally staged artefacts that exist today carry a hash (`addon.zip` and its licence files, project `LICENSE`). "Not bundled yet" rows have `—` because the exact artefact to be shipped has not been selected/pinned. When a dependency is pinned, record SHA-256 of the exact downloaded archive/artifact (and commit hash for VCS components) here and in the CycloneDX export. |
| Companion documents | `DEPENDENCIES.md`, `LICENSE_AUDIT.md`, `THIRD_PARTY_NOTICES.md`, `LICENSING_RESEARCH.md`, `AUDIO_RESEARCH.md` |

## Field definitions

| Field | Meaning |
|---|---|
| **Component** | Name of component/project (CycloneDX `component.name`) |
| **Version** | Exact version/tag/commit as verified on 2026-12-26; "latest" / "no release" noted where applicable (CycloneDX `component.version`) |
| **Supplier** | Publishing organisation/community (CycloneDX `component.supplier`) |
| **Licence** | SPDX identifier or `LicenseRef-*` / "Unverified" (CycloneDX `component.licenses`) |
| **Scope** | `required` or `optional` (CycloneDX `component.scope`) |
| **Runtime class** | app / build / dev-CI / host-offline / content (derived from CycloneDX `properties`) |
| **Bundled?** | `yes` = in the current repository or every exported prototype build; `no` = not present today; `no — staged` = present only in the external staging copy; `transitive` = pulled in only when a feature/plugin is enabled |
| **Hash** | SHA-256 of the exact artefact when known; `—` = absent/pending pin & vendoring |
| **Status** | Verified / Optional / Recommended / Research only / Rejected / Excluded / Unverified |

---

## 1. Runtime — engine, XR, Android

| Component | Version | Supplier | Licence | Scope | Runtime class | Bundled? | Hash (SHA-256) | Status / notes |
|---|---|---|---|---|---|---|---|---|
| Godot Engine | 4.8-stable (2026-12-10) | Godot Engine contributors (Juan Linietsky, Ariel Manzur and contributors) | MIT | required | app (export template) | yes — in exported builds (export template downloaded to build env; not committed to repo) | — (pin export-template archive hash at export setup) | Verified; `project.godot` targets 4.8. Export templates not stored in repo |
| Godot Android plugin library (`org.godotengine:godot`) | 4.8.0.stable (Maven latest) | Godot Engine contributors | MIT | required (Android Gradle export) | build + app | transitive (Android Gradle export) | — | Verified via Maven metadata |
| Godot OpenXR Vendors plugin | 5.2.1-stable (2026-12-08; commit `20d6183c82a3133fec91a1b9b82df40562d5fd29`) | Godot XR contributors / GodotVR | MIT (plugin) + Apache-2.0 (PICO, Khronos, Magic Leap, Android XR, Meta loader) + proprietary Meta SDK licence + unknown (Lynx) | required (Quest/PICO XR targets) | app (XR plugin) | **no — staged only** at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors`; **not in repo** | `addon.zip`: `feeac18cae3274b007607ddd032bdf4aaf3f1f60cba13619b7d7e02019dee2f8`; `meta/LICENSE-SDK`: `83c6e24324fb6ecf0f4ca430833f8cb059f06604a0a5d4aa6c252f97cf71c99a`; Apache licence files (5×): `8c6db340475136df3c1201d458fa5755698eace76e510471ecc9d857d6083dac` | Verified; legal review of Meta terms required; exclude Lynx; restore root MIT `LICENSE` when vendoring |
| OpenXR SDK / Loader (Khronos) | release-1.1.65 (2026-10-16); headers tracked by plugin: 1.1.63; Android loader manifest v1.0.34 | The Khronos Group Inc. | Apache-2.0 (dual Apache-2.0 OR MIT for headers/xr.xml/loader files; spec sources CC-BY-4.0) | required (XR) | app (loader via engine/vendor runtime; not directly bundled by project) | transitive | — | Verified; no Khronos trademark branding |
| AndroidX Fragment | 1.8.6 (pinned by vendors 5.2.1 `config.gradle`) | The Android Open Source Project | Apache-2.0 (not individually verified) | optional | app (transitive with vendors plugin) | transitive | — | Verify via Gradle dependency report when build pinned |
| AndroidX Core Splashscreen | 1.0.1 (pinned by vendors 5.2.1 `config.gradle`) | The Android Open Source Project | Apache-2.0 (not individually verified) | optional | app (transitive with vendors plugin) | transitive | — | Same |
| kotlin-stdlib | 2.5.0 (latest, 2026-12-02); vendors build pins Kotlin 2.1.21 | JetBrains s.r.o. | Apache-2.0 | optional | app (stdlib, when Kotlin plugin code built) + build | transitive (only with vendors plugin build) | — | Verified compiler licence; stdlib version resolved by Gradle |

---

## 2. Runtime — audio/DSP (optional feature components)

| Component | Version | Supplier | Licence | Scope | Runtime class | Bundled? | Hash (SHA-256) | Status / notes |
|---|---|---|---|---|---|---|---|---|
| TinySoundFont | No tagged release; latest push 2026-11-16 (pin commit) | Bernhard Schelling (based on SFZero by Steve Folta) | MIT | optional | app (recommended SF2 synth via GDExtension) | **no** | — (record commit + vendored `tsf.h` hash when pinned) | Verified licence; **recommended primary**; Android build unverified |
| FluidSynth | 2.6.4 (2026-12-13) | FluidSynth contributors / Peter Hanappe et al. | LGPL-2.1 (or-later per packaging; verify headers) | optional | app (optional high-fidelity SF2/SF3 backend, dynamic `.so` only) | **no** | — (record `fluidsynth-v2.6.4-android24.zip` SHA-256 at pin; release page lists `cad75bcb19fc0d4f8cf3cf64401496e4486ae78730ae2bc48ce6e1115f1ed127`) | Verified; LGPL dynamic-link compliance required; static linking rejected |
| MuseScore_General | 0.2 (2020-05-13) | S. Christian Collins / MuseScore; FluidR3 by Frank Wen; FluidR3Mono by Michael Cowgill | MIT + acknowledgement obligations | optional | content (virtual piano / GM SoundFont) | **no** | — (record exact `.sf3`/`.sf2` hash at pin) | Verified; recommended SF2/SF3 bank |
| FluidR3_GM | 3.1 | Frank Wen | MIT | optional | content (virtual piano / GM SoundFont) | **no** | — | Verified; large (~148 MB) |
| Salamander Grand Piano V3 | V3 (2020-06-02) | Alexander Holm (SFZ remap by sfzinstruments/kinwie) | CC-BY-3.0 | optional | content (physical piano samples) | **no** | — | Verified; attribution required; subset/optional pack advised |
| YDP Grand Piano | 2016-08-04 | Zenph Studios / OLPC; FreePats adaptation by Roberto | CC-BY-3.0 | optional | content (physical piano samples) | **no** | — | Verified |
| Upright Piano KW | 2022-02-21 | Gonzalo & Roberto for FreePats | CC0-1.0 | optional | content (physical piano samples) | **no** | — | Verified; lowest-risk physical piano pack |
| GeneralUser GS | 2.0.3 | S. Christian Collins | LicenseRef-GeneralUser-GS-2.0 (custom) | optional | content (virtual piano / GM) | **no** | — | Verified licence; provenance caveat → legal sign-off required |
| University of Iowa MIS | Ongoing sets (pre/post-2012) | University of Iowa Electronic Music Studios (Lawrence Fritts) | LicenseRef-Iowa-MIS-Permission (website statement; no SPDX licence) | optional | content (samples) | **no** | — | Permission statement verified; legal sign-off pending |

---

## 3. Runtime — ML / CV / transcription (optional feature components)

| Component | Version | Supplier | Licence | Scope | Runtime class | Bundled? | Hash (SHA-256) | Status / notes |
|---|---|---|---|---|---|---|---|---|
| ONNX Runtime | 1.32.0 (2026-11-13) | Microsoft Corporation | MIT | optional | app (model inference) | **no** | — | Verified |
| LiteRT (TensorFlow Lite successor) | 2.5.0 (2026-12-17) | Google LLC | Apache-2.0 | optional | app (model inference) | **no** | — | Verified; former name TensorFlow Lite |
| MediaPipe | 1.5.0 (2026-12-18) | Google LLC | Apache-2.0 | optional | app (hand/vision pipelines) | **no** | — | Verified code; each model bundle licence unverified |
| OpenCV | 5.1.0 (2026-11-06) | OpenCV team / OpenCV.org | Apache-2.0 | optional | app (CV) | **no** | — | Verified |
| Basic Pitch | 0.4.0 (2024-08-16) | Spotify AB | Apache-2.0 | optional | app (optional on-device transcription) / host-offline | **no** | — | Verified code licence; separate weights terms unverified; mobile real-time performance unverified |
| piano_transcription_inference | 0.0.6 (2025-01-26) | Qiuqiang Kong | MIT | optional | host-offline only | **no** | — | Verified; not for in-app use (PyTorch) |
| Kong et al. pretrained model (Zenodo 4034264) | v1 (2020-09-17) | Qiuqiang Kong | CC-BY-4.0 | optional | host-offline only | **no** | — (record `.pth` hash at pin) | Verified; attribution required |
| oemer | 0.1.8 (2024-11-16) | BreezeWhite (Kai Wen) | MIT | optional | host-offline (OMR) | **no** | — | Verified; research only |

---

## 4. Host-side / research-only tools (not shipped in app)

| Component | Version | Supplier | Licence | Scope | Runtime class | Bundled? | Hash (SHA-256) | Status / notes |
|---|---|---|---|---|---|---|---|---|
| Audiveris | 5.11.0 (2026-07-11) | Audiveris contributors | AGPL-3.0 | optional | host-offline (OMR) | **no** | — | Verified; **never link/copy into app**; if redistributed include AGPL text + source offer; network-use source duty if modified & exposed |
| homr | No versioned release verified (tag `onnx_checkpoints` 2025-08-18; active 2026-12-19) | liebharc and contributors | AGPL-3.0 | optional | host-offline (OMR) | **no** | — | Verified licence; research only; same AGPL isolation |
| Magenta (incl. Onsets and Frames) | 2.1.4 (2022-08-01); archived 2026-01-06 | Google LLC / Magenta team | Apache-2.0 | optional | host-offline | **no** | — | Not adopted (archived); checkpoint terms unverified |
| ByteDance `piano_transcription` | Archived 2025-12-08 (no releases) | ByteDance | **Unverified** (README claims Apache-2.0; no LICENSE file) | optional | host-offline | **no** | — | **Excluded** — licence ambiguity |
| MAESTRO dataset (benchmark) | v2.0.0 / v3.0.0 as cited in papers | Magenta / Google | **Unverified** | optional | host-offline (benchmark data only) | **no** | — | Verify dataset licence before download; never ship in app |

---

## 5. Build-time toolchain and CI

| Component | Version | Supplier | Licence | Scope | Runtime class | Bundled? | Hash (SHA-256) | Status / notes |
|---|---|---|---|---|---|---|---|---|
| Android SDK command-line tools | `cmdline-tools/latest` (per Godot 4.8 docs) | Google LLC | Android SDK License Agreement (proprietary terms) | required (Android export) | build | no | — | Not OSS; accept terms on build hosts |
| Android SDK Build-Tools | 36.1.0 (per Godot 4.8 docs) | Google LLC | Android SDK terms + component licences | required (Android export) | build | no | — | Do not redistribute SDK |
| Android SDK Platform | android-36 | Google LLC | Android SDK terms + component licences | required (Android export) | build | no | — | Do not redistribute SDK |
| Android NDK | 29.0.14206865 (Godot 4.8 docs; vendors config) | Google LLC | Android SDK terms + component OSS licences | required (native plugin/GDExtension builds) | build | no | — | Required for TinySoundFont/Oboe extension builds |
| CMake (Android SDK package) | 3.22.1 (per Godot 4.8 docs) | Kitware / Android SDK | Android SDK terms (combined licence not individually verified) | required (native builds) | build | no | — | Pin |
| OpenJDK 17 (Eclipse Temurin) | OpenJDK 17 LTS | Eclipse Adoptium | GPL-2.0-with-Classpath-exception | required (Android Gradle builds) | build | no | — | Godot 4.8 recommends JDK 17 |
| Android Gradle Plugin | 8.13.2 (pinned by vendors 5.2.1 config.gradle) | Google LLC | Not verified (typically Apache-2.0) | optional (Gradle/vendors builds) | build | no | — | Verify at CI pin |
| Gradle | Wrapper version pinned by vendors repo (not verified) | Gradle Inc. | Not verified (typically Apache-2.0) | optional | build | no | — | Verify at CI pin |
| Python | 3.15.3 (2026-12-08); 3.14.11 (2026-12-08) | Python Software Foundation | PSF-2.0 | optional | host-offline / dev tooling | no | — | Host ML/OMR scripts |
| gdtoolkit | 4.8.0 (2026-12-13) | Scony and contributors | MIT | optional | dev/CI | no | — | GDScript formatting/linting |
| Git | 2.98.0 | Git contributors / SFC | GPL-2.0-only | required (development) | dev/CI | no | — | Dev tool only |
| Forgejo (+ Forgejo Actions) | 17.0.5 (2026-12-23; release-notes commit on Codeberg + version tracker) | Forgejo contributors / Codeberg e.V. | GPL-3.0-or-later (v9.0+) | optional | dev/CI (hosting service) | no | — | Service only; official releases page returned HTTP 403 during research |
| Woodpecker CI | 3.21.0 (2026-11-25) | Woodpecker CI contributors | Apache-2.0 | optional | dev/CI | no | — | Alternative CI service |

---

## 6. Content assets explicitly rejected or excluded (not in SBoM by design)

| Component | Version | Supplier | Licence | Scope | Bundled? | Hash | Status |
|---|---|---|---|---|---|---|---|
| Sonatina Symphonic Orchestra | SSO 4.0 | Mattias Westlund / Peter Eastman | CC-Sampling-Plus-1.0 (retired; non-commercial verbatim redistribution) | optional | no | — | **Rejected** |
| FreePats General MIDI set | 2022-10-26 | FreePats contributors | GPL-3.0-or-later with exception | optional | no | — | **Rejected** for bundling |
| Lynx OpenXR AAR (`godotopenxr-lynx-*.aar`) | from addon 5.2.1-stable | Lynx / GodotVR | **Unverified** (no licence file) | required? | no — must be excluded | debug AAR 864,695 B; release AAR 821,414 B (local) | **Excluded** until licence clarified |
| ByteDance `piano_transcription` | archived 2025-12-08 | ByteDance | **Unverified** | optional | no | — | **Excluded** |

---

## 7. Project-owned artefacts (for completeness)

| Component | Version | Supplier | Licence | Scope | Bundled? | Hash (SHA-256) |
|---|---|---|---|---|---|---|
| OpenPianoVR repository (source, docs, prototype scripts) | 0.1.0-dev (`project.godot`) | OpenPianoVR contributors | Apache-2.0 | required | yes | `LICENSE`: `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`; per-release source archive hash to be recorded at tagging |

---

## 8. Summary counts (as of 2026-12-26)

| Category | Entries listed | Bundled now (`yes`) | Staged / transitive | Not bundled yet |
|---|---|---|---|---|
| Runtime engine/XR/Android | 7 | 1 (Godot Engine in exported builds) | 1 staged (OpenXR Vendors) + 5 transitive (Godot Android lib, OpenXR SDK, AndroidX Fragment, AndroidX Core Splashscreen, kotlin-stdlib) | 0 |
| Runtime audio | 9 | 0 | 0 | 9 |
| Runtime ML/CV | 8 | 0 | 0 | 8 |
| Host/research tools | 5 | 0 | 0 | 5 (incl. excluded ByteDance repo and benchmark-only MAESTRO) |
| Build/CI toolchain | 13 | 0 | 0 | 13 (build/dev hosts only; never packaged) |
| Rejected/excluded | 3 | 0 | 0 | 3 excluded (Sonatina, FreePats General MIDI, Lynx AAR) |
| **Total** | **45** | **1** | **6** | **38** |

*(Project-owned OpenPianoVR source/licence is listed separately in §7 and not counted above. ByteDance `piano_transcription` appears once, under host/research tools, marked excluded.)*

---

## 9. Generation and maintenance of the SBoM

1. **Now (hand-authored):** this Markdown table is the canonical SBoM until dependencies are pinned. Any PR adding/pinning/removing a dependency must update this file, `DEPENDENCIES.md`, `THIRD_PARTY_NOTICES.md` and (if risk changes) `LICENSE_AUDIT.md` together.
2. **On pinning/vendoring:** record SHA-256 of every downloaded archive/artefact and the resolved commit hash for VCS dependencies; replace `—` in the Hash column. Record Android Gradle resolved dependencies (`./gradlew :app:dependencies` or equivalent) for transitive AndroidX/Kotlin versions.
3. **Machine-readable export (proposed):** once pinned, generate CycloneDX 1.6 JSON (`bomFormat: "CycloneDX"`, `specVersion: "1.6"`, `components[]` with `type`, `name`, `version`, `supplier`, `licenses[].license.id`, `scope`, `hashes[].content`, `properties` for runtime class/bundled/status) using a tool such as Syft, Trivy or cdxgen (tool selection and licences **not evaluated**), and attach both JSON and this Markdown to each release.
4. **Release gate:** exported AAB/APK contents should be scanned (e.g. `unzip -l`) and mapped to `bundled: yes` rows; any unlisted native library, AAR, SoundFont or model file fails the release check.

---

## 10. Sources (accessed 2026-12-26)

Version and licence sources are identical to `DEPENDENCIES.md` §8 and `LICENSING_RESEARCH.md` §8. Local artefacts referenced: `/home/romaniax/OpenPianoVR/LICENSE` (`cfc7749b…523d30`), `/tmp/opencode/research/vendors/addon.zip` (`feeac18c…dee2f8`), `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/**` (licence file hashes in §1 and `LICENSE_AUDIT.md` §1).
