# Computer Vision Research — OpenPianoVR

**Date:** 2026-12-26 · **Scope:** research only (no application code, no other files modified)
**Companion document:** `docs/HAND_TRACKING_RESEARCH.md` (native OpenXR hand tracking is the primary input; this document evaluates camera-based CV as an optional enhancement).
**Baselines verified for this report:** Godot **4.8-stable** (2026-12-10), Godot OpenXR Vendors **5.2.1-stable** (2026-12-08, local copy `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors`), OpenXR spec **1.1.65**, PICO-hosted OpenXR **1.1.53** spec copy, Meta Passthrough Camera API docs (native overview updated 2026-10-30; Unity migration guide updated 2026-11-10), PICO "Camera image data (user device)" doc.

**Evidence legend:** ✅ verified against the linked primary source or local files · ⚠️ partially verified / secondary source · ❌ not verified (assumption or open question).

> **Platform matrix:** `docs/PLATFORM_COMPATIBILITY_MATRIX.md` did not exist when this research started but was created in parallel during the same research wave and exists in `docs/` as of 2026-12-26. Its platform/camera/depth findings (§3 master matrix, §6.1–6.4, §8.2/8.3 device checklists) agree with the vendor-documented facts below and add useful detail: e.g. PICO 4 Ultra iToF depth is app-accessible only through PICO Spatial SDK (`getDepthMap`, 128×160, FOV 90° V / 109° H, experimental), and a community report (EgoKit, via Unidata blog) mentions 1280×960 at up to ~89 fps on PICO 4 Ultra. Community-only items are marked ⚠️ below; anything not confirmed by a vendor source remains ❌.

---

## 1. Key findings

