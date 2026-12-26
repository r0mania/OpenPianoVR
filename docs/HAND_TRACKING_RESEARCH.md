# Hand Tracking Research — OpenPianoVR

**Date:** 2026-12-26 · **Scope:** research only (no application code, no other files modified)
**Baselines verified for this report:** Godot **4.8-stable** (released 2026-12-10), Godot OpenXR Vendors **5.2.1-stable** (tag commit 2026-12-08, local copy at `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors`), OpenXR spec **1.1.65** (all registered extensions), OpenXR loader **1.1.63** / vendors **5.2.1-stable** (pinned in Godot 4.8 `config.gradle`), Khronos OpenXR-Inventory snapshot (repo HEAD 2026-12-15).

**Evidence legend:** ✅ verified against the linked primary source (or local plugin source/binaries) · ⚠️ partially verified / secondary source only · ❌ not verified (assumption or unconfirmed claim).

> **Cross-reference:** `docs/PLATFORM_COMPATIBILITY_MATRIX.md` was created in parallel by another researcher during this research wave and exists in `docs/` as of 2026-12-26 (it did not exist when this research started). Its hand-tracking section (§2) and this document independently agree on the vendor-documented capabilities below; its app-level device-test status is "Not yet verified (no hardware attached)" for every row, which matches the unverified items here. Where the matrix relies on community-only sources (e.g. `XR_PICO_hand_tracking` via crx's Pico Wiki, PICO 4 Ultra runtime crash issue #525), this document keeps those marked as community/unverified.

---

## 1. Key findings

1. `XR_EXT_hand_tracking` (ratified, rev 4) defines **26 joints per hand** (palm, wrist, 4 thumb joints, 5 joints × 4 fingers) with per-joint pose, **radius in metres**, optional velocities and validity/tracked bits — but **no scalar confidence field** and no piano/contact semantics. [Spec §12.41](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_tracking)
2. "Aim" vs "grip": the core hand-interaction profile (`XR_EXT_hand_interaction`) defines `aim`, `grip`, `pinch_ext` and `poke_ext` poses; `XR_FB_hand_tracking_aim` adds a separate `aimPose` plus per-finger pinch strengths (0–1) and discrete pinch flags. These are gesture/pointer abstractions, **not** key-press measurements. [Spec §12.39](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_interaction) · [§12.121](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_FB_hand_tracking_aim)
3. Meta vendor layer (Quest 3 runtime, per Khronos OpenXR-Inventory): hand mesh, capsules, aim, data source, motion range, microgestures, frequency hint, unextrapolated poses, wide-motion mode and simultaneous hands + controllers are all advertised. Godot OpenXR Vendors 5.2.1 wraps mesh, capsules, aim and simultaneous hands/controllers; microgestures are handled by Godot 4.8's action-map integration. [Inventory](https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html) · [Plugin 5.2.1 source](https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable)
4. PICO 4 / PICO 4 Ultra advertise `XR_EXT_hand_tracking` (PICO 4 Ultra also `XR_EXT_hand_interaction`); **no `XR_PICO_*` hand-tracking extension was found** in PICO's OpenXR 1.1.53 spec copy or the Khronos inventory. PICO adds platform controls instead (Hands Only vs Controller And Hands; high-frequency 60 Hz mode via manifest meta-data). [PICO spec copy](https://lf3-static.bytednsdoc.com/obj/eden-cn/sliheh7phbozbps/NativeSDK/3.0.0/NativeSdkSpec.html) · [Khronos inventory JSON](https://github.com/KhronosGroup/OpenXR-Inventory/tree/main/runtimes)
5. Godot 4.8 core gives `XRNode3D` + `XRHandModifier3D` + `XRHandTracker` on the Godot Humanoid skeleton; it requests only `XR_EXT_hand_tracking`, `XR_EXT_hand_joints_motion_range` and optionally `XR_EXT_hand_tracking_data_source` (plus `XR_EXT_hand_interaction` + `XR_META_hand_tracking_microgestures` when the hand-interaction profile setting is enabled). Vendor hand features require the addon.
6. Godot 4.8 requests the hand-interaction profile **and microgestures together** when `xr/openxr/extensions/hand_interaction_profile` is on; both must be supported for the request to succeed. Unverified whether every OpenXR runtime tolerates the combined request when microgestures is absent.
7. MediaPipe Hand Landmarker (Apache-2.0 code and model card) yields 21 landmarks, world landmarks in metres, handedness score `[0,1]`, runs in IMAGE/VIDEO/LIVE_STREAM modes, and reports 17.12 ms CPU / 12.27 ms GPU on Pixel 6 for the full model. It is **not** built into Godot and needs raw camera frames, which neither Godot 4.8 nor the vendors plugin exposes on standalone headsets.
8. Published accuracy evidence is for Quest 2 on-device hand tracking with a motion-capture ground truth: **1.1 cm mean fingertip error, 9.6° mean finger joint-angle error, 45.0 ms delay**; peripheral targets ~1.3 cm vs ~0.79 cm central. Equivalent Quest 3 / PICO 4 / PICO 4 Ultra hand-tracking numbers were **not found**. ([Abdlkarim et al., Behav Res Methods 2023/2024](https://pmc.ncbi.nlm.nih.gov/articles/PMC10830632/))
9. Piano demands 10 independently tracked fingertips with per-finger validity, contact attribution to 88 keys, two simultaneous hands and graceful behaviour under self-occlusion, hand crossing and tracking loss. OpenXR joint data is the only low-latency source that works on all three targets without camera permissions; camera CV is an optional verification/fallback layer.
10. The biggest open risks are runtime-dependent data quality (latency, occlusion, hand crossing), lack of confidence semantics in OpenXR, and no on-device evidence yet for Godot 4.8 + plugin 5.2.1 on Quest 3 / PICO 4 / PICO 4 Ultra.

---

## 2. OpenXR hand tracking standard

### 2.1 `XR_EXT_hand_tracking` (instance extension, ratified, rev 4, ext #52)

Source: [OpenXR 1.1.65 spec §12.41](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_tracking) and [§12.41.6 joint conventions](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#convention-of-hand-joints). ✅

- **Capability query:** `XrSystemHandTrackingPropertiesEXT { supportsHandTracking }` via `xrGetSystemProperties`; if false, `xrCreateHandTrackerEXT` must return `XR_ERROR_FEATURE_UNSUPPORTED`.
- **Handles:** separate `XrHandTrackerEXT` per hand (`XR_HAND_LEFT_EXT` / `XR_HAND_RIGHT_EXT`), created explicitly by the app; handedness is fixed at tracker creation.
- **Joint count:** `XR_HAND_JOINT_COUNT_EXT = 26`. `XrHandJointEXT` order (indices 0–25):

| Joints | Indices | Notes |
|---|---|---|
| Palm, Wrist | 0–1 | Palm sits at centre of middle-finger metacarpal (not the grip pose) |
| Thumb: metacarpal, proximal, distal, tip | 2–5 | 4 joints |
| Index / Middle / Ring / Little: metacarpal, proximal, intermediate, distal, tip | 6–10 / 11–15 / 16–20 / 21–25 | 5 joints each; tip joints are 10, 15, 20, 25 |

- **Joint pose:** `XrHandJointLocationEXT { location (XrSpaceLocation), radius }`. `radius` is the distance from joint to skin **in metres**; the spec explicitly suggests sphere-vs-world tests using the joint radius (useful for fingertip–key contact heuristics).
- **Orientation convention:** +Z is parallel to the bone and points away from the fingertip; +Y points out of the back of the hand/nail; +X completes the right-handed frame. Wrist/palm frames are individually defined in §12.41.6.
- **Validity:** `XrHandJointLocationsEXT { isActive, jointCount, jointLocations }`. If `isActive == true`, **all** joints have `POSITION_VALID` and `ORIENTATION_VALID`, but individual joints may be **untracked** (`POSITION_TRACKED` / `ORIENTATION_TRACKED` unset). If `isActive == false`, no joint has valid position or orientation.
- **Velocities (optional):** chain `XrHandJointVelocitiesEXT` into `XrHandJointLocationsEXT.next` to receive linear (m/s) and angular velocities with `XR_SPACE_VELOCITY_LINEAR_VALID_BIT` / `ANGULAR_VALID_BIT` per joint.
- **What is NOT in the core extension:** no confidence scalar, no per-joint confidence, no handedness confidence, no gesture recognition, no contact/pressure, no notion of keyboard or finger-to-key mapping, and no guarantee about tracking volume, update rate or latency. The spec only enforces active/untracked semantics. ❌ (searched spec §12.41; no such members exist).

### 2.2 Related core and vendor extensions (verified names and dependencies)

All names below were checked in the [OpenXR 1.1.65 spec](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html) and, where noted, in the PICO-hosted spec copy.

| Extension | Type / status | Depends on | What it adds for OpenPianoVR |
|---|---|---|---|
| [`XR_EXT_hand_tracking`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_tracking) | Instance, ratified rev 4 (#52) | OpenXR 1.0 | 26 joints + radii + optional velocities |
| [`XR_EXT_hand_joints_motion_range`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_joints_motion_range) | Instance, ratified rev 1 (#81) | `XR_EXT_hand_tracking` | Choose UNOBSTRUCTED vs CONFORMING_TO_CONTROLLER joints; meaningful when hands are inferred from controllers |
| [`XR_EXT_hand_tracking_data_source`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_tracking_data_source) | Instance, ratified rev 1 (#429) | `XR_EXT_hand_tracking` | Request/query data source: `UNOBSTRUCTED` (optical/gloves/mocap) vs `CONTROLLER` (inferred from held controller) |
| [`XR_EXT_hand_interaction`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_hand_interaction) | Instance, ratified rev 2 (#303) | OpenXR 1.0, interacts with `XR_EXT_palm_pose` | Action poses `aim`, `grip`, `pinch_ext`, `poke_ext`; profile `/interaction_profiles/ext/hand_interaction_ext`; pinch/grasp/aim-activate inputs |
| [`XR_EXT_uuid`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_uuid) | Instance, promoted to OpenXR 1.1 (#300) | OpenXR 1.0 | 128-bit UUID type; not hand-specific; plugin 5.2.0 added Uuid↔String conversions |
| [`XR_EXT_aosp_hand_tracking_permission`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_EXT_aosp_hand_tracking_permission) | Instance, not ratified rev 1 (#841), 2025-07-03 | OpenXR 1.0 | Standardises `org.khronos.openxr.permission.ACCESS_DETAILED_HAND_DATA` on AOSP-based runtimes; relevance to Quest/PICO not verified |
| [`XR_FB_hand_tracking_aim`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_FB_hand_tracking_aim) | Instance, not ratified rev 2 (#112) | `XR_EXT_hand_tracking` | `XrHandTrackingAimStateFB`: status bitmask (VALID, COMPUTED, per-finger PINCHING, SYSTEM_GESTURE, DOMINANT_HAND, MENU_PRESSED), `aimPose`, pinch strength 0–1 for index/middle/ring/little |
| [`XR_FB_hand_tracking_capsules`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_FB_hand_tracking_capsules) | Instance, not ratified rev 3 (#113) | `XR_EXT_hand_tracking` | 19 collision capsules (2 points + radius + driving joint) per hand |
| [`XR_FB_hand_tracking_mesh`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_FB_hand_tracking_mesh) | Instance, not ratified rev 3 (#111) | `XR_EXT_hand_tracking` | Runtime-provided skinned hand mesh (bind poses, joint radii/parents, vertices, normals, UVs, skin indices/weights) and requested joint scale |
| [`XR_FB_passthrough_keyboard_hands`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_FB_passthrough_keyboard_hands) | Instance, not ratified rev 2 (#204) | `XR_FB_passthrough` | Passthrough hand presence over a tracked keyboard (one hand pair only); rendering aid, not tracking data |
| [`XR_META_simultaneous_hands_and_controllers`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_META_simultaneous_hands_and_controllers) | Instance, not ratified rev 1 (#533), 2025-05-07 | OpenXR 1.0 | Capability query + resume/pause control for tracking hands and controllers at the same time (starts paused) |
| [`XR_META_hand_tracking_microgestures`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_META_hand_tracking_microgestures) | Instance, not ratified rev 1 (#253), 2024-09-03 | `XR_EXT_hand_interaction` | Action-system booleans: `swipe_left/right/forward/backward_meta/click`, `tap_thumb_meta/click` on the hand interaction profile |
| [`XR_META_hand_tracking_frequency_hint`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_META_hand_tracking_frequency_hint) | Instance, not ratified rev 1 (#695), 2025-09-30 | `XR_EXT_hand_tracking` | `xrSetHandTrackingFrequencyHintMETA` — a hint only; runtime may ignore or change rate at any time |
| [`XR_META_hand_tracking_unextrapolated_poses`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_META_hand_tracking_unextrapolated_poses) | Instance, not ratified rev 1 (#694), 2025-09-30 | `XR_EXT_hand_tracking` | Request latest computed hand poses without temporal extrapolation, plus capture-time info, for app-side prediction |
| [`XR_META_hand_tracking_wide_motion_mode2`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_META_hand_tracking_wide_motion_mode2) | Instance, not ratified rev 1 (#696), 2025-09-30 | `XR_EXT_hand_tracking`, `XR_EXT_hand_tracking_data_source` | Data source `XR_HAND_TRACKING_DATA_SOURCE_UNOBSTRUCTED_WIDE_MOTION_META` (= 1000695000): inferred poses when hands are outside camera view; spec warns quality/accuracy **may be reduced** |
| [`XR_MSFT_hand_tracking_mesh`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_MSFT_hand_tracking_mesh) | Instance, not ratified | `XR_EXT_hand_tracking` | Microsoft mesh/scale extension (HoloLens lineage); not in Quest/PICO inventory |
| [`XR_ULTRALEAP_hand_tracking_forearm`](https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html#XR_ULTRALEAP_hand_tracking_forearm) | Instance, not ratified rev 1 (#150) | `XR_EXT_hand_tracking` | Adds an elbow joint (27-joint set); not in Quest/PICO inventory |

### 2.3 Runtime support evidence (Khronos OpenXR-Inventory, snapshot 2026-12-15) ⚠️

The [OpenXR-Inventory](https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html) runtime JSONs ([repo](https://github.com/KhronosGroup/OpenXR-Inventory/tree/main/runtimes)) list runtime-reported extensions; they are community-maintained snapshots, not a vendor guarantee.

| Capability / extension | Meta Quest 3 (Mobile), Oculus 205.206.0 | PICO 4 / Neo3 | PICO 4 Ultra | PICO Project Swan |
|---|---|---|---|---|
| `XR_EXT_hand_tracking` | ✅ listed | ✅ listed | ✅ listed | ✅ listed |
| `XR_EXT_hand_joints_motion_range`, `..._data_source` | ✅ / ✅ | — / — | — / — | — / — |
| `XR_EXT_hand_interaction` | ✅ | — | ✅ | ✅ |
| `XR_FB_hand_tracking_aim` / `_capsules` / `_mesh` | ✅ / ✅ / ✅ | — | — | — |
| `XR_META_hand_tracking_microgestures`, `_frequency_hint`, `_unextrapolated_poses`, `_wide_motion_mode2` | ✅ all listed | — | — | — |
| `XR_META_simultaneous_hands_and_controllers` | ✅ listed | — | — | — |
| `XR_MSFT_hand_interaction` | ✅ listed | — | — | — |

❌ Not verified: actual on-device behaviour, update rate and latency on Quest 3, PICO 4, PICO 4 Ultra (PICO 4/4 Ultra lists are sparse; absence in the inventory does not prove a runtime lacks a feature). No `XR_PICO_hand_tracking` extension appears in the PICO spec copy, the inventory or PICO developer docs read here; a third-party wiki ([crx's Pico Wiki](https://pico.crx.moe/docs/pico-openxr/supported-extensions), also cited as community evidence in `PLATFORM_COMPATIBILITY_MATRIX.md`) mentions `XR_PICO_hand_tracking`, which is **unconfirmed** and should not be designed against.

**Meta Fast Motion Mode (FMM) — verified from Meta docs (updated 2026-12-18):** the default hand-tracking mode is recommended for most apps; FMM (manifest `com.oculus.handtracking.frequency` = HIGH, exposed as "Low/High" in plugin 5.2.1's `meta_xr_features/hand_tracking_frequency`) improves tracking of fast movements for fitness/rhythm apps, but Meta warns it **may increase jitter, impacting high-accuracy interactions like direct touch or typing**, regresses in low light, cannot be combined with Multimodal, and disables the Dynamic Object Tracker (which backs MRUK keyboard tracking). On-device check: `adb logcat -e FMM` (expect `enabled: true; active: true`) and camera FPS ≈ 60 Hz (≈50 Hz in 50 Hz mains regions). Unity exposes `OVRPlugin.RequestFastMotionMode()`; the OpenXR route is `XR_META_hand_tracking_frequency_hint`. ([Meta FMM](https://developers.meta.com/vr/documentation/unity/fast-motion-mode/)) ✅ — direct implication for piano: high-rate mode is not automatically better when key-contact precision matters; test both.

### 2.4 Limitations of the OpenXR hand model for piano

- **No confidence:** only `isActive`, per-joint valid/tracked bits, optional velocity-valid bits; pinch strength/status flags exist only via `XR_FB_hand_tracking_aim` (Meta). Any confidence score must be derived (temporal continuity, radius sanity, velocity spikes, contact-zone proximity). ✅ per spec
- **Inferred hands look like real data:** when the runtime emulates hand joints from a held controller, joints are still returned; `XR_EXT_hand_tracking_data_source` and Godot's `hand_tracking_source` distinguish `UNOBSTRUCTED` vs `CONTROLLER`, but not every runtime reports it (not listed for PICO 4/Ultra in the inventory).
- **Wide-motion inference is lower quality:** `wide_motion_mode2` poses can be inferred from body motion/history; the spec says accuracy may be reduced. Suitable for visual continuity, not for key-press judgement.
- **Gesture abstractions are not piano measurements:** pinch/grasp/poke/aim are coarse and typically thumb–index oriented; they do not expose independent 10-finger pressure or key contact.
- **Simultaneous hands + controllers:** opt-in and starts paused; whether the runtime switches profiles per hand when a controller is picked up must be tested on device.
- **No tracking-volume contract:** no guarantee that hands near lap/desk/keyboard height remain in the tracking frustum, nor that rapid two-hand passages are tracked without loss.

---

## 3. Godot 4.8 and Godot OpenXR Vendors 5.2.1

### 3.1 Godot 4.8 core (verified from docs and 4.8-stable source)

- Release: **Godot 4.8-stable, 2026-12-10** ([release page](https://godotengine.org/releases/4.8/)); 4.8's Android `config.gradle` pins `openxrLoaderVersion: '1.1.63'` and `openxrVendorsVersion: '5.2.1-stable'` ([config.gradle](https://raw.githubusercontent.com/godotengine/godot/4.8-stable/platform/android/java/app/config.gradle)).
- **Project settings:** hand tracking must be enabled in `xr/openxr/extensions/hand_tracking` (disabled by default per the [Godot OpenXR hand tracking tutorial](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_hand_tracking.html)); optional `hand_tracking_unobstructed_data_source` / `hand_tracking_controller_data_source` control `XR_EXT_hand_tracking_data_source` requests; `xr/openxr/extensions/hand_interaction_profile` enables the hand-interaction profile ([openxr_hand_tracking_extension.cpp](https://raw.githubusercontent.com/godotengine/godot/4.8-stable/modules/openxr/extensions/openxr_hand_tracking_extension.cpp), [openxr_hand_interaction_extension.cpp](https://raw.githubusercontent.com/godotengine/godot/4.8-stable/modules/openxr/extensions/openxr_hand_interaction_extension.cpp)).
- **Extensions requested by core:** `XR_EXT_hand_tracking`, `XR_EXT_hand_joints_motion_range`, conditionally `XR_EXT_hand_tracking_data_source`; with the interaction profile setting, `XR_EXT_hand_interaction` **and** `XR_META_hand_tracking_microgestures` are both requested and both must be available (`bool available` shared). No `XR_FB_*`, `XR_META_*` hand mesh/aim/frequency APIs in core.
- **Node stack** ([tutorial](https://docs.godotengine.org/en/stable/tutorials/xr/openxr_hand_tracking.html), [XRNode3D](https://docs.godotengine.org/en/stable/classes/class_xrnode3d.html), [XRHandModifier3D](https://docs.godotengine.org/en/stable/classes/class_xrhandmodifier3d.html), [XRHandTracker](https://docs.godotengine.org/en/stable/classes/class_xrhandtracker.html)):
  - `XRNode3D` under `XROrigin3D`, `tracker = /user/hand_tracker/left|right`, `pose = default`, `show_when_tracked`, signal `tracking_changed(tracking)`.
  - `XRHandModifier3D` (inherits `SkeletonModifier3D`) under the hand `Skeleton3D`, `hand_tracker = /user/hand_tracker/left|right`, `bone_update = FULL | ROTATION_ONLY`; humanoid bone layout with optional tip bones. (`OpenXRHand` is **deprecated** in 4.8 in favour of `XRHandModifier3D` — [class_openxrhand](https://docs.godotengine.org/en/stable/classes/class_openxrhand.html).)
  - `XRHandTracker` (via `XRServer.get_tracker`): `has_tracking_data`, `hand_tracking_source` (`UNKNOWN`, `UNOBSTRUCTED`, `CONTROLLER`, `NOT_TRACKED`), per-joint `get_hand_joint_transform`, `get_hand_joint_radius`, `get_hand_joint_flags` (ORIENTATION/POSITION/LINEAR_VELOCITY/ANGULAR_VELOCITY × VALID/TRACKED), linear/angular velocity getters and setters, 26-value `HandJoint` enum.
  - Hand interaction profiles (EXT, MSFT, HTC, simple controller) are configured through the XR action map; Godot docs note Meta natively supports the Microsoft hand interaction profile but not over Meta Link.

### 3.2 Godot OpenXR Vendors 5.2.1-stable (2026-12-08; compatibility minimum Godot 4.6)

Verified from the cloned tag, local addon (`GodotOpenXRVendors_CHANGES.md`, `plugin.gdextension`, `.bin` symbol strings) and [plugin docs](https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html).

| Area | What 5.2.1 provides | Evidence |
|---|---|---|
| Meta hand mesh | `OpenXRFbHandTrackingMesh` (inherits `Skeleton3D`; members `hand`, `material`, `use_scale_override`, `scale_override`; signals `openxr_fb_hand_tracking_mesh_ready`, `openxr_fb_hand_tracking_mesh_unavailable`; parent `XRNode3D` + child `XRHandModifier3D` per [Meta Hand Tracking docs](https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html)) | docs + `doc_classes/OpenXRFbHandTrackingMesh.xml` + binary class symbols |
| Meta capsules | `OpenXRFbHandTrackingCapsulesExtension` singleton (`get_hand_capsule_count/joint/transform/radius/height`, 19 capsules) | docs + binary symbols |
| Meta aim | `OpenXRFbHandTrackingAimExtension`; trackers `/user/fbhandaim/left|right` usable with `XRController3D`; signals `input_float_changed` (`index/middle/ring/little_pinch_strength`) and `button_pressed`/`button_released` (`index_pinch`, …, `menu_pressed`) | docs + sample `meta-hand-tracking-sample` |
| Meta simultaneous hands/controllers | `OpenXRMetaSimultaneousHandsAndControllersExtension` (implemented 4.2.0; setting `xr/openxr/extensions/meta/simultaneous_hands_and_controllers`) | CHANGES + plugin source |
| Meta microgestures | Action-map bindings (`swipe_left/right/forward/backward_meta/click`, `tap_thumb_meta/click`) in `samples/meta-hand-tracking-sample`; runtime support via Godot 4.8 interaction-profile setting | sample `openxr_action_map.tres` |
| Meta export/manifest | `meta_xr_features/hand_tracking` (Optional/Required → `com.oculus.permission.HAND_TRACKING`, `oculus.software.handtracking`), `meta_xr_features/hand_tracking_frequency` (Low/High → `com.oculus.handtracking.frequency`, version V2.0) | `meta_export_plugin.cpp` @5.2.1 |
| PICO export/manifest | `pico_xr_features/hand_tracking` (Low frequency:1, High frequency (60Hz):2 → `<meta-data android:name="handtracking" android:value="1"/>`, high adds `Hand_Tracking_HighFrequency=1`) | `pico_export_plugin.cpp` @5.2.1 |
| PICO docs | No PICO manual page in the plugin docs; PICO support is Godot's `XR_EXT_hand_tracking` + these manifest flags | repo docs tree |
| Camera access | **None.** Plugin 5.2.1 has no camera-image extension/node; only Android XR `OpenXRAndroidPassthroughCameraStateExtension`, Meta environment depth, and a Meta export option `permissions/camera` adding `horizonos.permission.HEADSET_CAMERA` + `android.hardware.camera2.any` | grep of plugin source/binary strings |

5.2.0 (predecessor) updated OpenXR to 1.1.63, moved to godot-cpp v10.0-stable and recommends the Mobile renderer in the setup wizard on Godot 4.7+; 5.2.1 only improves hybrid-app detection ([CHANGES](https://github.com/GodotVR/godot_openxr_vendors/blob/5.2.1-stable/CHANGES.md)).

### 3.3 What is still custom work in Godot

- No built-in per-joint confidence, key mapping, finger tracking/press logic, or hand-crossing identity management in Godot or the plugin — application code must implement state machines over `XRHandTracker`.
- Access to Meta's 2025 extensions (`frequency_hint`, `unextrapolated_poses`, `wide_motion_mode2`) is **not implemented** in Godot 4.8 or plugin 5.2.1 (verified by source/binary grep). Would need a custom GDExtension.
- `XR_EXT_hand_tracking_data_source` is requested by Godot only when the unobstructed/controller data-source settings are enabled; confirm on device that PICO 4 Ultra reports a source rather than `UNKNOWN`.

---

## 4. MediaPipe Hand Landmarker / Handedness (comparison candidate)

Sources: [MediaPipe Hand Landmarker guide](https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker), [MediaPipe Hands paper — Zhang et al., CVPR Workshops 2020, arXiv:2006.10214](https://arxiv.org/abs/2006.10214), [MediaPipe LICENSE (Apache-2.0)](https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE), [HandLandmarker model card (Apache-2.0, last modified 2026-11-19)](https://huggingface.co/litert-community/MediaPipe-HandLandmarker-Full).

- **Pipeline:** palm detection model (192×192 / 224×224) + hand landmark model; in VIDEO/LIVE_STREAM the landmark model's bounding box localises the hand in the next frame and palm detection only re-runs when presence drops or tracking fails. Paper trained the landmark model on ~30K real-world images plus rendered synthetic hands.
- **Outputs:** `landmarks` = 21 normalised `(x, y, z)` with `z` relative depth (wrist origin); `worldLandmarks` = 21 points in **metres** with origin at the hand's geometric centre; `handedness` = Left/Right **score in `[0,1]`** per detected hand (subject's hands; mirrored input inverts labels). No per-landmark confidence is exposed.
- **21 landmarks:** 0 WRIST; 1 THUMB_CMC, 2 THUMB_MCP, 3 THUMB_IP, 4 THUMB_TIP; 5–8 INDEX (MCP, PIP, DIP, TIP); 9–12 MIDDLE; 13–16 RING; 17–20 PINKY. Compared with OpenXR's 26 joints: no palm, no wrist-separate metacarpals for fingers 2–5 (metacarpals only for thumb, MCP is the first finger joint), one fewer joint on each non-thumb finger.
- **Options:** `numHands` (default **1** — must be set to 2), `minHandDetectionConfidence` 0.5, `minHandPresenceConfidence` 0.5, `minTrackingConfidence` 0.5.
- **Running modes:** IMAGE (stateless), VIDEO (every frame, monotonic timestamps), LIVE_STREAM (async callback, drops frames when busy).
- **Platforms in docs:** Android, Web, Python, iOS/macOS, Flutter (plus C++ in the MediaPipe repo). ❌ No Godot binding, no built-in link from Godot XR to camera frames.
- **Published latency:** HandLandmarker (full, float16 bundle) on Pixel 6: **17.12 ms CPU / 12.27 ms GPU** (task benchmark in docs). Not a standalone-headset number; Quest 3 / PICO 4 / PICO 4 Ultra benchmarks are ❌ not verified.
- **Licensing:** MediaPipe repo Apache-2.0; Litert model bundle card declares `apache-2.0`. No non-commercial restriction found; verify model card terms at redistribution time.

| Dimension | OpenXR native hand tracking (Godot 4.8 + Vendors 5.2.1) | MediaPipe Hand Landmarker (custom integration) |
|---|---|---|
| Joints | 26 incl. palm, metacarpals, radii | 21 landmarks, no radii, no palm joint |
| Coordinate space | 3D poses in tracking space (metres) | 2D normalised + relative 3D world landmarks (metres, wrist/hand-centre origin) |
| Confidence | `isActive` + per-joint valid/tracked bits; FB aim status/pinch strength (Meta only) | Handedness score + presence/detection threshold (on-demand palm detection); no per-landmark score |
| Input needed | Runtime tracking (no camera permission, no image access) | Raw RGB frames from passthrough camera + CPU/GPU inference |
| Latency | Runtime dependent; Quest 2 study 45 ms | Camera capture 20–40 ms (Quest PCA) + inference + frame hand-off, before fusion |
| Integration in Godot | Built-in nodes/resources + addon | None; needs Android/JNI/GDExtension bridge and camera access |
| Platform assumptions | `XR_EXT_hand_tracking` on all targets | Depends on camera availability per device/OS |

**Verdict:** MediaPipe is a research/offline or companion-device tool for OpenPianoVR, not a drop-in replacement for native tracking. Its strongest piano-relevant use is **verification/fallback** on Quest 3 (passthrough camera) if a camera bridge is built (see `COMPUTER_VISION_RESEARCH.md`), and offline annotation of piano videos (as done by PianoVAM and FürElise).

---

## 5. Alternative open-source hand pose models and research

All entries below were verified against arXiv abstract pages, DOIs/semantic-scholar snippets or project pages on 2026-12-26 unless marked. "Reuse assessment" separates what is verified from what is speculative for OpenPianoVR.

| Work | Venue / link | What it provides | Relevance / reuse assessment |
|---|---|---|---|
| MEgATrack (Han et al., 2020) | ACM TOG 39(4), art. 87, [DOI](https://doi.org/10.1145/3386569.3392452), [Meta PDF](https://research.facebook.com/file/977630383019036/MEgATrack-Monochrome-Egocentric-Articulated-Hand-Tracking-for-Virtual-Reality.pdf) | Meta's monochrome egocentric articulated multi-hand tracking system for VR | Design reference for Quest-style tracking; Abdlkarim et al. describe Quest 2's multi-stage pipeline (detection, keypoints, inverse kinematics) and cite this line of work. Not open source ✅ |
| MediaPipe Hands (Zhang et al., 2020) | CVPRW 2020, [arXiv:2006.10214](https://arxiv.org/abs/2006.10214) | On-device real-time 21-landmark hand tracking (palm detector + landmark model) | Apache-2.0; usable offline; integrate only via custom camera pipeline ⚠️ |
| MeTRo heatmaps (Sárándi et al., 2020) | FG 2020, [arXiv:2003.02953](https://arxiv.org/abs/2003.02953) | Metric-scale truncation-robust volumetric heatmaps for 3D pose (metric scale, handles image truncation) | Research reference for camera-based metric fingertip depth; not a hand-specific product ❌ for on-device reuse |
| HOnnotate (Hampali et al., 2020) | CVPR 2020, [arXiv:1907.01481](https://arxiv.org/abs/1907.01481) | 3D annotation of hand + object poses under mutual occlusion | Motivating evidence that hand–object occlusion is the hard failure mode (keys are the "object"); annotation tooling not needed for VR |
| HaMeR (Pavlakos et al., 2024) | CVPR 2024, [arXiv:2312.05251](https://arxiv.org/abs/2312.05251), [code](https://github.com/geopavlakos/hamer) | Transformer-based 3D hand mesh recovery from monocular RGB; strong robustness | Candidate offline annotator / high-end CV fallback if camera frames available; on-device cost ❌ unverified |
| WiLoR (Potamias et al., 2024) | [arXiv:2409.12259](https://arxiv.org/abs/2409.12259) | End-to-end hand detection/localisation + transformer 3D reconstruction for multi-hand in the wild | Better fit for two hands than landmark-only models; still monocular RGB, needs camera ⚠️ |
| Egocentric hand–object interactions (Lu & Mayol-Cuevas, 2021) | [arXiv:2109.14657](https://arxiv.org/abs/2109.14657) | Egocentric hand pose estimation while hands interact with objects; lightweight network | Reference for contact/object-aware egocentric cues; peer-review venue not verified ⚠️ |
| EgoPressure (Zhao et al., 2025) | CVPR 2025 Highlight, [arXiv:2409.02224](https://arxiv.org/abs/2409.02224), [project](https://siplab.org/projects/EgoPressure) | Egocentric dataset with contact pressure + hand pose; PressureFormer generalises qualitatively to Quest 3 passthrough | Shows pressure/contact can be learned from egocentric RGB; touchpad-style pressure is not piano-key contact; research prototype ⚠️ |
| Ego-Exo4D (Grauman et al., 2024) | CVPR 2024, [arXiv:2311.18259](https://arxiv.org/abs/2311.18259) | Large synchronized egocentric + exocentric skilled-activity dataset incl. music | Useful if training camera-based piano hand models; dataset license/terms must be checked before use ❌ unverified |
| Abdlkarim et al. (2023/2024) | Behav Res Methods, [DOI 10.3758/s13428-022-02051-8](https://doi.org/10.3758/s13428-022-02051-8), [PMC10830632](https://pmc.ncbi.nlm.nih.gov/articles/PMC10830632/) | Ground-truth accuracy framework + Quest 2 metrics: 1.1 cm fingertip, 9.6° joint angle, 45.0 ms delay; peripheral worse (1.3 cm vs 0.79 cm) | Best verified benchmark methodology to reuse for OpenPianoVR's own Quest 3 / PICO measurements ✅ |
| FürElise (Wang et al., 2024) | [arXiv:2410.05791](https://arxiv.org/abs/2410.05791) | ~10 h of 3D hand motion + audio from 15 elite pianists, 153 pieces; markerless multi-view reconstruction | Reference data / model for realistic piano finger motion (synthesis, animation, simulation targets), not real-time VR tracking ⚠️ |
| At Your Fingertips / PIANO-FINGERING (Moryossef et al., 2023) | [arXiv:2303.03745](https://arxiv.org/abs/2303.03745) | 90 pieces / 155,107 notes with video-derived fingering annotations | Shows finger attribution from video is learnable but occlusion-dependent; useful for offline finger-to-key priors ⚠️ |
| PianoVAM (Kim et al., 2025) | ISMIR 2025, [arXiv:2509.08800](https://arxiv.org/abs/2509.08800) | Disklavier piano performance dataset: video, audio, MIDI, hand landmarks, fingering labels | Best public source for key-press/finger ground truth; dataset license (CC BY-NC 4.0 per V2N README) restricts commercial use ⚠️ |

**Gaps:** no public study measures Quest 3, PICO 4 or PICO 4 Ultra **hand-joint** accuracy in the exact OpenPianoVR seated-at-piano posture; the MDPI Sensors 2026 Quest 3 study (`10.3390/s26082285`) evaluates headset 6DoF pose against a robot, **not** hand tracking, and should not be cited as hand accuracy. ❌ A per-finger key-contact benchmark for VR hand tracking does not exist publicly as far as this research found.

---

## 6. Piano-specific hand tracking considerations

| Concern | What the platforms provide | Engineering implication for OpenPianoVR |
|---|---|---|
| 10 fingers independently | Each hand exposes 5 tip joints (thumb 5, index 10, middle 15, ring 20, little 25) + phalanges; per-joint valid/tracked bits | Read each tip independently; never infer a whole-hand pose from one gesture state; require per-tip validity before scoring a note |
| Fingertip position, flexion/extension | Joint transforms with +Z along bone away from tip; `radius` per joint; local bone rotations give flexion/extension; `XR_FB_hand_tracking_aim` pinch strength is thumb-vs-each-finger | Use tip position + radius for key contact geometry; derive curl/extension from child-vs-parent rotations over the 4/5-joint chains; do **not** use pinch strength as key-down |
| Velocity | Optional `XR_EXT_hand_tracking` joint linear (m/s) and angular velocities with valid bits; Godot exposes getters/setters and flags; otherwise finite differences | Prefer runtime velocities when valid bits are set; filter (e.g. one-euro / Savitzky-Golay) to suppress noise; velocity sign near key bottom can reject bounce |
| Confidence / quality | No scalar confidence in core; `isActive` + valid/tracked bits; source (`UNOBSTRUCTED` vs `CONTROLLER`); FB aim status flags; MediaPipe handedness score only in CV path | Build an app-level `HandQuality` score from: source, valid/tracked fraction, tip velocity spikes, radius deviation, continuity vs predicted pose, distance to calibrated keyboard; downgrade to "degraded" rather than binary loss |
| Two simultaneous hands | Two independent trackers (`/user/hand_tracker/left`, `/right`); Quest 3 runtime advertises `XR_META_simultaneous_hands_and_controllers` (Khronos inventory); PICO offers Controller And Hands auto-switch | Always poll both hands every frame; left/right identity comes from tracker name (reliable), not from vision handedness (can flip when hands cross/mirror) |
| Occlusions and hand crossing | No guarantee; self-occlusion (fingers curled, one hand behind the other), hand–keyboard occlusion, hands leaving camera FOV; peripheral tracking worse (1.3 cm vs 0.79 cm on Quest 2) | Expect brief per-joint dropouts near key contact; fuse with kinematic constraints (joint limits, bone lengths); freeze-and-decay held notes instead of re-triggering; log dropout patterns per device |
| Tracking loss and recovery | `isActive=false` → all joints invalid; Godot `XRNode3D.tracking_changed`, `XRHandTracker.has_tracking_data`, `hand_tracking_source = NOT_TRACKED` | State machine per hand: TRACKED → DEGRADED (hold/release rules) → LOST; define note-off policy on loss; on recovery require N stable frames / minimum quality before accepting new presses; prevent stuck notes |
| Latency | Quest 2 measured 45.0 ms hand-tracking delay vs 240 Hz mocap; wide-motion and extrapolated poses add uncertainty | Instrument end-to-end timestamps (frame → joint sample → judge → audio/visual); treat key-press decision windows as ≥50–100 ms until measured on target devices |
| Controller fallback | Meta simultaneous hands/controllers; PICO "Controller And Hands"; `XR_EXT_hand_tracking_data_source` and `XR_EXT_hand_joints_motion_range` distinguish inferred joints | If piano mode requires empty hands, decide whether controllers are allowed; if inferred-from-controller joints are received, mark them as `CONTROLLER` source and do not score them as bare-hand piano input |

**Why native OpenXR tracking is the primary source and camera CV is optional:** native tracking is the only path that delivers 26 3D joints per hand directly into Godot on all three target headsets with no camera permission, no OS-version gate and no image-processing budget; its measured weakest links (occlusion, fast motion, latency, periphery accuracy) are real, but camera CV adds another 20–40 ms capture latency (Quest PCA), needs custom Android/Godot plumbing that 4.8 and plugin 5.2.1 lack, depends on device/OS (Quest 3 v74+, PICO 4 Ultra 5.15.0+), and still struggles with occluded fingers. Therefore CV should be an opt-in **verification/fallback** layer (key-press evidence, calibration, finger-to-key checks), never the core input path. See `docs/COMPUTER_VISION_RESEARCH.md`.

---

## 7. Recommendation table

Primary = default implementation path; Fallback = what to do when primary is unavailable or low quality; Risk = main engineering risk; Verification = experiment required on each target device.

| Capability | Primary approach | Fallback | Risk | Verification needed (Quest 3 / PICO 4 / PICO 4 Ultra) |
|---|---|---|---|---|
| Track 10 fingertips | Godot 4.8 `XRHandTracker` tip joints per hand + flags; Vendors 5.2.1 mesh for visuals | Hold-last-pose + kinematic model; controller/conforming joints if hands hold controllers | Per-joint dropouts near key contact; PICO 4 sparse feature set | Valid/tracked rate per tip over scripted scales; joint latency vs MIDI on each device; confirm `hand_tracking_source` reporting |
| Fingertip-to-key contact | Calibrated keyboard transform + tip position/radius + temporal hysteresis on native joints | Request CV key-press evidence or ask user to re-calibrate; widen key hit margins | Contact ambiguity when finger hovers; calibration drift | Reprojection/contact error in mm at each key; precision/recall vs MIDI across 3 tempos |
| Two-hand simultaneous play | Both `/user/hand_tracker/*` every frame; per-hand state machines | Pause scoring and prompt; optional CV verification | CPU cost of dual skeleton updates; asymmetric fidelity | FPS/frame-time with two animated hands + piano scene on each device |
| Hand crossing / occluded fingers | Kinematic continuity + source/valid flags; brief extrapolation with uncertainty | Disable scoring for affected hand until stable; CV landmarks if camera path exists | Runtime may swap visual bones; confidence drops; wide-motion mode may infer | Scripted crossing passages: assignment accuracy and recovery time |
| Fast passages / 60 Hz motion | Native tracking; test default vs vendor high-rate modes: Meta FMM (Low/High export option) and PICO high-frequency 60 Hz manifest flag (`Hand_Tracking_HighFrequency=1`; PICO docs via `PLATFORM_COMPATIBILITY_MATRIX.md` state it cannot be disabled at runtime once enabled ⚠️) | Default mode; reduce visual smoothing; accept lower fidelity on missed fast notes | Meta warns FMM may increase jitter for high-precision interactions, degrades in low light and disables MRUK keyboard tracking; rapid motion degrades accuracy (Abdlkarim: velocity-dependent errors); extra power | Measure actual update rate, latency, jitter and battery/thermal impact per mode; log FMM state with `adb logcat -e FMM` |
| Tracking-loss / recovery | Explicit TRACKED → DEGRADED → LOST state machine, note release policy, stable-frame reacquire | Prompt user; pause song | Stuck notes or false presses during transitions | Inject deliberate hand exits/occlusions; count stuck notes and recovery latency |
| Controller + hand coexistence | Decide mode: hands-only for piano; use Meta simultaneous hands/controllers or PICO Controller And Hands only for menus | Controllers only; hand tracking disabled | Data source may be CONTROLLER without clear UI warning | Check profile switches and `hand_tracking_source` transitions on device |
| Optional UI gestures (micropauses) | Godot 4.8 action-map pinch/poke + `XR_META_hand_tracking_microgestures` (Meta) | On-screen/palm buttons | Microgestures rely on XR_EXT_hand_interaction and are Meta-only; possible pinch/microgesture confusion | Microgesture detection rate & false triggers on Quest 3; confirm no interference with piano pinches |
| Camera CV key-press verification | Optional, feature-flagged CV module after calibration (see CV doc) | Native-only scoring | Needs custom camera bridge + permissions; adds latency | Capture latency, camera pose/intrinsics availability, on-device inference time on Quest 3 and PICO 4 Ultra |

---

## 8. Open questions to resolve experimentally

1. What is the per-tip valid/tracked rate and dropout pattern on Quest 3, PICO 4 and PICO 4 Ultra with hands at a piano keyboard (lap/desk height, hands near FOV bottom edge)?
2. Does Godot 4.8's combined request of `XR_EXT_hand_interaction` + `XR_META_hand_tracking_microgestures` succeed on PICO 4 Ultra (which lists `XR_EXT_hand_interaction` but not microgestures)? If not, the interaction-profile setting must be avoided on PICO.
3. What update rate and latency does each runtime deliver, and what does the Meta Low/High frequency export option or PICO 60 Hz flag change in practice?
4. Does `XR_EXT_hand_tracking_data_source` return `UNOBSTRUCTED` on PICO 4 Ultra in Godot, or `UNKNOWN`?
5. Is `XR_META_simultaneous_hands_and_controllers` usable through `OpenXRMetaSimultaneousHandsAndControllersExtension` in a hands-free piano scene, and how does it behave with profile switching?
6. Which hand-quality heuristics (valid bits, velocity spikes, radius sanity, continuity) best predict a wrong key before MIDI ground truth disagrees?
7. ❌ None of the above has been measured yet in this repository; the experiment protocol in `docs/COMPUTER_VISION_RESEARCH.md` §9 covers measurement for both native and CV paths.
8. Does Meta FMM (High frequency) help or hurt 10-finger key-press accuracy vs default mode, given Meta's own warning about increased jitter and the loss of MRUK keyboard tracking while active?
9. PICO 4 Ultra launch risk (from `PLATFORM_COMPATIBILITY_MATRIX.md` §11): open report [godot_openxr_vendors #525](https://github.com/GodotVR/godot_openxr_vendors/issues/525) describes a SIGSEGV in PICO's runtime (plugin 5.1.0, Godot 4.6.3/4.7.2, firmware 5.13.3/5.15.7); must be re-tested on Godot 4.8 + plugin 5.2.1 before any hand-tracking measurements on PICO 4 Ultra. ⚠️ (not reproduced here)

---

## 9. Verified vs Unverified summary

**Verified (primary sources):** OpenXR extension names, numbers, dependencies, joint enum/count, radius/orientation conventions, validity semantics and limitations; runtime support lists (Khronos inventory, community-maintained); Godot 4.8 core hand-tracking API/settings/requests; Godot OpenXR Vendors 5.2.1 features/manifest options and absence of camera-image APIs; plugin/Godot version pins; MediaPipe outputs/options/modes/benchmark/licence; paper titles, venues and DOIs listed in §5; Abdlkarim Quest 2 metrics.

**Not verified (do not treat as fact):** on-device behaviour/accuracy/latency/power on Quest 3, PICO 4 or PICO 4 Ultra with Godot 4.8 + Vendors 5.2.1; whether PICO 4 Ultra runtime supports microgestures/frequency hints/data source; existence or usefulness of `XR_PICO_hand_tracking`; actual Quest 3 / PICO 4 Ultra frequency control effects; behaviour of hand crossings/camera FOV bottom edge at piano height; MediaPipe latency on standalone headsets; any piano-contact dataset/benchmark for VR; whether microgesture bindings in `meta-hand-tracking-sample` were tested against the 5.2.1 binaries on Quest 3 (the sample includes the action map, but runtime results were not reproduced here).

---

## 10. Sources

- Khronos OpenXR 1.1.65 Specification (all registered extensions): https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html (sections `XR_EXT_hand_tracking`, `XR_EXT_hand_joints_motion_range`, `XR_EXT_hand_tracking_data_source`, `XR_EXT_hand_interaction`, `XR_FB_hand_tracking_aim`, `XR_FB_hand_tracking_capsules`, `XR_FB_hand_tracking_mesh`, `XR_FB_passthrough_keyboard_hands`, `XR_META_hand_tracking_microgestures`, `XR_META_simultaneous_hands_and_controllers`, `XR_META_hand_tracking_frequency_hint`, `XR_META_hand_tracking_unextrapolated_poses`, `XR_META_hand_tracking_wide_motion_mode2`, `XR_MSFT_hand_tracking_mesh`, `XR_ULTRALEAP_hand_tracking_forearm`, `XR_EXT_uuid`, `XR_EXT_aosp_hand_tracking_permission`)
- Khronos OpenXR-Inventory extension support report: https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html and runtime JSONs: https://github.com/KhronosGroup/OpenXR-Inventory/tree/main/runtimes
- OpenXR registry XML (capsule counts): https://github.com/KhronosGroup/OpenXR-Docs/blob/main/specification/registry/xr.xml
- PICO-hosted OpenXR 1.1.53 Specification with PICO extensions: https://lf3-static.bytednsdoc.com/obj/eden-cn/sliheh7phbozbps/NativeSDK/3.0.0/NativeSdkSpec.html
- Godot Engine 4.8 release page: https://godotengine.org/releases/4.8/ · Godot 4.8 `config.gradle`: https://raw.githubusercontent.com/godotengine/godot/4.8-stable/platform/android/java/app/config.gradle
- Godot docs — OpenXR hand tracking: https://docs.godotengine.org/en/stable/tutorials/xr/openxr_hand_tracking.html · XRNode3D: https://docs.godotengine.org/en/stable/classes/class_xrnode3d.html · XRHandModifier3D: https://docs.godotengine.org/en/stable/classes/class_xrhandmodifier3d.html · XRHandTracker: https://docs.godotengine.org/en/stable/classes/class_xrhandtracker.html · OpenXRHand (deprecated): https://docs.godotengine.org/en/stable/classes/class_openxrhand.html
- Godot 4.8 source: `modules/openxr/extensions/openxr_hand_tracking_extension.cpp`, `openxr_hand_interaction_extension.cpp`, `modules/openxr/register_types.cpp` (https://github.com/godotengine/godot/tree/4.8-stable/modules/openxr/extensions)
- Godot OpenXR Vendors 5.2.1-stable: repository https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable · CHANGES https://github.com/GodotVR/godot_openxr_vendors/blob/5.2.1-stable/CHANGES.md · docs https://godotvr.github.io/godot_openxr_vendors/ · Meta Hand Tracking manual https://godotvr.github.io/godot_openxr_vendors/manual/meta/hand_tracking.html · local addon copy `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors` (`GodotOpenXRVendors_CHANGES.md`, `plugin.gdextension`, `.bin` symbol strings)
- Meta Fast Motion Mode docs (updated 2026-12-18): https://developers.meta.com/vr/documentation/unity/fast-motion-mode/
- Internal cross-reference: `docs/PLATFORM_COMPATIBILITY_MATRIX.md` (created in parallel, 2026-12-26) — §2 hand tracking, §11 risks
- PICO Developer — Use hand tracking (Unity OpenXR): https://developer.picoxr.com/document/unity-openxr/hand-tracking · PICO hand tracking guide: https://developer.picoxr.com/document/unity/hand-tracking · Camera image data: https://developer.picoxr.com/document/unity/camera-image-data-management
- MediaPipe Hand Landmarker guide: https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker · MediaPipe Hands paper: https://arxiv.org/abs/2006.10214 · License: https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE · Model card: https://huggingface.co/litert-community/MediaPipe-Hand-Landmarker-Full
- Papers: MEgATrack https://doi.org/10.1145/3386569.3392452 · Abdlkarim et al. https://doi.org/10.3758/s13428-022-02051-8 (https://pmc.ncbi.nlm.nih.gov/articles/PMC10830632/) · HaMeR https://arxiv.org/abs/2312.05251 · WiLoR https://arxiv.org/abs/2409.12259 · HOnnotate https://arxiv.org/abs/1907.01481 · MeTRo https://arxiv.org/abs/2003.02953 · EgoPressure https://arxiv.org/abs/2409.02224 · Ego-Exo4D https://arxiv.org/abs/2311.18259 · Lu & Mayol-Cuevas https://arxiv.org/abs/2109.14657 · FürElise https://arxiv.org/abs/2410.05791 · At Your Fingertips https://arxiv.org/abs/2303.03745 · PianoVAM https://arxiv.org/abs/2509.08800

*Access date for all URLs: 2026-12-26.*
