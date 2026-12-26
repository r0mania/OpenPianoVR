# Platform Compatibility Matrix — OpenPianoVR

| Field | Value |
|---|---|
| Research / access date | **2026-12-26** |
| Baseline engine | **Godot 4.8-stable** (released 2026-12-10) ([18]) |
| Baseline XR plugin | **Godot OpenXR Vendors 5.2.1-stable** (released 2026-12-08; declared for Godot ≥ 4.6) ([19]) |
| XR API | OpenXR 1.1 (plugin headers 1.1.63) |
| Target devices | Meta Quest 3, PICO 4, PICO 4 Ultra |
| Out of scope for now | Other OpenXR devices (see [§9](#9-other-openxr-devices-long-term-out-of-scope)) |

> **Evidence rule.** No headset, controller, USB MIDI keyboard or BLE MIDI device is attached to the development environment.
> Every cell below therefore describes **vendor-documented / SDK-documented platform capability** (tagged `[Vendor]`, `[Engine]` or `[Community]`), **not** validated OpenPianoVR behaviour.
> **App-level device-test status for every row and every device: `Not yet verified (no hardware attached)`.**
> Statuses are assigned per device independently; support is never inferred from a similar device (Quest 3 ≠ Quest 3S, PICO 4 ≠ PICO 4 Ultra).

## Status legend

| Label | Meaning in this document |
|---|---|
| **Officially supported** | The device vendor (or Godot / the Vendors plugin for engine rows) explicitly documents support for this device + capability. **Does not mean OpenPianoVR has run it.** |
| **Supported with restrictions** | Documented support, but with stated limits, a required override, an open defect report, or no engine/plugin path without custom work. |
| **Experimental** | Vendor preview/beta, vendor-SDK-only, or non-production path. |
| **Not available** | Vendor hardware/spec/API does not provide it, or no API exists for that device. |
| **Not yet verified** | No authoritative vendor statement found (or conflicting community reports). Must be tested on the device. |

Evidence tags: `[Vendor]` official device/OS/SDK documentation · `[Engine]` Godot docs, plugin docs or plugin source · `[Community]` third-party/community report, **anecdotal** unless corroborated.

---

## 1. Master matrix — platform, runtime, engine

| Capability | Meta Quest 3 | PICO 4 | PICO 4 Ultra | Device-test status |
|---|---|---|---|---|
| **Android OS base** | **Officially supported** `[Vendor]`: Horizon OS runs on Android 14 (SDK 34) since Horizon OS v76 (Apr 2025); earlier releases used Android 12 (SDK 32). Store manifests: minSdk 29–34 (rec. 32), targetSdk 34. ([1], [2]) | **Not yet verified** `[Community]`: vendor docs do not state the AOSP base; community reports Android 10 under PICO OS 5.13.x (latest community-tracked 5.13.8.S, Sep 2026). ([9], [10]) | **Not yet verified** `[Community]`: community reports Android 14 under PICO OS 5.15.x (e.g. 5.15.7/5.15.8). PICO OS 6 ships only on PICO Space Pro (Project Swan), not on PICO 4 Ultra. ([9], [11], [12], [14]) | Not yet verified (no hardware attached) |
| **OpenXR runtime & version** | **Officially supported** `[Vendor]`: OpenXR 1.0 & 1.1 conformant (Quest 3, Horizon OS v83, conformance listing 2026-01-18). Meta supports the Khronos Android loader ≥ 1.0.34 on OS v62+. ([3], [4]) | **Officially supported** `[Vendor]/[Community]`: OpenXR runtime with generic Khronos loader since PICO OS 5.9.0. Khronos' 2026 OpenXR 1.1 listing covers PICO 4 Ultra and Project Swan; PICO 4 1.1 conformance was reported as planned. ([5], [3]) | **Officially supported** `[Vendor]/[Community]`: OpenXR 1.1 conformant since PICO OS 5.12.0U; runtime reports itself as e.g. `Pico XRRuntime() 114.0.65537`. ([5], [3], [6]) | Not yet verified (no hardware attached) |
| **Godot 4.8 + OpenXR Vendors 5.2.1 loader** | **Officially supported** `[Engine]`: plugin 5.2.1 is published for Godot ≥ 4.6 ("for Godot 4.6 and later"); Meta vendor preset ("Meta XR Features") bundles the **Khronos loader** (Meta loader retired in 4.0.0), adds `quest3\|quest3s` to `com.oculus.supportedDevices`, and ships OpenXR 1.1.63. Godot 4.8 docs describe installing the plugin. ([7], [8], [21], [22]) | **Officially supported** `[Engine]`: PICO vendor preset ("Pico XR Features") uses the **Khronos loader** (since plugin 3.0.0). No PICO 4-specific exclusion is documented in plugin 5.2.1. ([7], [22], [23]) | **Supported with restrictions** `[Engine]/[Community]`: documented PICO vendor path (same as PICO 4), **but** open report #525 describes SIGSEGV inside PICO's `XRRuntime.apk` on the first `xrGetSystem`/`xrGetSystemProperties` call (Godot 4.6.3 & 4.7.2, plugin 5.1.0, firmware 5.13.3 & 5.15.7). Maintainer suggested disabling *Foveation Eye Tracked*. Must be re-tested on 4.8 + 5.2.1 + current firmware. ([6]) | Not yet verified (no hardware attached) |
| **Godot Android export baseline** | **Supported with restrictions** `[Engine]/[Vendor]`: Godot 4.8 defaults are minSdk 24 / targetSdk 36 / compileSdk 36, NDK 29.0.14206865, OpenJDK 17, build-tools 36.1.0, platform android-36, arm64-v8a; **Quest Store requires targetSdk 34** for non-2D apps → override Godot's default. Vendor plugin + any Kotlin/Java Android plugin (Godot `GodotPlugin` v2) require `Use Gradle Build`; Godot 4.8 automates Android/Java SDK install and Gradle folder management. ([2], [15], [16], [17], [20], [66], [67]) | **Not yet verified** `[Engine]`: same Godot defaults; PICO Store target-SDK rules were not verified in this pass. PICO 4 Android 10 base would make minSdk 24–29 compatible. ([15], [20]) | **Not yet verified** `[Engine]`: same Godot defaults; PICO Store target-SDK rules not verified in this pass. ([15], [20]) | Not yet verified (no hardware attached) |

**Loader summary (verified in plugin source / CHANGES):** Meta preset → Khronos loader (4.0.0: "Switch Meta and Lynx to the Khronos loader"); PICO preset → Khronos loader (3.0.0: "switch Pico to using the Khronos Loader"); Khronos preset → HTC/Magic Leap/other Khronos-loader devices. **Never select two vendors in one export preset** — create one preset/APK per vendor. ([22], [23])

---

## 2. Master matrix — hand tracking

| Capability | Meta Quest 3 | PICO 4 | PICO 4 Ultra | Device-test status |
|---|---|---|---|---|
| **Hand tracking + finger joints (`XR_EXT_hand_tracking`)** | **Officially supported** `[Vendor]/[Engine]`: 26-joint OpenXR hand tracking; enable Godot OpenXR *Hand Tracking*; plugin adds `com.oculus.permission.HAND_TRACKING`, `oculus.software.handtracking` (required/optional), `com.oculus.handtracking.version=V2.0`. ([24], [25], [26]) | **Officially supported** `[Vendor]/[Engine]`: PICO Neo3/PICO 4/PICO 4 Ultra, PICO OS ≥ 5.12.0 (current PICO docs; SDK 3.x requires ≥ 5.13.0). Plugin writes `<meta-data android:name="handtracking" android:value="1"/>`. ([27], [28], [23]) | **Officially supported** `[Vendor]/[Engine]`: same as PICO 4; additionally PICO's Hand Interaction Profile, Hand Interaction Poses and Palm Poses extensions are **PICO 4 Ultra series only**. ([27], [28]) | Not yet verified (no hardware attached) |
| **Vendor hand-tracking extensions** | **Officially supported (subset)** `[Engine]`: plugin exposes `XR_FB_hand_tracking_mesh` (`OpenXRFbHandTrackingMesh`), `XR_FB_hand_tracking_capsules` (`OpenXRFbHandTrackingCapsulesExtension`), `XR_FB_hand_tracking_aim` (`OpenXRFbHandTrackingAimExtension`, pinch strength/menu/system gestures); `XR_META_simultaneous_hands_and_controllers` wrapper exists. `XR_META_hand_tracking_microgestures` is used in the plugin sample (5.0.0 changelog). `XR_META_hand_tracking_wide_motion_mode` is shown in Meta's SDK samples but **not listed** in plugin API docs → **Not yet verified** in Godot. ([25], [24], [7]) | **Not available**: Meta FB/META extensions are Meta-runtime only. PICO runtime exposes `XR_PICO_hand_tracking` (community-listed); standard `XR_EXT_hand_tracking` is the portable path used by Godot. ([5], [25]) | **Supported with restrictions**: PICO hand-interaction profiles (Hand Interaction Profile / Poses / Palm Poses) are documented for PICO 4 Ultra series only; not exposed by Godot Vendors 5.2.1 (no PICO classes in API reference). ([27], [7]) | Not yet verified (no hardware attached) |
| **Hand tracking frequency** | **Officially supported** `[Vendor]/[Engine]`: default **30 Hz**; Fast Motion Mode (FMM, manifest `com.oculus.handtracking.frequency=HIGH`, plugin export "Low/High") targets **~60 Hz**. Trade-offs: more jitter, worse in low light, disables Dynamic Object Tracker / MRUK keyboard tracking, incompatible with Multimodal, extra CPU headroom. Verify with `adb logcat -e FMM` → `FMM: enabled: true; active: true` and ~60 Hz camera FPS. ([24], [29], [26]) | **Not yet verified** `[Vendor]/[Engine]`: plugin's PICO export option offers "High frequency (60Hz)" writing `Hand_Tracking_HighFrequency=1` without a device gate, but PICO's docs describe 60 Hz generically and market it on PICO 4 Ultra; no PICO 4-specific statement found. ([28], [23]) | **Officially supported** `[Vendor]`: 60 Hz high-frequency hand tracking via `Hand_Tracking_HighFrequency=1` (PICO OS ≥ 5.12.0). **Cannot be disabled at runtime once enabled.** ([28], [23]) | Not yet verified (no hardware attached) |

---

## 3. Master matrix — passthrough, cameras, depth, anchors

| Capability | Meta Quest 3 | PICO 4 | PICO 4 Ultra | Device-test status |
|---|---|---|---|---|
| **Color passthrough / MR** | **Officially supported** `[Vendor]/[Engine]`: `XR_FB_passthrough` via plugin — reconstruction passthrough (`XR_ENV_BLEND_MODE_ALPHA_BLEND`), projected passthrough (`OpenXRFbPassthroughGeometry`), filters (color map, mono map, BCS, LUT, edge color, opacity), passthrough loading screen. ([30], [31]) | **Officially supported** `[Vendor]`: single central 16 MP RGB camera for color see-through (not depth-correct). Godot path is the standard OpenXR alpha-blend (`XR_ENV_BLEND_MODE_ALPHA_BLEND`); the plugin has **no PICO passthrough wrapper** → engine path **Not yet verified**. ([9], [31]) | **Officially supported** `[Vendor]`: 2× 32 MP color passthrough cameras + 1× iToF depth camera; PICO claims 8 MP passthrough, up to 72 Hz MR alignment. Godot path: standard OpenXR alpha-blend only → **Not yet verified**. ([12], [9], [31]) | Not yet verified (no hardware attached) |
| **Raw camera frames for apps (platform API)** | **Officially supported** `[Vendor]`: **Meta Passthrough Camera API** (Android Camera2/CameraNDK/CameraX, "Camera2" umbrella) on Quest 3/3S. Horizon OS **v74+** (v76 public + store-eligible, Apr 30 2025; Unreal extension v83). Left + right forward RGB cameras via vendor tags `com.meta.extra_metadata.camera_source=0`, `com.meta.extra_metadata.position` (0 left, 1 right). Passthrough must be enabled. ([32], [33], [34]) | **Not available**: no documented app camera-image API for PICO 4; its single RGB camera is used for see-through. `XR_PICO_camera_image` / `PXR_CameraImage` list only PICO 4 Ultra and Project Swan. Do not assume access. ([35], [36]) | **Officially supported** `[Vendor]`: `XR_PICO_camera_image` (OpenXR, depends on `XR_EXT_future`; PICO Unity wrapper `PXR_CameraImage`). **PICO OS 5.15.0+** on PICO 4 Ultra (Project Swan: PICO OS 6). Runtime permission `android.permission.CAMERA`. Capabilities (resolution, format, FPS enum 30/60, transfer type, model) are queried at runtime; color passthrough cameras left/right (`XR_CAMERA_ID_RGB_LEFT_PICO` / `…RIGHT…`). ([35], [36], [37]) | Not yet verified (no hardware attached) |
| **Raw camera frames via Godot Vendors 5.2.1** | **Not available (no wrapper)** `[Engine]`: plugin has no Passthrough Camera API class. Plugin's Meta export feature only appends `horizonos.permission.HEADSET_CAMERA` + `android.hardware.camera2.any` (required=false) when Godot's Android **Camera** permission option is enabled. Camera2 capture needs a custom Android plugin / GDExtension. ([23], [7]) | **Not available** (no platform API). | **Not available (no wrapper)** `[Engine]`: plugin 5.2.1/CHANGES and API reference contain no `XR_PICO_camera_image` / `XR_EXT_future` implementation; would require a custom GDExtension calling the PICO OpenXR extension. ([7], [22]) | Not yet verified (no hardware attached) |
| **Depth data / environment depth** | **Officially supported** `[Vendor]/[Engine]`: `XR_META_environment_depth` via plugin (`OpenXRMetaEnvironmentDepthExtension`, `OpenXRMetaEnvironmentDepth` occlusion node; added 4.1.0 for Godot 4.5+, "fixed" in 4.3.1/5.0.0). Requires runtime permission `com.oculus.permission.USE_SCENE` (spatial data consent) and passthrough; minimum effective range ≈ 0.2 m; has a performance cost — start only when needed. Quest 3 / 3S only. ([38], [39], [40], [41]) | **Not available**: no depth sensor on PICO 4; no documented app-facing depth API. ([9], [12]) | **Experimental** `[Vendor]`: iToF depth camera exists (≈ 60° FOV, up to ≈ 3 m). App access documented only through **PICO Spatial SDK** (`SecureMR` `getDepthMap`: raw 128×160, FOV 90° V / 109° H; samples require PICO 4 Ultra OS ≥ 5.15.0) — proprietary SDK, no OpenXR/Godot plugin extension. PICO's "Environment Depth Extension (Preview)" Unity sample targets `swan` (Project Swan), not PICO 4 Ultra. ([42], [43], [44]) | Not yet verified (no hardware attached) |
| **Spatial anchors & persistence (platform)** | **Officially supported** `[Vendor]/[Engine]`: `OpenXRFbSpatialAnchorManager` (create/untrack/save/load anchors through `XR_FB_spatial_entity` + storage/query/mesh extensions) and `OpenXRFbSceneManager` (scene anchors / Scene API). Permissions added by plugin: `com.oculus.permission.USE_ANCHOR_API`, `com.oculus.permission.USE_SCENE`; sharing adds `IMPORT_EXPORT_IOT_MAP_DATA`. Anchors persist on-device; custom data must be saved by the app. ([45], [46], [25], [23]) | **Supported with restrictions** `[Vendor]/[Community]`: PICO Spatial Anchor supported on PICO 4 series (PICO OS ≥ 5.7.0 legacy docs; current PICO Unity SDK requires ≥ 5.13.0); runtime exposes `XR_BD_spatial_anchor` + `XR_BD_spatial_anchor_persistence` (community extension dump, OS 5.12.0S). **No Godot Vendors wrapper**; Khronos inventory lists `XR_BD_spatial_anchor` as unsupported by Godot. Plugin only adds `com.picovr.permission.SPATIAL_DATA` for the generic `spatial_entity` extension. ([47], [48], [49], [5], [23]) | **Officially supported (platform) / custom work in Godot** `[Vendor]`: PICO Spatial Anchor & Shared Spatial Anchor on PICO 4 Ultra series, PICO OS ≥ 5.11.0 (current docs; 5.14.0+ for SDK 3.x); OpenXR extensions `XR_BD_spatial_anchor`, `XR_BD_spatial_anchor_persistence`, `XR_PICO_spatial_anchor`, `XR_PICO_spatial_anchor_sharing` appear in PICO's native spec. **Not wrapped by Godot Vendors 5.2.1** → needs custom extension or vendor SDK. ([48], [37], [49], [7]) | Not yet verified (no hardware attached) |

---

## 4. Master matrix — USB, MIDI, audio

| Capability | Meta Quest 3 | PICO 4 | PICO 4 Ultra | Device-test status |
|---|---|---|---|---|
| **USB host / OTG (general)** | **Not yet verified** `[Vendor]`: Meta publishes no general USB-host/OTG guarantee for apps; its Android docs only describe USB networking (NCM) where the headset is the *device*. `android.hardware.usb.host` availability is not documented. `[Community]`: third-party apps use USB MIDI (PianoVision, djay); hub/OTG storage reports are mixed. ([50], [51], [52], [53], [54]) | **Supported with restrictions** `[Vendor]`: PICO 4 FAQ states the Type-C port output is limited to **USB 2.0 spec 500 mA**; devices needing more current require an external power source / docking-station adaptor. USB-C hubs & charging pass-through work per community reports. ([55], [56]) | **Not yet verified** `[Vendor]`: PICO does not document OTG/host current limits for PICO 4 Ultra in the sources reviewed; a retailer spec sheet claims "USB-C 3.0 OTG (adapter required)" (not a PICO statement). `[Community]`: PICO OS supports USB-C docks/hubs, USB 2/3 devices and charging through the dock (overpressure release notes describing PICO OS parity). ([57], [56]) | Not yet verified (no hardware attached) |
| **USB MIDI keyboards (class-compliant, `android.media.midi`)** | **Not yet verified** `[Community]`: strong third-party evidence only — PianoVision documents direct USB cable connection to Quest, and a walkthrough shows the Android prompt "allow … to access USB MIDI interface"; djay on Meta Quest advertises USB MIDI controllers. No Meta statement that `android.software.midi` / `MidiService` is enabled on Horizon OS. ([51], [58], [53]) | **Not yet verified** `[Community]`: PICO OS 5.12.0 added Bluetooth keyboard/mouse in Home Space; no PICO documentation or community report of `android.media.midi` USB MIDI on PICO 4 was found. Power limit (500 mA) applies. ([55], [59]) | **Not yet verified** `[Vendor]`: no PICO documentation or community report of USB MIDI on PICO 4 Ultra found. Treat as unknown until tested. | Not yet verified (no hardware attached) |
| **5-pin DIN via USB-MIDI interface** | **Not yet verified**: same class-compliant USB-MIDI path as above; adapters vary in power draw. `[Community]` tip: some cheap USB-C MIDI cables require MIDI IN ↔ MIDI OUT crossed. ([58]) | **Not yet verified**: use powered hub if adapter draws > 500 mA (PICO 4 FAQ). ([55]) | **Not yet verified**. | Not yet verified (no hardware attached) |
| **BLE MIDI** | **Not yet verified** `[Community]`: Android framework has BLE MIDI (`MidiManager.openBluetoothDevice`, see [MIDI_RESEARCH.md](MIDI_RESEARCH.md)), but Horizon OS support is undocumented. PianoVision's compatibility list states "The Quest doesn't support direct Bluetooth connections" and recommends a CME WIDI Bud Pro **USB** BLE dongle; PianoVision's V4 store text lists "Bluetooth MIDI" as a new Quest 3/3S feature (possibly via that dongle). Conflicting — must be tested. ([51], [60]) | **Not yet verified**: no vendor statement; see [MIDI_RESEARCH.md](MIDI_RESEARCH.md). | **Not yet verified**: no vendor statement; see [MIDI_RESEARCH.md](MIDI_RESEARCH.md). | Not yet verified (no hardware attached) |
| **Microphone input** | **Officially supported** `[Vendor]`: audio capture with runtime `android.permission.RECORD_AUDIO`; Meta AI can mute other apps' mic input while listening; default capture 48 kHz, mono, 32-bit on Horizon OS. ([61], [62]) | **Not yet verified**: dual microphones in hardware; PICO developer docs reviewed do not document third-party `AudioRecord`/`RECORD_AUDIO` routing or muting behaviour. ([9]) | **Not yet verified**: 4 microphones (spatial audio recording) in hardware; app-level mic capture not documented in the sources reviewed. ([12], [9]) | Not yet verified (no hardware attached) |
| **Audio output (hardware)** | **Officially supported** `[Vendor]`: built-in speakers; standard Android audio output. ([61]) | **Officially supported** `[Vendor]`: dual stereo speakers. ([9], [13]) | **Officially supported** `[Vendor]`: dual stereo speakers, Bluetooth 5.3; **no 3.5 mm headphone jack** `[Community]`. ([12], [9]) | Not yet verified (no hardware attached) |
| **Audio output latency** | **Not yet verified** `[Vendor]`: Meta publishes no audio-output latency figure for apps. Android's low-latency path (AAudio/Oboe: ~20 ms round-trip on phones following all recommendations) exists, but Godot on Android has historically used OpenSL ES with large buffers `[Community]`. Measure on device. ([63], [64]) | **Not yet verified**: no PICO figure; measure on device. | **Not yet verified**: no PICO figure; measure on device. | Not yet verified (no hardware attached) |

---

## 5. Permissions & manifest quick reference (verified against vendor docs + plugin source)

| Permission / feature | Quest 3 | PICO 4 | PICO 4 Ultra | Source |
|---|---|---|---|---|
| `android.permission.CAMERA` | Needed for PCA; Godot Android export option **Camera** adds it | n/a (no camera API) | Needed at runtime for `XR_PICO_camera_image` (declare manually) | [32], [35], [23] |
| `horizonos.permission.HEADSET_CAMERA` | Passthrough-camera-only runtime permission; plugin adds it automatically when Godot **Camera** permission is enabled | n/a | n/a | [32], [23] |
| `com.oculus.permission.HAND_TRACKING` + `oculus.software.handtracking` | Added by plugin when Hand Tracking extension is enabled | n/a | n/a | [24], [23] |
| `com.oculus.permission.USE_SCENE` | Depth API, Scene API, spatial entities; runtime spatial-data consent dialog | n/a | n/a | [40], [39], [23] |
| `com.oculus.permission.USE_ANCHOR_API` | Spatial anchors / scene anchors | n/a | n/a | [45], [25], [23] |
| `com.picovr.permission.SPATIAL_DATA` | n/a | Added by plugin when generic `spatial_entity` extension is enabled | Same | [23] |
| `com.picovr.permission.EYE_TRACKING` / `FACE_TRACKING` | n/a | Plugin adds when eye/face tracking selected | Same | [23] |
| `android.permission.RECORD_AUDIO` | Runtime microphone permission; Meta lists VOIP/mic use cases as review-requiring | Standard Android permission; vendor behaviour undocumented | Same | [61], [69], [71] |
| `android.permission.BLUETOOTH_SCAN` / `BLUETOOTH_CONNECT` | Required on Android 12+ to scan/connect BLE MIDI; not documented on Horizon OS | Same caveat | Same caveat | [70] |
| `android.software.midi`, `android.hardware.usb.host` | Declare with `required="false"` until verified; presence on Horizon OS/PICO OS not documented | Same | Same | [70], [72] |
| `horizonos.permission.AVATAR_CAMERA` | Avatar/selfie camera alternative to CAMERA | n/a | n/a | [50] |

---

## 6. Detailed notes (what is actually documented, and what is not)

### 6.1 Meta Quest 3 — Passthrough Camera API (PCA) `[Vendor]`
- **Prerequisites:** Horizon OS **v74+** (v76 public/store-eligible; v83 added 1280×1280 and the Unreal extension; v209 added 1728×1728 and dynamic metadata such as focus distance/exposure/sensor sensitivity). Quest 3, Quest 3S, Meta VR Glasses. Passthrough feature must be enabled. Using Camera2 for direct camera frames implies a minimum Horizon OS of v74 ([68]). ([32], [33], [34], [68])
- **Permissions:** either `android.permission.CAMERA` (passthrough **and** avatar camera) or `horizonos.permission.HEADSET_CAMERA` (passthrough only). Earlier docs (Apr 2025) said both are required; the current overview (Oct 2026) says *either*. Plugin 5.2.1 adds `HEADSET_CAMERA` when Godot's Camera permission is on. ([32], [33], [23])
- **Cameras & formats:** two forward RGB cameras (left = position 0, right = position 1). Internal format YUV420. Resolutions: **1280×960** (launch), **1280×1280** (v83+), **1728×1728** (max on Quest 3/3S, v209+); pick a concrete tested resolution or aspect ratio — do not auto-pick the maximum. ([32])
- **Performance (Meta-published):** image capture latency **20–40 ms**, GPU overhead **~1–2 %** per streamed camera, memory **~45 MB**, data rate **60 Hz**. ([32])
- **Known issues:** RGB channels may flip after first install on fresh v74 flash (reboot fixes); camera texture covers a smaller FOV than what the user sees in passthrough; parental Teen/Youth account restrictions are not applied to installs via the Meta VR Developer Hub app. ([32])
- **Privacy / distribution:** camera frames are **Device User Data** under Meta's Developer Data Use Policy; store apps using PCA are publishable since v76 after review. **No EU/region restriction was found** in the official PCA pages as of 2026-12-26 — region gating is still an open verification item for distribution. ([32], [34])
- **Not wrapped by Godot Vendors 5.2.1.** A custom Godot Android v2 plugin using Camera2 (or a GDExtension using CameraNDK) is required. Status for OpenPianoVR: **Not yet verified**.

### 6.2 PICO 4 Ultra — `XR_PICO_camera_image` `[Vendor]`
- **Requirements:** PICO 4 Ultra on **PICO OS 5.15.0+** (Project Swan: PICO OS 6); runtime permission `android.permission.CAMERA` (the runtime returns `XR_ERROR_PERMISSION_INSUFFICIENT` otherwise). ([35], [36], [37])
- **Extension shape:** instance extension, registered number 10034, revision 1, **not ratified**, depends on `XR_EXT_future`. Workflow: enumerate cameras → query capabilities → create camera device (async) → create capture session (async) → intrinsics/extrinsics → begin capture → acquire image → release. ([37])
- **Capabilities:** queried at runtime: resolution (`XrExtent2Di` list), format, data transfer type, camera model, FPS enum with **30 and 60** defined (`XR_CAMERA_IMAGE_FPS_30_PICO`, `…_60_PICO`). Camera type enum includes `XR_CAMERA_TYPE_PASSTHROUGH_COLOR_PICO`; camera IDs in PICO samples: `XR_CAMERA_ID_RGB_LEFT_PICO`, `XR_CAMERA_ID_RGB_RIGHT_PICO`. ([37], [36])
- **Resolution figures published by PICO?** The spec/docs publish no fixed resolution; `[Community]` measurements report 1280×960 at up to ~89 fps on PICO 4 Ultra (EgoKit, via Unidata). Treat as anecdotal until enumerated on device. ([65])
- **Godot status:** **Not available** in Vendors 5.2.1 — custom GDExtension required. ([7])

### 6.3 PICO 4 — camera images
`XR_PICO_camera_image` / `PXR_CameraImage` lists device models **PICO 4 Ultra and Project Swan only**. PICO 4 has one central RGB camera for see-through. **Not available** for apps unless PICO publishes otherwise. ([35])

### 6.4 Depth
- **Quest 3:** `XR_META_environment_depth`, spatial-data permission `USE_SCENE`, passthrough required, query `XrSystemEnvironmentDepthPropertiesMETA.supportsEnvironmentDepth` before use; the plugin wraps it (Godot 4.5+). Range limit ≈ 0.2 m. ([38], [40], [39])
- **PICO 4 Ultra:** iToF hardware; app access only via PICO Spatial SDK (`getDepthMap`, 128×160, 90° V / 109° H FOV; samples need OS ≥ 5.15.0). PICO's OpenXR "Environment Depth Extension (Preview)" sample is for `swan` (Project Swan / PICO OS 6), not PICO 4 Ultra. → **Experimental**, not usable from Godot without custom proprietary-SDK integration. ([42], [43], [44])
- **PICO 4:** no depth sensor → **Not available**.

### 6.5 Spatial anchors
- **Quest 3:** fully wrapped by plugin (`OpenXRFbSpatialAnchorManager`, `OpenXRFbSceneManager`). Anchor poses persist on the headset; app-specific data must be saved separately. ([45], [46])
- **PICO 4 / 4 Ultra:** supported by PICO (Unity SDK 3.x: PICO 4 series OS ≥ 5.13.0, PICO 4 Ultra OS ≥ 5.14.0; spatial anchors listed for PICO 4 series and PICO 4 Ultra, not Neo3). Runtime extensions are `XR_BD_spatial_anchor*` / `XR_PICO_spatial_anchor*`. Godot core/plugin does not expose them; the Khronos OpenXR Inventory lists no Godot client support for `XR_BD_spatial_anchor`. ([47], [48], [49], [37])

### 6.6 USB host, power, MIDI
- **PICO 4:** Type-C output limited to 500 mA (USB 2.0 spec); external power / docking station required for higher draw. ([55])
- **Quest 3:** Meta does not document general host-mode limits; USB MIDI works in third-party apps (see [MIDI_RESEARCH.md](MIDI_RESEARCH.md) for details and power guidance). ([51], [53])
- **PICO 4 Ultra:** no official statement found; treat USB MIDI/BLE MIDI as **Not yet verified**.

### 6.7 Audio
- **Quest 3:** mic capture documented (`RECORD_AUDIO`), 48 kHz mono 32-bit default; Meta AI can silence other apps' mic. ([61], [62])
- **Latency:** no vendor-published app audio-output latency for any of the three devices. Android's AAudio/Oboe guidance gives ~20 ms round-trip when all low-latency recommendations are followed (phone measurements); Godot's Android audio backend has been OpenSL ES-based with larger buffers per community reports and there is an open proposal to adopt Oboe. **Measure on each headset before making rhythm-game claims.** ([63], [64], [73])

---

## 7. Device-test status summary

| Capability group | Meta Quest 3 | PICO 4 | PICO 4 Ultra |
|---|---|---|---|
| OpenXR session + vendor loader (Godot 4.8 / Vendors 5.2.1) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |
| Hand tracking + frequency | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |
| Passthrough / camera frames / depth | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |
| Spatial anchors + persistence | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |
| USB host / USB MIDI / BLE MIDI | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |
| Microphone / audio latency | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) | Not yet verified (no hardware attached) |

---

## 8. Prototype verification plan

### 8.1 Common preconditions (all devices)
1. **Record the build:** Godot `4.8-stable` commit hash, `godotopenxrvendors` `5.2.1-stable` (checksum of the addon folder), export preset name, APK `versionName`/`versionCode`, JDK 17, Android SDK build-tools `36.1.0`, platform `android-36`. One export preset per vendor (Meta / PICO); **never** enable two vendors in one preset. ([20], [21], [22])
2. **Device prep:** enable Developer Mode + USB debugging; `adb devices` shows the headset; accept the debugging prompt in-headset.
3. **Raise the log buffer before launching** (default ring buffer drops early output): `adb logcat -G 32M`.
4. **Capture device facts to `logs/<device>_<date>/device.txt`:**
   `adb shell getprop ro.product.model`, `ro.build.id`, `ro.build.display.id`, `ro.build.fingerprint`, `ro.build.version.release`, `ro.build.version.sdk`, `ro.build.version.security_patch`, `ro.product.cpu.abi`; plus `adb shell pm list features | grep -E "midi|usb.host|vr"` and the vendor OS version from Settings.
5. **Capture logs:** `adb logcat -b all -v threadtime > logs/<device>_<date>/logcat.txt` (and for an app crash: `adb logcat -b all --uid=$(adb shell pm list packages -U | grep <pkg> | cut -d: -f2)`), plus `adb shell dumpsys package <pkg> > package.txt`.
6. **First-frame baseline:** record time from `am start` to first rendered frame and the OpenXR runtime line in the log (e.g. `OpenXR: Running on OpenXR runtime: …`).
7. **Test message set (MIDI):** Note On/Off on 3 channels, velocity 1/64/127, velocity-0 Note On, sustain CC64, sostenuto CC66, soft CC67, pitch-bend sweep, CC121/CC123, running-status stream, SysEx dump (> 64 bytes), rapid 88-key glissando, hot-unplug while notes + sustain are held.

### 8.2 Meta Quest 3 checklist
| # | Item | Procedure | Pass criteria | Log / artefact |
|---|---|---|---|---|
| Q1 | Export & launch | Export preset: Android, Gradle ✓, XR Mode OpenXR, **Meta XR Features** enabled, Quest 3 support ✓, Hand Tracking ✓, Passthrough ✓; minSdk 32, targetSdk 34, arm64-v8a. `adb install -r`, launch from library. | Reaches first frame; no crash; log shows OpenXR session begun and runtime string; `com.oculus.supportedDevices` contains `quest3`. | `logcat.txt`, `dumpsys package`, screenshot/cast |
| Q2 | OpenXR runtime & version | Read log lines for runtime name/version and enabled extensions; record Horizon OS version (Settings → System → Software update). | Runtime reported; Horizon OS ≥ v74 (PCA prerequisite) recorded. | `logcat.txt` |
| Q3 | Hand tracking | Enable hands, put controllers down; log joint timestamps for 60 s; repeat with FMM export option High. Check `adb logcat -e FMM`. | 2 hands × 26 joints tracked; default ≈ 30 Hz; FMM log `enabled: true; active: true` and processed FPS ≈ 60 (≈ 50 in 50 Hz regions per Meta). | `logcat_fmm.txt` |
| Q4 | Passthrough + projected passthrough | Enter passthrough (alpha blend); test projected passthrough geometry. | Real world visible, no black background, no session drop through 2 min. | screen capture |
| Q5 | Depth + spatial data permission | Trigger depth start; observe consent dialog; sample depth; CPU/GPU frame time with/without depth. | Permission dialog shown once; depth available; record frame-time delta. | `logcat.txt`, metrics |
| Q6 | Spatial anchors | Create anchor, save, `adb shell am force-stop`, relaunch, load; repeat after headset reboot. | Anchor restored at same pose (suggested tolerance ≤ 5 cm / ≤ 2°), UUID stable. | log + pose table |
| Q7 | Passthrough camera (only if Camera2 plugin spike exists; else defer) | Enumerate `CameraManager.cameraIdList`; pick IDs with `camera_source=0`; explicitly request 1280×960 (not max); capture 10 s; unplug-denied path. | 2 camera IDs (positions 0/1); runtime camera permission prompts appear; frames arrive; measured fps/latency recorded. | raw frame checksum, fps trace, `logcat.txt` |
| Q8 | USB MIDI | Attach class-compliant keyboard (USB-C→USB-B, or OTG + USB-MIDI DIN) directly, then via powered hub. Observe USB permission dialog. Run message set; unplug while notes held. | Device enumerated; all messages received; no stuck notes after unplug; reconnect restores stream; record hub/power setup and keyboard model. | `logcat.txt`, byte trace |
| Q9 | BLE MIDI | Scan for service UUID, `openBluetoothDevice`, send message set including SysEx. | Device connects and streams reliably for 10 min; if `android.software.midi` missing or API refuses → record `Not available`. | `logcat.txt` |
| Q10 | Mic / audio latency | Record 5 s mono via `RECORD_AUDIO`; play metronome click; loopback latency capture. | Audio captured; latency/jitter values recorded per [MIDI_RESEARCH.md](MIDI_RESEARCH.md) benchmark method. | WAV + timestamps |

### 8.3 PICO 4 checklist
| # | Item | Procedure | Pass criteria | Log / artefact |
|---|---|---|---|---|
| P1 | Export & launch | Export preset: Gradle ✓, XR Mode OpenXR, **PICO XR Features** enabled; record PICO OS version. | First frame reached; OpenXR session begun; runtime string logged. | `logcat.txt`, `device.txt` |
| P2 | Hand tracking | Enable hand tracking (plugin adds `handtracking=1`); run 60 s; rebuild with High-frequency (60 Hz) option. | Joints tracked; compare joint rate Low vs High; if High has no effect on PICO 4 → record `Not available` for 60 Hz on this device. | `logcat.txt` |
| P3 | Passthrough | Enable alpha-blend environment mode. | Real world visible; app stays in session. | screen capture |
| P4 | Spatial anchors | Only if a PICO anchor path is built (custom extension/vendor SDK); otherwise mark deferred. | Anchor create/persist/load round-trip succeeds. | log + pose table |
| P5 | USB host power | Attach keyboard directly (no hub), then through a powered USB-C hub with PD pass-through. | Enumerate directly; if not enumerated, record whether powered hub resolves it and note PICO 4's 500 mA port limit. | `logcat.txt`, hub model |
| P6 | USB MIDI | Same message set as Q8. | As Q8, or record `Not available`. | byte trace |
| P7 | BLE MIDI | Same as Q9. | As Q9, or record `Not available`. | `logcat.txt` |
| P8 | Mic / audio latency | Same as Q10. | Values recorded. | WAV + timestamps |

### 8.4 PICO 4 Ultra checklist
| # | Item | Procedure | Pass criteria | Log / artefact |
|---|---|---|---|---|
| U0 | Crash gate (issue #525) | First launch with **Foveation Eye Tracked OFF**; record PICO OS build (≥ 5.15.0 recommended). If crash: relaunch with option ON, capture tombstone, attach to issue #525. | Either clean launch, or reproducible tombstone captured with firmware build + plugin version. | full tombstone, `logcat.txt` |
| U1 | Export & launch | As P1 (PICO vendor preset, arm64). | First frame reached. | `logcat.txt` |
| U2 | Hand tracking + 60 Hz | Export with High frequency (60 Hz); verify `Hand_Tracking_HighFrequency=1` in merged manifest (`aapt dump xmltree`); confirm it cannot be toggled at runtime. | 60 Hz joint updates; behaviour after runtime toggle attempt recorded. | merged manifest, `logcat.txt` |
| U3 | Passthrough | As P3. | Real world visible. | screen capture |
| U4 | Camera image (deferred unless custom extension / native probe exists) | Native probe or GDExtension enabling `XR_PICO_camera_image` + `XR_EXT_future`: enumerate cameras, dump capabilities (resolution, FPS, format), request `CAMERA` at runtime, capture 10 s. | Left/right RGB cameras enumerated; capability dump recorded; frames acquired and released without leak. | capability JSON, `logcat.txt` |
| U5 | Spatial anchors | As P4. | Anchor create/persist/load round-trip succeeds. | log + pose table |
| U6 | USB host + USB MIDI | Direct + powered hub; same message set as Q8. | As Q8 or record `Not available`. | byte trace |
| U7 | BLE MIDI | Same as Q9. | As Q9 or record `Not available`. | `logcat.txt` |
| U8 | Mic / audio latency | Same as Q10. | Values recorded. | WAV + timestamps |

### 8.5 Blank result-record template
```yaml
record_id: ""                 # e.g. Q3-2027-01-15-001
date: ""                      # YYYY-MM-DD
tester: ""
headset:
  model: ""                   # e.g. Quest 3 / PICO 4 / PICO 4 Ultra (A9210)
  os_version: ""              # Horizon OS v… / PICO OS 5.15.x
  build_fingerprint: ""
  android_release_sdk: ""     # e.g. 14 / 34
  security_patch: ""
app:
  godot: "4.8-stable (<commit>)"
  vendors_plugin: "5.2.1-stable"
  export_preset: ""
  apk_version: ""
  renderer: ""                # mobile / compatibility
  xr_features: []             # e.g. [hand_tracking, passthrough, camera_permission]
capability_under_test: ""     # e.g. USB MIDI direct
peripherals: ""               # keyboard model, cable, hub, dongle, firmware
procedure_ref: ""             # e.g. checklist item Q8
result: "Not yet verified"    # Pass | Fail | Blocked | Not available | Not yet verified
observations: ""
metrics: {}                   # e.g. {latency_median_ms: , latency_p95_ms: , jitter_ms: , dropped_events: }
log_paths: []                 # logcat.txt, dumpsys, traces, media
issue_links: []
```

---

## 9. Other OpenXR devices (long-term, out of scope)

Not validated and not planned for the current milestone. The Khronos-loader path in the Vendors plugin (HTC Vive Wave, Magic Leap 2, Android XR, Lynx) is the future portability route, but every capability row above (hand tracking profiles, camera frames, depth, anchors, USB/MIDI) is vendor-specific and would need its own independently sourced matrix. **No support claims are made for any device outside Quest 3, PICO 4 and PICO 4 Ultra.**

---

## 10. Vendor SDK / proprietary components & licensing note

- **Godot OpenXR Vendors addon:** MIT, except vendor-specific folders: `meta/LICENSE-SDK` — *"Your use of this SDK or tool is subject to the Oculus SDK License Agreement"* (https://developer.oculus.com/licenses/oculussdk/), `meta/LICENSE-LOADER`, `pico/LICENSE` (Apache-2.0 in the 5.2.1 addon), `khronos/LICENSE`. Bundling the Meta vendor preset ships Meta-licensed SDK/loader artifacts. ([22], [74])
- **Meta Passthrough Camera API / Meta OpenXR SDK:** SDK and samples are subject to the Oculus SDK License Agreement; PCA images are Device User Data under the Developer Data Use Policy (store review, privacy disclosures). ([32], [74])
- **PICO:** the PICO vendor folder in the addon is Apache-2.0, but the **PICO native/OpenXR SDK spec, `XR_PICO_camera_image`, and PICO Spatial SDK (SecureMR depth)** are PICO-proprietary vendor SDKs with their own terms; none of these APIs are bundled in Vendors 5.2.1. ([37], [42], [22])
- Cross-reference: **`docs/LICENSE_AUDIT.md`** is the intended register for these obligations. **It was not present in `docs/` when this document was written (2026-12-26)**, so the items above are the inputs it must cover when created.

---

## 11. Surprises / risks to resolve early
1. **PICO 4 Ultra crash report #525** (plugin 5.1.0, Godot 4.6.3/4.7.2) is unresolved in the thread; PICO 4 Ultra launch is the single biggest platform risk until retested on Godot 4.8 + plugin 5.2.1. ([6])
2. **Plugin AAR vintage:** plugin 5.2.0 was rebuilt against the **Godot 4.6 Android library**; 5.2.1 shipped two days before Godot 4.8-stable. Gradle/Android-library compatibility with Godot 4.8 exports is declared (≥ 4.6) but unverified here. ([8], [7])
3. **Renderer guidance conflict:** Godot 4.8 Android XR docs still say Compatibility (OpenGL) renderer is "highly advisable for the time being", while plugin 5.2.0's setup wizard recommends Mobile for Godot 4.7+. Test both. ([21], [22])
4. **SDK-level mismatch:** Godot 4.8 defaults to targetSdk 36; Meta Store (non-2D apps) accepts only targetSdk 34 (min 29–34). Override per export preset. ([2], [15], [16])
5. **Camera APIs have no Godot path:** Quest 3 PCA and PICO 4 Ultra `XR_PICO_camera_image` both need custom native/Android code; PICO 4 has no camera API at all.
6. **MIDI is entirely unverified on all three headsets** (no official vendor statement for USB or BLE MIDI on any of them); see [MIDI_RESEARCH.md](MIDI_RESEARCH.md).

---

## 12. Sources (all accessed 2026-12-26)

1. Meta — Application Manifests for Release Builds (Android 14/SDK 34 since HOS v76; min/target SDK table): https://developers.meta.com/vr/resources/publish-mobile-manifest/
2. Meta — AOSP features on Horizon OS (updated 2026-12-07): https://developers.meta.com/vr/documentation/android-apps/features-overview/
3. Khronos — OpenXR conformant products: https://www.khronos.org/conformance/adopters/conformant-products/openxr
4. Meta — OpenXR Support (Khronos loader ≥ 1.0.34, OS v62+): https://developers.meta.com/vr/documentation/native/android/mobile-openxr/
5. crx's Pico Wiki (community) — Supported OpenXR extensions / PICO OS 5.12.0U OpenXR 1.1: https://pico.crx.moe/docs/pico-openxr/supported-extensions
6. Godot OpenXR Vendors issue #525 — PICO 4 Ultra SIGSEGV in XRRuntime: https://github.com/GodotVR/godot_openxr_vendors/issues/525
7. Godot OpenXR Vendors API reference (class list, 5.2.x docs): https://godotvr.github.io/godot_openxr_vendors/api/index.html
8. Godot OpenXR Vendors releases (5.2.0: "for Godot 4.6 and later only"; 5.2.1): https://github.com/GodotVR/godot_openxr_vendors/releases
9. VRAR Wiki (community) — Pico 4 / Pico 4 Ultra / PICO OS specs and Android base: https://vrarwiki.com/wiki/Pico_4 , https://vrarwiki.com/wiki/Pico_4_Ultra , https://vrarwiki.com/wiki/PICO_OS
10. ぴけっとガジェット (community) — PICO 4 OS 5.13.8.S update (Sept 2026): https://blog.pikegadge.com/pico-4-5-13-8-s-update/
11. stevessr blog (community) — PICO 4 Ultra build UKQ1.240321.001 / Android 14 / PICO OS 5.15.8: https://stevessr.eu.org/posts/pico4ultra-gms-play%E5%AE%8C%E6%95%B4%E6%95%99%E7%A8%8B/
12. PICO Developer — PICO devices (PICO 4 Ultra specs: 2× 32 MP color, 1× iToF, 4 tracking cameras, BT 5.3): https://developer-cn.picoxr.com/en/document/discover/xr-devices/
13. PICO — PICO 4 product specifications: https://www.picoxr.com/global/products/pico4/specs
14. iTechGuides (secondary) — PICO OS 6 / Project Swan availability: https://www.itechguides.com/an-inside-look-at-pico-os-6-the-shift-to-general-purpose-spatial-computing/
15. Godot 4.8 — EditorExportPlatformAndroid class reference: https://docs.godotengine.org/en/4.8/classes/class_editorexportplatformandroid.html
16. Godot 4.8-stable platform/android/java/app/config.gradle (minSdk 24, targetSdk 36, compileSdk 36, NDK 29.0.14206865): https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/app/config.gradle
17. Godot 4.8 release notes (2026-12-10): https://godotengine.org/releases/4.8/
18. Godot 4.8 download archive (4.8-stable, 10 Dec 2026): https://godotengine.org/download/archive/4.8-stable/
19. Godot Asset Library — Godot OpenXR Vendors plugin v5 5.2.1 (2026-12-08, Godot 4.6+): https://godotengine.org/asset-library/asset/5014
20. Godot 4.8 — Exporting for Android (SDK components, OpenJDK 17): https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html
21. Godot 4.8 — Deploying to Android (XR; one preset per vendor; renderer warning; plugin optional from 4.6): https://docs.godotengine.org/en/4.8/tutorials/xr/deploying_to_android.html
22. GodotVR/godot_openxr_vendors — CHANGES.md (release page mirror) and local `GodotOpenXRVendors_CHANGES.md` (5.2.1, license files): https://github.com/GodotVR/godot_openxr_vendors/blob/master/CHANGES.md
23. GodotVR/godot_openxr_vendors — export plugin sources (`meta_export_plugin.cpp`, `pico_export_plugin.cpp`, `export_plugin.cpp`, manifests) and installation docs: https://github.com/GodotVR/godot_openxr_vendors/tree/master/plugin/src/main/cpp/export , https://godotvr.github.io/godot_openxr_vendors/getting-started/installation.html
24. Meta — Enable Hand Tracking / Fast Motion Mode: https://developers.meta.com/vr/documentation/native/android/mobile-hand-tracking/ , https://developers.meta.com/vr/documentation/unity/fast-motion-mode/ , https://latest.developers.meta.com/horizon/design/hands-technology/
25. Godot OpenXR Vendors — Meta Hand Tracking manual: https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html
26. Meta OpenXR SDK samples (XrHandsFB, XrMicrogestures, XrHandTrackingWideMotionMode): https://github.com/meta-quest/meta-openxr-sdk
27. PICO Developer — Hand tracking (Unity OpenXR; requirements, PICO 4 Ultra-only extensions): https://developer.picoxr.com/document/unity-openxr/hand-tracking/
28. PICO Developer — Hand tracking (high-frequency 60 Hz, `Hand_Tracking_HighFrequency`, cannot disable at runtime): https://developer.picoxr.com/document/unity-openxr/hand-tracking/
29. Meta — Use Fast Motion Mode (limits, verification commands): https://developers.meta.com/vr/documentation/unity/fast-motion-mode/
30. Godot OpenXR Vendors — Meta Passthrough manual: https://godotvr.github.io/godot_openxr_vendors/manual/meta/passthrough.html
31. Godot OpenXR Vendors — Meta Passthrough source (reconstruction/projected passthrough, filters): https://github.com/GodotVR/godot_openxr_vendors/blob/master/docs/manual/meta/passthrough.rst
32. Meta — Passthrough Camera API overview (native, updated 2026-10-30; prerequisites, known issues, performance): https://developers.meta.com/vr/documentation/native/android/pca-native-overview/
33. Meta — Android Native Camera2 API (updated 2025-04-24; vendor tags, permissions): https://developers.meta.com/vr/documentation/native/android/pca-native-documentation/
34. Meta blog — Passthrough Camera API public release in v76 (2025-04-30): https://developers.meta.com/vr/blog/new-era-mixed-reality-passthrough-camera-api-machine-learning-computer-vision/
35. PICO Developer — Camera image data (user device), `PXR_CameraImage` requirements (PICO 4 Ultra 5.15.0+, Project Swan): https://developer.picoxr.com/document/unity/camera-image-data-management/
36. PICO Developer — `PXR_CameraImage` capability queries (FPS/resolution/format): https://developer.picoxr.com/document/unity/camera-image-data-management/
37. PICO — OpenXR 1.1.53 specification with PICO extensions, `XR_PICO_camera_image` (Native SDK 3.0.0): https://lf3-static.bytednsdoc.com/obj/eden-cn/sliheh7phbozbps/NativeSDK/3.0.0/NativeSdkSpec.html
38. Meta — OpenXR Depth API overview (`XR_META_environment_depth`, USE_SCENE, 0.2 m range): https://developers.meta.com/vr/documentation/native/android/mobile-depth/
39. Godot OpenXR Vendors — Meta Environment Depth manual: https://godotvr.github.io/godot_openxr_vendors/manual/meta/environment_depth.html
40. Meta — Spatial Data Permission (`com.oculus.permission.USE_SCENE`): https://developers.meta.com/vr/documentation/native/native-spatial-data-perm/
41. Meta — Depth API Overview (Unity; Quest 3/3S/VR Glasses only; passthrough required): https://developers.meta.com/vr/documentation/unity/unity-depthapi-overview/
42. PICO Spatial SDK — `getDepthMap` (SecureMR; 128×160, FOV 90° V / 109° H): https://developer.picoxr.com/spatial-api/6.3.4/spatialml/securemr/com.pico.spatial.ml.securemr/-pipeline/get-depth-map.html
43. Pico-Developer/SpatialML-Samples (PICO 4 Ultra, OS ≥ 5.15.0, NDK 25): https://github.com/Pico-Developer/SpatialML-Samples
44. Pico-Developer/PICO-Unity-SDK-Samples-CameraPack (Environment Depth Preview requires `swan`): https://github.com/Pico-Developer/PICO-Unity-SDK-Samples-CameraPack
45. Godot OpenXR Vendors — Meta Spatial Anchors manual: https://godotvr.github.io/godot_openxr_vendors/manual/meta/spatial_anchors.html
46. Godot OpenXR Vendors — Meta Scene Manager manual: https://godotvr.github.io/godot_openxr_vendors/manual/meta/scene_manager.html
47. PICO Developer — Hardware and software requirements (PICO Unity SDK 3.x: PICO 4 series 5.13.0; PICO 4 Ultra 5.14.0+; spatial anchors matrix): https://developer.picoxr.com/document/unity/hardware-and-software-requirements/
48. PICO Developer — Spatial Anchor (Unity OpenXR; PICO 4 Ultra 5.11.0+; persistence limits) and legacy Spatial Anchor page (PICO 4 series, OS 5.7.0+): https://developer.picoxr.com/document/unity-openxr/spatial-anchor/ , https://developer-cn.picoxr.com/document/unity/spatial-anchors/?v=2.5.0
49. Khronos OpenXR Inventory — Middleware Extension Support Report (`XR_BD_spatial_anchor` unsupported by Godot): https://github.khronos.org/OpenXR-Inventory/client_extension_support.html
50. Meta — AOSP features on Horizon OS (USB networking NCM; avatar camera): https://developers.meta.com/vr/documentation/android-apps/features-overview/
51. PianoVision — Keyboard compatibility list (USB, DIN, Bluetooth dongle; "Quest doesn't support direct Bluetooth connections"): https://www.pianovision.com/keyboard-compatibility-list/
52. "How to connect your MIDI keyboard to your VR head via a USBC/MIDI cable" (YouTube walkthrough; USB MIDI permission prompt on Quest 3): https://www.youtube.com/watch?v=buqWtf5bm8Y
53. Algoriddim Community — djay on Meta Quest (USB MIDI controllers, Quest 2/Pro/3/3S): https://community.algoriddim.com/t/announcement-algoriddim-launches-djay-app-on-meta-quest/31841
54. XDA Forums — USB OTG on Quest 3S (community, mixed results): https://xdaforums.com/t/has-anyone-got-usb-otg-working-so-used-a-ssd-drive-or-usb-stick-on-the-meta-quest-3s.4772954
55. PICO 4 FAQs (PDF; Type-C output limited to USB 2.0 500 mA; docking station adaptor): https://m.media-amazon.com/images/I/91cwo4uYlQL.pdf
56. overpressure/phoenix releases (community; PICO OS USB-C docks/hubs/charging behaviour parity): https://github.com/overpressure/phoenix/releases
57. MediaMarkt listing (retailer, not PICO) — PICO 4 Ultra "USB-C 3.0 OTG (adapter required)": https://www.mediamarkt.de/de/product/_pico-4-ultra-vr-headset-2946735.html
58. vrheaven (third-party) — Keyboards for PianoVision (hub/power notes): https://vrheaven.io/keyboards-for-pianovision/
59. PICO Community (official forum) — PICO 4 Ultra V5.12.0.U release notes (Bluetooth keyboard/mouse): https://bbs.picoxr.com/post/7425298180235722793
60. PianoVision on Meta Quest store listing ("Bluetooth MIDI" in V4): https://www.meta.com/experiences/pianovision/5271074762922599/
61. Meta — Audio (Horizon OS): audio capture, `RECORD_AUDIO`, Meta AI muting: https://developers.meta.com/vr/essentials/horizon-os-audio/
62. Meta — Meta Horizon OS Audio (Unreal; default microphone 48 kHz, mono, 32-bit; runtime muting): https://developers.meta.com/vr/documentation/unreal/platform-audio/
63. Android Developers — Low latency audio (Oboe/AAudio checklist; measured latencies): https://developer.android.google.cn/games/sdk/oboe/low-latency-audio
64. Godot Forum — Audio latency on Android devices (community, 2026; Godot 4.6 OpenSL ES latency; Oboe driver not merged): https://forum.godotengine.org/t/audio-latency-on-android-devices/134704 , https://github.com/godotengine/godot/pull/86776
65. Unidata blog (secondary; cites EgoKit measurement 1280×960 @ ~89 fps on PICO 4 Ultra): https://unidata.pro/blog/pico-4-ultra-for-egocentric-data-collection/
66. Godot 4.8 — GodotPlugin / Android plugins docs: https://docs.godotengine.org/en/4.8/tutorials/platform/android/android_plugin.html
67. Godot 4.8 — Exporting for Android / Gradle builds: https://docs.godotengine.org/en/4.8/tutorials/export/android_gradle_build.html
68. Meta — Requiring Minimum OS Versions (PCA implies HOS v74+): https://developers.meta.com/vr/documentation/android-apps/min-os-versions/
69. Meta — Review-requiring Android permissions (`RECORD_AUDIO` use cases): https://developers.meta.com/vr/resources/permissions-review-required/
70. Android Developers — `android.media.midi` package (BLE MIDI, permissions, transports): https://developer.android.com/reference/android/media/midi/package-summary
71. Android Developers — Request runtime permissions: https://developer.android.com/training/permissions/requesting
72. Android Developers — USB host overview (`android.hardware.usb.host`): https://developer.android.com/develop/connectivity/usb/host
73. Godot proposal #2358 — Replace the current audio driver with Oboe on Android (open): https://github.com/godotengine/godot-proposals/issues/2358
74. Godot OpenXR Vendors addon license files (local 5.2.1 addon): `meta/LICENSE-SDK` (Oculus SDK License Agreement, https://developer.oculus.com/licenses/oculussdk/), `meta/LICENSE-LOADER`, `pico/LICENSE`, `khronos/LICENSE`