1. **Quest 3 / 3S** expose forward-facing passthrough RGB cameras through the Passthrough Camera API on Android Camera2 (Horizon OS **v74+**; `android.permission.CAMERA` or `horizonos.permission.HEADSET_CAMERA`; passthrough must be enabled). Published characteristics: 1280×960 base, 1280×1280 from v83, 1728×1728 from v209; YUV420; 60 Hz; **20–40 ms capture latency**; ~45 MB memory; ~1–2% GPU per stream. [Meta PCA native overview](https://developers.meta.com/vr/documentation/native/android/pca-native-overview)
2. **PICO 4 Ultra** exposes passthrough cameras through OpenXR `XR_PICO_camera_image` (depends `XR_EXT_future`; rev 1, 2025-10-10; RGBA8888 raw buffers; property/capability enumeration; intrinsics + extrinsics per capture session). PICO's Unity wrapper is `PXR_CameraImage`; requirements are PICO 4 Ultra on system **5.15.0+** (Project Swan: PICO OS 6), camera permission, and video see-through. [PICO spec §12.3](https://lf3-static.bytednsdoc.com/obj/eden-cn/sliheh7phbozbps/NativeSDK/3.0.0/NativeSdkSpec.html) · [PICO camera image doc](https://developer.picoxr.com/document/unity/camera-image-data-management)
3. **PICO 4 (non-Ultra) is not listed** as supported by PICO's camera image docs; treat camera CV on PICO 4 as unavailable unless separately verified. ❌
4. **Godot 4.8 and Godot OpenXR Vendors 5.2.1 do not ship a camera-image API.** The plugin only provides the Android XR passthrough *camera state* extension, Meta environment depth, and a Meta export option that adds the headset camera permission. Camera frames on standalone headsets therefore require custom Android/JNI/GDExtension work or a third-party bridge. (Local plugin source/binary grep + [plugin repo](https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable))
5. Quest 3's Camera2 exposes **intrinsics/extrinsics/pose and timestamps** via Unity `PassthroughCameraAccess` (MRUK v81+ per Meta docs); PICO's OpenXR extension defines intrinsics and extrinsics for each capture session. This is enough geometry for finger→key reprojection in principle, but the native Godot bridge and actual timestamps still have to be built and measured.
6. Camera images are privacy-sensitive user data (Meta Developer Data Use Policy for Quest PCA; Android camera permission on PICO); any CV pipeline must process on-device and avoid storing frames by default.
7. The open-source stack needed for CV is licence-compatible with this Apache-2.0 project: **OpenCV (Apache-2.0), ONNX Runtime (MIT), MediaPipe (Apache-2.0), TensorFlow Lite (Apache-2.0), NCNN (BSD-3), YOLOX (Apache-2.0)**. **Ultralytics YOLO is AGPL-3.0** and requires an enterprise licence if the app is not fully AGPL — avoid it here.
8. Piano key-press detection from video is well studied for **top-view or fixed camera** footage (keyboard rectification/homography, per-key temporal CNNs/RNNs, optical flow, audio-visual fusion; latest top-view systems report high note F1 on benchmark datasets). **No study was found for egocentric moving passthrough cameras on VR headsets**, so feasibility there is ❌ unverified and must be measured.
9. The realistic high-value CV uses are (in order): **one-time keyboard calibration** (corner/key detection → homography), **camera-based key-press verification** against MIDI ground truth, and **finger-to-key attribution checks**; MediaPipe/landmark fallback for native hand tracking is third priority (adds 20–40 ms capture latency plus inference).
10. **Recommended staged approach:** native OpenXR hand tracking only (Stage 0) → optional calibration CV (Stage 1) → optional camera key-press verification on Quest 3 first, then PICO 4 Ultra if a bridge is built (Stage 2) → sensor-fusion/landmark fallback only if Stage 3 gates are met. Do not put camera CV on the critical input path.

---

## 2. Camera access on standalone headsets

| Platform / device | API and model | OS / device gate | Permissions / prerequisites | Image & geometry facts | Godot 4.8 status |
|---|---|---|---|---|---|
| Meta Quest 3, Quest 3S, Meta VR Glasses | **Passthrough Camera API** on Android Camera2/CameraNDK/CameraX; left + right forward-facing RGB passthrough cameras | Horizon OS **v74+** (per Meta docs; v83 adds 1280×1280, v209 adds 1728×1728 on Quest 3/3S) | `android.permission.CAMERA` **or** `horizonos.permission.HEADSET_CAMERA`; passthrough feature enabled; data-use policy applies | 1280×960, 1280×1280, 1728×1728 (Quest 3/3S; VR Glasses max 1280×1280); YUV420; 60 Hz; latency **20–40 ms**; ~45 MB memory; ~1–2% GPU per stream; Rectangular crop smaller than full passthrough FOV; vendor tags `com.meta.extra_metadata.camera_source` and `...position` (descriptor 0x80004d00 / 0x80004d01) | ❌ No built-in camera image API; plugin adds only manifest permission and passthrough/environment-depth rendering |
| Meta Quest 2 / Quest Pro | Not listed in PCA prerequisites | ❌ No PCA support verified | — | — | — |
| PICO 4 Ultra, Project Swan | **`XR_PICO_camera_image`** (OpenXR instance extension #10034, rev 1, not ratified, depends `XR_EXT_future`); Unity wrapper `PXR_CameraImage` | PICO 4 Ultra system **5.15.0+**; Project Swan PICO OS 6 | `android.permission.CAMERA` (runtime *may* require); video see-through enabled | Enumerate cameras/properties (facing, position, type), capabilities (resolution, FPS, format, transfer type), capture sessions; retrieve **intrinsics and extrinsics**; formats include RGBA8888 raw buffer; `XR_CAMERA_TYPE_PASSTHROUGH_COLOR_PICO`; pinhole camera model. Exact resolutions/FPS/latency are not fixed by the spec/docs: capabilities are enumerated at runtime (FPS enum includes 30 and 60; `PLATFORM_COMPATIBILITY_MATRIX.md` notes a community-reported 1280×960 at up to ~89 fps on PICO 4 Ultra ⚠️, unverified). | ❌ Plugin 5.2.1 implements no `XR_PICO_*` extension; PICO camera API requires custom OpenXR/JNI work |
| PICO 4 (non-Ultra) | Not listed in PICO camera docs | ❌ Treated as unsupported | — | — | — |
| Android XR | `XR_ANDROID_passthrough_camera_state` only (availability state, **no image data**) | n/a (not an OpenPianoVR target) | — | State query only | ✅ Plugin implements `OpenXRAndroidPassthroughCameraStateExtension` |
| Desktop / PC VR | Webcam/desktop capture could host MediaPipe experiments | n/a | Desktop OS camera permission | Useful for offline dataset + algorithm prototyping | ⚠️ Out of scope for standalone deliverable |

Additional verified details:

- **Quest known issues:** after first install on a freshly flashed v74+ OS, RGB channels can flip until reboot; the camera texture is a rectangle smaller than passthrough FOV even at 1280×1280; parental Teen/Youth restrictions are not applied when installed through the Meta VR Developer Hub. Meta advises picking a tested concrete resolution/aspect ratio rather than "largest available". ✅
- **Quest Unity helper:** `PassthroughCameraAccess` (MRUK v81+, Horizon OS v81+) exposes `Intrinsics`, `GetCameraPose()`, `Timestamp`, `CurrentResolution`, `ViewportPointToRay`, both left/right cameras and `horizonos.permission.HEADSET_CAMERA` only. Native Android access is Camera2 directly; whether every native intrinsic/extrinsic call is documented on the native page fetched was ❌ not verified (the Unity page confirms the metadata exists).
- **PICO session model:** enumerate cameras → create device → create capture session (resolution/FPS/format/transfer) → get intrinsics/extrinsics → begin capture → acquire/release images in pairs → end capture. Unity sample references left RGB camera IDs such as `XR_CAMERA_ID_RGB_LEFT_PICO` and checks supported FPS/resolution capabilities at runtime. ✅ (PICO spec + PICO doc)
- **Third-party Godot lead (unverified):** a June 2025 blog by Edward Romano ("Passthrough Camera API in Godot") reports getting Quest PCA frames into Godot 4.5-dev via `CameraServer`/`CameraFeed` plus a third-party `godot-cameraserver-extension`, with `godot_openxr_vendors` 4.0.0 and Android camera support. This is a third-party, single-data-point workaround; compatibility with Godot 4.8 + Vendors 5.2.1 is ❌ not verified. ([oudeis.co blog](https://oudeis.co/blog/2025/reading_room_passthrough_camera))

**Bottom line:** any camera-CV feature in OpenPianoVR requires a **custom camera-bridge GDExtension/Android plugin** (Quest 3 first, PICO 4 Ultra second). That is a project in itself and must be justified by measured benefit.

### 2.1 What a Godot camera bridge would have to provide (engineering checklist)

| Requirement | Quest 3 route (documented) | PICO 4 Ultra route (documented) | Status in Godot 4.8 + Vendors 5.2.1 |
|---|---|---|---|
| Permission request | Runtime permission for `android.permission.CAMERA` or `horizonos.permission.HEADSET_CAMERA`; passthrough enabled | `android.permission.CAMERA`; video see-through enabled | ❌ No permission-request UI/API for camera images; plugin export option only adds Quest manifest entries |
| Camera enumeration | Camera2 camera IDs filtered with vendor tags `camera_source` (=0) and `position` (left=0, right=1) | `xrEnumerate...Camera...PICO` + property/capability queries | ❌ Not implemented |
| Format conversion | YUV420 → RGB on GPU (shader) or CPU; YUV planes may be separate | RGBA8888 raw buffer transfer | ❌ Not implemented |
| Resolution / FPS choice | Pick a tested concrete resolution (e.g. 1280×960) or aspect ratio; don't auto-select max | Query supported resolution/FPS capabilities per camera | ❌ Not implemented |
| Intrinsics | PCA `Intrinsics` (Unity) / Camera2 characteristics (native fields not verified) | Capture-session intrinsics | ❌ Not implemented |
| Extrinsics / pose | PCA `GetCameraPose()` / camera pose vs headset | Capture-session extrinsics | ❌ Not implemented |
| Timestamps | PCA `Timestamp` per image | Acquire info / session timing | ❌ Not implemented; need mapping to XR frame time |
| Threading / backpressure | Drop stale frames; inference off render thread | Same | Design requirement |
| Lifecycle | Permission denied, camera busy, pause/resume, thermal throttling, OS update resolution changes | Same | Design requirement |

All rows marked ❌ mean "not available out of the box"; each is a work item for a future camera-bridge deliverable, not something to assume exists.

---

## 3. What CV can add for OpenPianoVR

| Use case | Value | What it needs | Priority / notes |
|---|---|---|---|
| Keyboard calibration assistance (detect keyboard corners/keys in the camera image → plane homography) | High: turns the virtual keyboard and native fingertip 3D positions into a shared key geometry | One or a few RGB frames + intrinsics + keyboard model; no real-time loop | **Pri 1** (Stage 1). Can also be done partly with manual 4-corner tap; CV reduces setup friction |
| Visual key-press detection (did key *k* move down?) | High as independent evidence: verifies native fingertip-based presses and catches missed/false presses | Continuous camera stream, keyboard rectification, per-key ROI classifier/optical-flow differencing, timestamp sync | **Pri 2** (Stage 2). Not on the critical path; adds latency; only worth it if native F1 is insufficient |
| Finger-to-key verification (which finger pressed key *k*) | Medium–high: use native 3D fingertips projected into the rectified keyboard plane to check that the scored finger matches the visually depressed key | Calibration + intrinsics/extrinsics + camera timestamp vs joint timestamp alignment | **Pri 2**; can reuse calibration from Pri 1 without a learned detector |
| Hand landmarks when native tracking is weak (MediaPipe on passthrough frames) | Medium: an independent hand estimate under occlusion/fast motion/loss | Custom camera bridge + MediaPipe/LiteRT on-device inference + 2D→3D lifting and fusion | **Pri 3** (Stage 3). Adds 20–40 ms capture latency plus inference; not a primary source |
| Occlusion recovery / hand-crossing disambiguation | Speculative: visual tracking could re-identify hands after crossing | Everything above + multi-hand tracker | **Pri 3**, research only until native data shows a real failure rate |
| Page-turn / UI gestures via camera | Low: native hand tracking and action profiles already cover UI | — | Not recommended; avoid duplicated input paths |

**Design rule:** native OpenXR hand tracking (Godot 4.8 + Vendors 5.2.1, see `HAND_TRACKING_RESEARCH.md`) owns all real-time input. CV runs asynchronously, is optional/feature-flagged, and can only *verify, calibrate or downgrade confidence* — it never gates audio playback.

---

## 4. Open-source CV stack (licences verified 2026-12-26)

Project root `LICENSE` is **Apache-2.0** (verified). Apache-2.0, MIT and BSD-2/3 components can be combined with it; AGPL-3.0 cannot be linked/distributed without releasing the whole application under AGPL.

| Component | Licence (verified source) | Role in a CV path | On-device notes |
|---|---|---|---|
| OpenCV (4.x and 5.x branches) | **Apache-2.0** ([4.x LICENSE](https://github.com/opencv/opencv/blob/4.x/LICENSE), [5.x LICENSE](https://github.com/opencv/opencv/blob/5.x/LICENSE)); `LICENSING_RESEARCH.md` records OpenCV 5.1.0 (2026-11-06) as current | YUV→RGB, undistort, homography, optical flow, image differencing, thresholding, contours/lines, calibration, DNN inference bridge | Mature Android native libs; NDK/GDExtension integration still custom |
| ArUco (OpenCV) | Main repo `modules/objdetect` (Apache-2.0); `opencv_contrib` **Apache-2.0** ([LICENSE](https://github.com/opencv/opencv_contrib/blob/4.x/LICENSE)); some ArUco sources retain 3-clause BSD headers from the original ArUco library | Optional fiducial markers for keyboard calibration | In main OpenCV 4.x: `modules/objdetect/include/opencv2/objdetect/aruco_detector.hpp` exists ✅; check per-file notices |
| AprilTag | **BSD-2-Clause** ([LICENSE.md](https://github.com/AprilRobotics/apriltag/blob/master/LICENSE.md)) | Alternative fiducial family for calibration jigs | Good accuracy; extra dependency |
| ONNX Runtime | **MIT** ([LICENSE](https://github.com/microsoft/onnxruntime/blob/main/LICENSE)) | Run exported key-state / hand models on CPU (NNAPI/XNNPACK execution providers vary by build) | ❌ Actual standalone-headset latency not verified |
| MediaPipe Tasks (Hand Landmarker) | **Apache-2.0** repo ([LICENSE](https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE)); model card `apache-2.0` ([model](https://huggingface.co/litert-community/MediaPipe-HandLandmarker-Full)) | Hand landmarks fallback/verification | 21 landmarks; Pixel 6 benchmark 17.12 ms CPU / 12.27 ms GPU (docs); standalone numbers ❌ |
| TensorFlow Lite / LiteRT | **Apache-2.0** ([tensorflow LICENSE](https://github.com/tensorflow/tensorflow/blob/master/LICENSE)) | Model runtime (PICO/Android NNAPI/GPU delegate path) | Keeps Apache-2.0 compatibility; verify delegate availability per device |
| NCNN | **BSD-3-Clause** ([LICENSE.txt](https://github.com/Tencent/ncnn/blob/master/LICENSE.txt)) | Lightweight CPU inference for small per-key/classifier models | No vendor lock-in; mobile-tuned |
| YOLOX | **Apache-2.0** ([LICENSE](https://github.com/Megvii-BaseDetection/YOLOX/blob/main/LICENSE)) | Permissive object/key detector if a learned detector is needed | Apache-2.0 alternative to AGPL YOLO |
| Ultralytics YOLO (v5/v8/v11 family) | **AGPL-3.0** ([LICENSE](https://github.com/ultralytics/ultralytics/blob/main/LICENSE)); commercial use requires Ultralytics Enterprise Licence per [Ultralytics licensing](https://ultralytics.com/license) | Not recommended | AGPL-3.0 is incompatible with an Apache-2.0 app that is not itself AGPL-licensed; avoid code and weights unless licensed |
| Depth: Meta environment depth (`XR_META_environment_depth`) | Covered by OpenXR/plugin (`OpenXRMetaEnvironmentDepth`, Godot 4.5+) | Scene depth mesh / coarse occlusion near keyboard | Already in plugin 5.2.1 ✅; resolution/latency near a keyboard ❌ not verified |
| Depth: PICO depth (`XR_PICO_spatial_sensing`, `XR_PICO_spatial_mesh`, `XR_BD_spatial_*`, PICO Spatial SDK SecureMR `getDepthMap`) | Present in PICO spec-owned extensions / PICO Spatial SDK | Potential plane/mesh depth from PICO 4 Ultra iToF hardware | Not implemented in Vendors 5.2.1 ❌; requires custom proprietary-SDK integration; per `PLATFORM_COMPATIBILITY_MATRIX.md` §6.4 app access is documented only via SecureMR `getDepthMap` (128×160, FOV 90° V / 109° H, experimental; samples need OS ≥ 5.15.0), while PICO's OpenXR Environment Depth preview targets Project Swan, not PICO 4 Ultra |
| Depth from passthrough RGB | — | Monocular depth or stereo baseline (not exposed as stereo pairs per frame in Godot) | ❌ Not verified as practical; do not plan around it |

**Intrinsics, extrinsics, reprojection and latency (what the math requires):**

- Camera model: `p_cam = K · (R_cam←world · P_world + t)` with `K` (fx, fy, cx, cy, distortion) from PCA intrinsics / PICO capture-session intrinsics, and `T_world←cam(t_capture)` from PCA `GetCameraPose()` / PICO extrinsics + head pose timestamped at capture time. ✅ (APIs exist per vendor docs; Godot bridge still custom.)
- Hand joint `P_world` comes from `XRHandTracker` at `t_joint`. Because capture latency is 20–40 ms on Quest and hand joints also lag (45 ms measured on Quest 2), reprojection must use **both timestamps** (`t_capture`, `t_joint`) and compensate ego-motion (head pose change between capture and use) or errors grow during head movement.
- Practical error budget (to be measured, not assumed): camera intrinsics error + distortion + homography/calibration residual (px) + depth error along the ray (mm) + timestamp mismatch (ms × hand speed, m/s) + detector jitter (px). Illustrative arithmetic only: a 10 ms timestamp mismatch at 0.5 m/s hand speed gives 5 mm of lateral error, already a noticeable fraction of a white-key pitch (~23 mm centre-to-centre on a standard keyboard, approximate). ❌ Actual values unverified until measured.
- Frame pipeline latency to budget: capture (20–40 ms Quest) + colour conversion + resize/rectify + inference + hand-off to Godot + audio scheduling. A camera path will plausibly be **≥60–100 ms** behind the native path; suitable for verification/after-the-fact checks, not for real-time note triggering.

---

## 5. Key-press visual detection research

| Work | Venue / link | Approach | Verified takeaway for OpenPianoVR |
|---|---|---|---|
| Gorodnichy & Yogeswaran, 2006 | CRV 2006, p. 63, [DOI 10.1109/CRV.2006.26](https://doi.org/10.1109/CRV.2006.26) | Camera mounted above the keyboard; detects pianist hands/fingers (CCMIDI) | Earliest fixed-camera piano hand/finger tracking; shows camera placement is a prerequisite |
| Suteparuk, 2014 | Stanford tech report, [PDF](https://stacks.stanford.edu/file/druid:bf950qp8995/Suteparuk.pdf) | Keyboard detection (semantic segmentation per later citations), key crops, CNN key-pressed classifier | Established keyboard-first → per-key-classifier pattern; technical report, not peer-reviewed ⚠️ |
| Lee et al., 2019 | WACV 2019, pp. 1505–1513, [DOI 10.1109/WACV.2019.00165](https://doi.org/10.1109/WACV.2019.00165) | Two-stream CNN fusing video + audio to detect pressed notes and which finger presses each note; aims at a piano tutoring system | Directly relevant goal (note + finger attribution); trained on clean piano footage, not VR passthrough |
| Kang, Kim & Yoon (Virtual Piano using CV) | [arXiv:1910.12539](https://arxiv.org/abs/1910.12539) | Hough transform + binary thresholding to find keyboard/key locations; CNN/2-stream temporal models for press state and press intensity using video + optical flow | Optical flow and temporal windows help intensity estimation; same fixed top-view assumption |
| Hiranaka, Grown-Haeberli & Xue, 2022 | Stanford CS231A project report, [PDF](https://misoshiruseijin.github.io/documents/ar_piano.pdf) | AR piano: hand pose transformed from camera space to piano texture space to detect key presses | Closest precedent to "hand pose → keyboard plane → key press"; student project, not peer-reviewed ⚠️ |
| Moryossef, Elazar & Goldberg, 2023 | [arXiv:2303.03745](https://arxiv.org/abs/2303.03745) | PIANO-FINGERING: extracts fingering instructions from piano videos; 90 pieces / 155,107 notes | Fingers are often occluded and key presses ambiguous from video alone — supports keeping CV as verification, not ground truth |
| Danielsson & Pecina, 2026 | Springer chapter, [DOI 10.1007/978-3-032-25305-7_28](https://doi.org/10.1007/978-3-032-25305-7_28) ([ÚFAL record](https://ufal.mff.cuni.cz/pavel-pecina/publications-type)) | Pipeline combining keyboard detection, key segmentation, piano transcription and hand-tracking for general performance videos | Modern confirmation of the detect-keyboard → segment-keys → fuse-hands pipeline; Springer page returned 503 during research, metadata via ÚFAL/DBLP ⚠️ |
| KeyWise (Chatzigiannis, Panagou & Koziri, 2026) | [arXiv:2611.04476](https://arxiv.org/abs/2611.04476) | Rectifies keyboard (4 corners) into a strip and divides it into 88 equal key tiles; one lightweight shared recurrent network tracks each key over time (video-only transcription) | Very relevant architecture: **homography rectification + per-key ROI temporal model**; top-view benchmark setting, not egocentric VR ❌ for VR numbers |
| V2N — Multi-Task Multi-Frame Visual Piano Transcription (Kim et al., 2026) | ISMIR 2026, [arXiv:2608.03419](https://arxiv.org/abs/2608.03419), [code](https://github.com/yonghyunk1m/V2N) | 1 s clips of 25 fps grayscale keyboard crop (perspective warp onto 800×144 from annotated corners); S2S ResNet-18 + Conformer + 4 BiLSTM heads for onset/offset/key-hold/velocity; 28.2 M params, 125 GFLOPs per 1 s clip, RTF ≈ 0.04 on RTX 5080 | State-of-the-art evidence that rectified keyboard video carries onset/offset/velocity information; reported F1 (PianoVAM onset 94.7/97.0 at 50/100 ms; R3s 78.8/91.7); needs annotated corners and a desktop GPU-class budget → not an on-headset component as-is |
| PianoVAM dataset (Kim et al., 2025) | ISMIR 2025, [arXiv:2509.08800](https://arxiv.org/abs/2509.08800) | Disklavier performance dataset: video, audio, MIDI, hand landmarks, fingering labels | Best ground-truth source for offline training/eval; dataset licence CC BY-NC 4.0 per V2N README (non-commercial) ⚠️ |

**Synthesis for OpenPianoVR:** proven methods assume a **fixed, well-posed view of the keyboard** (top-down or rectified from a stable camera). In VR the camera is head-worn, moves, sees a wide oblique view, is partly blocked by the player's hands/body, and frames the keyboard irregularly. The transferable pieces are (a) 4-corner homography rectification (KeyWise/V2N), (b) per-key ROI temporal features (Suteparuk/KeyWise), (c) motion cues from frame differences/optical flow (Kang et al.), and (d) finger attribution projected through the same homography (Hiranaka et al./Lee et al.). The unsafe assumptions are fixed camera pose and unoccluded key tops. ❌ No published benchmark exists for VR passthrough egocentric key-press detection.

### 5.1 Candidate pipelines for VR passthrough (assessment only, none tested)

| Approach | Signal used | Pros | Cons / failure modes for OpenPianoVR | Suitability |
|---|---|---|---|---|
| Frame differencing / background subtraction per key ROI | Temporal intensity change at the front edge of each key | Very cheap; directly tied to physical key motion | Head motion changes every pixel → requires ego-motion compensation (warp by head/camera pose) first; hands entering ROI create false positives; lighting flicker | Candidate baseline after rectification + warping ⚠️ |
| Optical flow (sparse or dense) on rectified keyboard | Flow magnitude/direction in a band near each key's front edge | Robust to global brightness changes; exploits movement direction (key travels toward/away from camera) | Hands produce larger flow than keys; reflections on glossy black keys; CPU/GPU cost | Candidate feature alongside differencing ⚠️ |
| Per-key ROI temporal CNN/RNN (KeyWise/V2N style) | Learned onset/offset from 88 key tiles over time | State of the art on top-view benchmarks; shared weights are small | Needs rectified keyboard (4 annotated corners) and labelled VR-viewpoint data (collect with MIDI); V2N's 125 GFLOPs/s clip is desktop-GPU budget, not on-headset as-is | Offline analysis / server-side scoring first; on-device only with a much smaller model ❌ |
| Hand-pose projection (native joints + calibration) | Projected 3D fingertip/key contact rather than image motion | No vision model; reuses the primary OpenXR input; gives finger attribution directly | Accuracy limited by native tracking + calibration + timestamp alignment; sees the hand, not the physical key (misses presses when the hand occludes the key or tracking drops), so it verifies finger-to-key attribution rather than key travel | Best low-cost verification companion (no camera needed if keyboard pose is known) ⚠️ |
| Audio-visual fusion | Audio transcription + visual key evidence | Audio is strong for pitch/onset; video adds physical key release (sustain pedal hides release in audio — V2N's motivation) | Audio is already OpenPianoVR's output domain; fusing adds complexity; latency/mixing | Not needed for a piano *learning* app that renders its own notes from input; relevant only for analysing external recordings |

### 5.2 Proposed offline-first baseline (speculative, to be prototyped outside the app)

1. **Collect** Quest 3 passthrough frames (or external camera frames) with synchronized MIDI and native OpenXR joints.
2. **Rectify** each frame with the calibrated keyboard homography to a canonical strip (e.g., 88 equal key columns as in KeyWise); mask hands only if a segmenter is available.
3. **Ego-motion compensate** the previous rectified frame using the change in head/camera pose between captures (re-warp) so static keys cancel in the difference; subtract the warped previous frame.
4. **Per-key ROI features:** mean absolute difference and directional optical-flow magnitude in a narrow front-edge band of each key where depression is visible and hands cover least.
5. **Temporal decision:** per-key hysteresis/threshold or a tiny shared 1-D temporal CNN over ~1 s of ROI features; emit key-down/key-up with timestamps.
6. **Evaluate** key F1 at ±50/±100 ms vs MIDI and compare with the native fingertip-based press detector; keep only if it adds measurable recall or cuts false presses.

---

## 6. Calibration CV (keyboard geometry, homography, markers)

Goal: estimate the rigid transform `T_world←keyboard` (keyboard plane pose + key layout) so native fingertip joints and camera pixels can be mapped to the 88 key cells (standard piano: 88 keys, 52 white + 36 black — standard layout assumption; 88 keys per KeyWise/V2N rectification).

| Method | How | Pros | Cons / risks |
|---|---|---|---|
| Manual 4-corner tap | User places controller/hand on the four keyboard corners | Zero CV, no camera needed, deterministic | User error; corners of curved/compact keyboards may be ambiguous |
| Fiducial markers (ArUco/AprilTag) | Temporary jig or stickers at keyboard corners; solvePnP with known marker size + camera intrinsics | Robust detection/ID, metric scale, fast; permissive licences (OpenCV Apache-2.0, AprilTag BSD-2) | Aesthetics/privacy of sticking markers on a real piano; needs a jig or removable labels; markers must not sit on keys |
| Classical CV edges/lines | Hough lines / contours / key-gap detection from a calibration snapshot, then homography | No markers | Glossy black keys, reflections, hands, oblique angles → brittle; needs tuning per piano |
| Learned keyboard/key segmentation | Detect keyboard corners and key tiles (per Suteparuk, Danielsson & Pecina, KeyWise) | Works in cluttered views with enough training data | Needs model, data, NMS/geometry sanity checks; on-device cost |
| Depth-assisted plane fit | Fit keyboard plane from environment depth mesh (Quest via `XR_META_environment_depth`) or future PICO depth | Adds metric plane without markers | Depth mesh resolution near keys unverified ❌; plane alone does not locate individual keys |

**Recommendation:** ship Stage 1 calibration as **manual corner taps with an optional marker-assisted mode**; treat automatic RGB keyboard detection as an optimization only after collecting real keyboard images and verifying reprojection error. Calibration quality metric: corner reprojection error ≤ a few pixels and fingertip-to-key assignment agreement with user taps on ≥95% of probes (suggested targets, not established numbers).

**Geometry notes (standard planar calibration math, for the future implementation):**

- Pixel-to-keyboard map: a plane homography `x_img ~ H · x_key` maps canonical key coordinates (e.g., 88 equal columns) to image pixels. Estimate `H` by DLT from ≥4 point correspondences (corner taps or marker centres; ArUco `solvePnP`/`estimatePoseSingleMarkers` or equivalent), then refine with nonlinear least squares over all corner/edge constraints.
- Metric keyboard pose: with intrinsics `K`, `H` decomposes into rotation columns `r1 = λ K⁻¹ h1`, `r2 = λ K⁻¹ h2`, `t = λ K⁻¹ h3`, with `λ = 1/‖K⁻¹ h1‖` and `R = [r1, r2, r1×r2]` (Gram–Schmidt if noisy). Requires distortion-corrected pixels and accurate `K`; small keyboard size (≈1.2–1.4 m wide for 88 keys) makes pose sensitive to corner pixel error at distance.
- Finger-to-key check: transform `P_tip` from tracking space into camera space with `T_cam←tracking(t_capture)` (interpolated to capture time), project with `K`, then apply `H⁻¹`; the resulting canonical key coordinate gives key index and uncertainty radius from `radius` and depth error.
- Store calibration per session/piano; re-validate when tracking origin resets or the keyboard may have moved.

---

## 7. Feasibility assessment and staged approach

| Stage | Scope | Platforms | Preconditions | Gate to proceed |
|---|---|---|---|---|
| **0 — Native only (baseline)** | Godot 4.8 + Vendors 5.2.1 OpenXR hand tracking, configurable 88-key mapping, scoring state machine | Quest 3, PICO 4, PICO 4 Ultra | None (no camera) | Measure native key-press precision/recall/F1 vs MIDI across devices and tempos (see §9) |
| **1 — Calibration CV (optional)** | Camera bridge for snapshot/keyboard detection OR manual corner calibration only; homography stored per session | Quest 3 first; PICO 4 Ultra if bridge exists; PICO 4/PICO 4 non-Ultra without camera path use manual taps on a virtual keyboard | Camera bridge proof-of-concept (permission, texture access, intrinsics, timestamp) | Calibration reprojection error and fingertip→key assignment improve vs no calibration; setup time acceptable |
| **2 — Camera key-press verification (optional)** | Rectified keyboard ROIs + temporal difference/optical-flow/per-key lightweight classifier; runs only in "verification mode" | Quest 3 (Horizon OS v74+ / tested v83+ resolution), PICO 4 Ultra 5.15.0+ | Stage 1 + measured camera timestamp alignment; ≥ acceptable frame rate/thermal budget | Offline/online key-press F1 on VR passthrough exceeds native-only F1 or reduces false positives at equal recall; latency within budget |
| **3 — Fusion / landmark fallback (research)** | MediaPipe or other landmarks from passthrough frames fused with native joints when native quality is low | Quest 3 / PICO 4 Ultra only | Stages 1–2 + on-device inference benchmarks | Measurable gain in degraded cases (occlusion, crossing, loss) without regressions elsewhere |

**Do not build** an all-camera hand tracking input path for PICO 4 or PICO 4 Ultra as a primary control method: native tracking is already there; camera latency and integration cost dominate.

---

## 8. Risks and open questions

- **Platform/OS gating & permissions:** Quest PCA needs Horizon OS v74+ (v209 for 1728×1728); PICO needs 4 Ultra on 5.15.0+. Camera permission UX and Meta data-use policy (camera data = Device User Data) must be handled; no frame storage by default.
- **No first-party Godot support:** building the camera bridge (OpenXR/Android Camera2/PICO extension → Godot texture + metadata) is the largest engineering risk and is outside application code for now; third-party CameraServer approaches are unverified for Godot 4.8 / Vendors 5.2.1.
- **Latency & sync:** 20–40 ms Quest capture + colour conversion + inference + frame hand-off; camera and OpenXR joint timestamps must be aligned; audio must stay driven by native tracking.
- **Viewpoint mismatch:** head-worn moving camera; keyboard often at the bottom edge/outside the camera rectangle (Meta notes the 1280×960 view is smaller than passthrough FOV); hands/arms occlude keys. ❌ No measured coverage numbers at piano posture yet.
- **Visual confounders:** glossy black keys, reflections, low light, motion blur, white keys blending together.
- **Licensing:** avoid AGPL YOLO unless the whole project adopts AGPL; check model-weight licences separately; PianoVAM/R3-derived datasets are non-commercial (CC BY-NC / CC BY-NC-SA per V2N README) and cannot be shipped as commercial assets.
- **Privacy / store review:** continuous camera access in a learning app may raise store-policy scrutiny; keep verification mode opt-in and on-device.
- **Over-engineering risk:** if native tracking already reaches target accuracy on all three devices, camera CV adds cost without user benefit.
- **Open questions:** What key-press F1 does native tracking reach at piano posture on Quest 3 / PICO 4 / PICO 4 Ultra? Does the keyboard fit in the Quest/PICO camera FOV while seated? Is a camera bridge stable enough under thermal load? Can a tiny per-key ROI model run within a few ms on the XR2 Gen 2 / PICO 4 Ultra chipset? (all ❌)

---

## 9. Minimal experiment plan and metrics

**Goal:** decide with data whether Stage 1/2 CV is warranted, and establish native baselines per device. This plan is a proposal (no experiments run yet).

**Equipment & ground truth**
- Digital piano or keyboard with MIDI out (MIDI timestamps = ground truth); optionally an acoustic/Disklavier if available (cf. PianoVAM).
- Headsets: Meta Quest 3, PICO 4, PICO 4 Ultra (same build, Godot 4.8-stable + Vendors 5.2.1-stable); record OS version and app build.
- Optional CV rig (Stage 2): external 60 fps camera or headset passthrough frames with timestamps, so CV accuracy can be measured independently of the VR camera bridge first.

**Procedure**
- 8–10 participants (Abdlkarim et al. used n=8), each ~20 min: calibration connect, comfort/scale check, then (A) single-hand scales ascending/descending, (B) two-hand chords, (C) short two-hand piece fragments, (D) scripted hand-crossing and occlusion sequence, (E) deliberate tracking-loss (hands leave view/rest), (F) fast passage at 3 tempos.
- Run each condition on each headset; log: MIDI events, OpenXR joint poses/flags/velocities with device & host timestamps, `hand_tracking_source`, frame times, optional camera frames + intrinsics/extrinsics, battery/thermal where available.
- Offline replay produces predictions with the same key-assignment logic as the app; sweep decision thresholds.

**Metrics**

| Metric | Definition | Purpose |
|---|---|---|
| Key-press precision / recall / F1 | Match predicted presses to MIDI notes within ±50 ms and ±100 ms (report both; similar to mir_eval tolerances used by V2N) | Primary go/no-go measure, native vs CV vs fused |
| Onset timing error | Median and IQR of (predicted time − MIDI time) | Detects systematic lag / threshold bias |
| Finger-to-key assignment accuracy | % of matched presses assigned to the MIDI-consistent finger (where fingering is annotated/scripted) | Tests 10-finger capability |
| Per-tip validity / quality | Fraction of frames each fingertip is valid/tracked; app quality score distribution | Quantifies occlusion/tracking loss |
| Tracking-loss & recovery | Loss events per piece, mean loss duration, false presses and stuck notes around transitions | State-machine robustness |
| Calibration error | Corner reprojection error (px); fingertip→key assignment agreement with probe taps; reprojection error in mm at key plane | Stage 1 gate |
| Determinism / repeatability | Same recording replayed twice gives identical output; cross-device rank order | Engineering sanity |
| Cost | Frame-time overhead, CPU/GPU load, memory, battery drain per hour, thermal throttling after 15–20 min | Feasibility on standalone hardware |
| Optional CV-only metrics | Key-press F1 of CV alone, CV compute ms per frame, capture-to-result latency | Justify Stage 2 |

**Recording schema (proposed, one row-set per session):**

| Stream | Fields | Clock / rate |
|---|---|---|
| MIDI ground truth | note number, velocity, note-on/off timestamps, pedal, device id | MIDI clock mapped to host monotonic time |
| OpenXR hand | per hand: `isActive`, `hand_tracking_source`, 26 joint transforms, radii, valid/tracked flags, linear/angular velocities + validity, XR frame time | XR frame timestamps (e.g., 60–90 Hz) |
| App decisions | predicted key-down/up events, assigned finger, quality score, state-machine state | host monotonic time |
| Head / camera pose | tracking-space pose at each XR frame; camera pose at capture time (if CV) | frame timestamps |
| Optional camera frames | image ref, resolution, intrinsics, extrinsics, capture timestamp | 30–60 Hz |
| System | device, OS build, app/plugin/Godot versions, frame times, CPU/GPU load, thermal state, battery level | periodic |

**Experiment ladder (minimum viable programme):**

| ID | Question | Method | Pass / decision signal |
|---|---|---|---|
| E1 | Native key-press accuracy per device | Stages A–F on Quest 3, PICO 4, PICO 4 Ultra; OpenXR joints only; replay and score vs MIDI | Per-device F1 (50/100 ms), onset bias, valid-tip rate, loss events; sets the baseline every CV claim must beat |
| E2 | Calibration quality | Manual 4-corner vs ArUco jig vs automatic edges on ≥3 keyboards; measure corner reprojection error and probe-tap key agreement | Reprojection error small (≤ a few px) and fingertip→key agreement ≥95% (suggested) before any calibration-dependent feature ships |
| E3 | Offline key-press detection from camera | External 60 fps camera or captured passthrough frames + MIDI; compare difference, optical flow and tiny per-key model after homography | Significant F1 gain over E1 or lower false-press rate at equal recall; latency measured |
| E4 | Camera latency & timestamp alignment | Sync key-press motion onset (camera view) vs MIDI click/metronome; compare PCA/PICO timestamps with host clock | Measured end-to-end CV lag consistent with vendor capture latency; alignment error within analysis window |
| E5 | On-headset bridge feasibility | Custom camera bridge on Quest 3 (first), PICO 4 Ultra (second); 20 min play session | Stable ≥30 fps capture with acceptable thermal/battery cost; frame-time impact on XR rendering quantified |
| E6 | Degraded-mode fusion (Stage 3 only) | Fuse MediaPipe/landmark or CV key evidence only when native quality drops (occlusion/crossing) | F1 gain in degraded segments with no regression in normal play |

**Metric definitions (for scripts/reports):**

- One-to-one match per key within tolerance τ: a predicted key-down matches a MIDI note-on of the same key if `|t_pred − t_midi| ≤ τ` (τ = 50 ms and 100 ms reported separately); unmatched predictions are false positives, unmatched MIDI notes are false negatives.
- `Precision = TP / (TP + FP)`, `Recall = TP / (TP + FN)`, `F1 = 2·P·R / (P + R)` (compute micro-averaged over all keys and macro-averaged over pieces; report both).
- `Onset error = t_pred − t_midi` (signed): report median, MAE and IQR; lag-compensate only if the app intentionally delays visuals/audio.
- Finger assignment accuracy: among matched notes with known scripted/annotated fingering, fraction assigned to the correct finger.
- Latency: native = (XR joint sample time − MIDI time) on the same physical event; CV = (prediction time − MIDI time); plus internal stage timings (capture, convert, infer, emit).
- Cost: mean/p95 frame time with and without CV, CPU/GPU utilization, battery %/h, thermal throttling flag.

**Decision rules (suggested thresholds, to be confirmed by the team)**
- If native F1 (50 ms tolerance) is high and consistent across devices (e.g., ≥0.95 and no systematic false-press cluster), **stop at Stage 0/1**; camera verification is not worth its complexity.
- Stage 2 proceeds only if a clear, reproducible failure mode (e.g., specific chords/crossings) is visible in native logs and CV measurably fixes it on offline data before any on-headset bridge investment.
- Stage 3 proceeds only if degraded-mode metrics (occlusion/crossing) improve without frame-time regressions.

---

## 10. Verified vs unverified summary

**Verified (primary sources / local inspection):** Quest PCA prerequisites, permissions, resolutions, vendor tags, 60 Hz/YUV420, 20–40 ms latency, ~45 MB, ~1–2% GPU, rectangular crop, known issues; Unity `PassthroughCameraAccess` exposing intrinsics/pose/timestamp (Meta docs); PICO `XR_PICO_camera_image` existence, dependencies, rev 1 date, capabilities/intrinsics/extrinsics, RGBA8888 raw buffer, PICO 4 Ultra 5.15.0+ / Project Swan PICO OS 6 and permission/video-see-through prerequisites; Khronos inventory extension coverage for runtime hand APIs; Godot 4.8 and Vendors 5.2.1 lacking camera-image APIs (source/binary grep); licences of OpenCV, opencv_contrib, AprilTag, ONNX Runtime, MediaPipe (+model card), TensorFlow, NCNN, YOLOX, Ultralytics; paper titles/DOIs/venues in §5; Pixel 6 MediaPipe latency; V2N reported F1 and efficiency numbers from its repository.

**Not verified (do not present as facts):** any on-device camera-CV latency/accuracy/FPS/thermal result on Quest 3, PICO 4 or PICO 4 Ultra; exact PICO camera resolutions/FPS and capture latency; whether Quest PCA native intrinsics/extrinsics are all available through Camera2 exactly as in Unity; whether the third-party Godot CameraServer route works on Godot 4.8 + Vendors 5.2.1; Quest/PICO camera coverage of a piano keyboard at seated posture; key-press detection performance from egocentric moving passthrough video; on-device latency of MediaPipe/ONNX/NCNN on XR2 Gen 2 or PICO 4 Ultra; exact wording/terms of dataset licences beyond V2N's README summary; whether PICO 4 (non-Ultra) has any undocumented camera-image route; temperature/battery impact of continuous camera streaming.

---

## 11. Sources

- Meta Passthrough Camera API — native overview: https://developers.meta.com/vr/documentation/native/android/pca-native-overview · Unity overview: https://developers.meta.com/vr/documentation/unity/unity-pca-overview · Unity migration/metadata guide: https://developers.meta.com/vr/documentation/unity/unity-pca-migration-from-webcamtexture
- PICO Developer — Camera image data (user device): https://developer.picoxr.com/document/unity/camera-image-data-management
- PICO-hosted OpenXR 1.1.53 Specification with PICO extensions (§12.3 `XR_PICO_camera_image`): https://lf3-static.bytednsdoc.com/obj/eden-cn/sliheh7phbozbps/NativeSDK/3.0.0/NativeSdkSpec.html · PICO supported extensions: https://developer.picoxr.com/document/native/about-extensions
- Internal cross-reference: `docs/PLATFORM_COMPATIBILITY_MATRIX.md` (created in parallel, 2026-12-26) — §3 camera/depth matrix, §6.1–6.4 camera/depth details, §8.2/8.3 device checklists, §11 risks
- Khronos OpenXR 1.1.65 Specification: https://registry.khronos.org/OpenXR/specs/1.1/html/xrspec.html · Khronos OpenXR-Inventory: https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html (JSON: https://github.com/KhronosGroup/OpenXR-Inventory/tree/main/runtimes)
- Godot 4.8 release: https://godotengine.org/releases/4.8/ · Godot OpenXR Vendors 5.2.1-stable: https://github.com/GodotVR/godot_openxr_vendors/tree/5.2.1-stable · local addon `/tmp/opencode/research/vendors/asset/addons/godotopenxrvendors/GodotOpenXRVendors_CHANGES.md`
- Third-party Godot Quest camera note: https://oudeis.co/blog/2025/reading_room_passthrough_camera (unverified third-party blog, June 2025)
- Licences: OpenCV https://github.com/opencv/opencv/blob/4.x/LICENSE · opencv_contrib https://github.com/opencv/opencv_contrib/blob/4.x/LICENSE · ArUco header in main repo https://github.com/opencv/opencv/blob/4.x/modules/objdetect/include/opencv2/objdetect/aruco_detector.hpp · AprilTag https://github.com/AprilRobotics/apriltag/blob/master/LICENSE.md · ONNX Runtime https://github.com/microsoft/onnxruntime/blob/main/LICENSE · MediaPipe https://github.com/google-ai-edge/mediapipe/blob/master/LICENSE · MediaPipe HandLandmarker model card https://huggingface.co/litert-community/MediaPipe-HandLandmarker-Full · TensorFlow https://github.com/tensorflow/tensorflow/blob/master/LICENSE · NCNN https://github.com/Tencent/ncnn/blob/master/LICENSE.txt · YOLOX https://github.com/Megvii-BaseDetection/YOLOX/blob/main/LICENSE · Ultralytics https://github.com/ultralytics/ultralytics/blob/main/LICENSE and https://ultralytics.com/license
- MediaPipe Hand Landmarker guide: https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker · MediaPipe Hands paper: https://arxiv.org/abs/2006.10214
- Key-press/visual piano research: Gorodnichy & Yogeswaran https://doi.org/10.1109/CRV.2006.26 · Suteparuk https://stacks.stanford.edu/file/druid:bf950qp8995/Suteparuk.pdf · Lee et al. https://doi.org/10.1109/WACV.2019.00165 · Kang et al. https://arxiv.org/abs/1910.12539 · Hiranaka et al. https://misoshiruseijin.github.io/documents/ar_piano.pdf · Moryossef et al. https://arxiv.org/abs/2303.03745 · Danielsson & Pecina https://doi.org/10.1007/978-3-032-25305-7_28 · KeyWise https://arxiv.org/abs/2611.04476 · V2N https://arxiv.org/abs/2608.03419 and https://github.com/yonghyunk1m/V2N · PianoVAM https://arxiv.org/abs/2509.08800
- Quest 2 hand-tracking accuracy benchmark (used for latency context): https://doi.org/10.3758/s13428-022-02051-8 · https://pmc.ncbi.nlm.nih.gov/articles/PMC10830632/

*Access date for all URLs: 2026-12-26.*
