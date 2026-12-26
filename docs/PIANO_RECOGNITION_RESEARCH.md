# Piano Recognition, Fingering, Score Formats and OMR — Research Deliverable

**Project:** OpenPianoVR (Godot 4 / OpenXR; Meta Quest 3, PICO 4, PICO 4 Ultra) · **Prepared:** 2026-12-26 · **Status:** research only; no application code changed.

**Scope.** How OpenPianoVR can recognise what is played on a piano with and without MIDI, identify fingers, suggest fingerings, ingest scores, and measure whether no-MIDI modes approach MIDI parity.

**Verification key.** **Verified** = confirmed in a primary source on 2026-12-26. **Unverified** = not found or not tested; must be measured/confirmed before engineering commitment. **Proposed** = OpenPianoVR design recommendation, not an external fact. Licences are summarised from repositories/papers; this is not legal advice.

---

## 0. Executive summary

- **MIDI is authoritative when present.** No camera or audio system in this review matches raw MIDI for note identity, timing, velocity or pedal. Use MIDI for all note/offset/pedal truth and hand tracking only for finger identification and technique feedback.
- **Without MIDI, headset hand tracking is the only plausible all-in-headset route to <100 ms note timing and finger identity on Quest/PICO.** It is unproven at key-contact accuracy: no public Quest 3 or PICO 4 Ultra fingertip/key-contact benchmark was found. Phase 0 must measure it against MIDI ground truth; an external top-down camera is the alternative.
- **Audio transcription is accurate offline, not MIDI-like in real time.** Online research systems report 128–380 ms latency; strict-causal <30 ms work still loses accuracy; Mobile-AMT's 174 ms claim has a reported 10 s latency bug. Audio also cannot see physical key release under the sustain pedal. Use audio as corroboration or host-side/offline fallback, not as the primary real-time timing source.
- **Top-down camera key tracking is the strongest non-contact research direction** (recent video-only onset F1 ≈95–98% on PianoVAM, depending on tolerance), but it assumes a fixed, rectified top-down view. Headset egocentric passthrough views and cross-geometry transfer are unsolved; an external top-down camera is the reliable option.
- **The primary paper (Lee et al., WACV 2019) is frame-level and top-down.** It reports 85.69%/75.37% pressed-key frame accuracy on one-/two-hand Hanon, and >90% finger accuracy from known keys plus hand pose on real pieces, with ring finger F1 0.773. No official code, dataset or licence was located.
- **Fingering suggestion can be an MVP rule/cost optimiser, not an ML model.** Use a dynamic-programming/beam search with hand-size parameter, ergonomic costs and hard playability constraints. Public fingering datasets are mostly non-commercial/academic; even expert humans agree only ~71% on PIG (`M_gen`), so show suggestions as guidance with alternatives.
- **MusicXML is the canonical score format; MIDI is performance data only.** Use a versioned `.opvr` container (proposed) carrying MusicXML, normalised events, fingerings, provenance and licences. **Audiveris is AGPL-3.0, Java desktop-only and not practical on Android/Quest.** Run it as an optional host-side preparation tool, never linked into the app. OMR output always needs human correction.
- **Phase 0 targets are provisional, not facts.** Proposed release gates for no-MIDI: onset F1@50 ms ≥0.95, timing P95 ≤40 ms, glass-to-state P95 ≤100 ms, per-note finger accuracy ≥0.90, chord exact ≥0.92 (2-note)/≥0.82 (3+), ≤2 extra onsets per 100 notes, keyboard calibration RMSE ≤3 mm. Ratify after baseline measurement on both headsets.

---

## 1. Primary paper: "Observing Pianist Accuracy and Form with Computer Vision"

### 1.1 Citation and identity — **Verified**

Jangwon Lee, Bardia Doosti, Yupeng Gu, David Cartledge, David J. Crandall, Christopher Raphael. **"Observing Pianist Accuracy and Form with Computer Vision."** *2019 IEEE Winter Conference on Applications of Computer Vision (WACV)*, Waikoloa, HI, 7–11 Jan 2019, pp. 1505–1513. DOI: [10.1109/WACV.2019.00165](https://doi.org/10.1109/WACV.2019.00165). Author PDF: [iucvl.github.io/papers/piano2019wacv.pdf](https://iucvl.github.io/papers/piano2019wacv.pdf); project entry: [IU CV Lab](https://iucvl.github.io/paperhtmls/piano2019wacv.html). Semantic Scholar Corpus ID 56287622 lists 18 citing records via API ([paper page](https://www.semanticscholar.org/paper/Observing-Pianist-Accuracy-and-Form-with-Computer-Lee-Doosti/82155ad2e32ebbb7581b6e3359b89daf95030f71)).

### 1.2 What it does — **Verified**

- **Goal.** From an ordinary laptop webcam above the keyboard plus audio, estimate (1) which keys are pressed at each frame and (2) which finger presses each pressed key, to enable tutoring on an acoustic piano without MIDI or gloves.
- **Two-stream key-press detector.** Extends SSD object detection: Inception V3 image stream on 300×300 resized top-down frames (source 1920×1080 at 60 fps), late-fused with a four-layer audio CNN on MFCCs (20 coefficients, 100 ms windows = 6 frames, 9 temporal sets, first/second derivatives → 9×20×3 map). Three tasks: localise octave boxes, multi-label classify the pressed note within a single octave (12 keys), and classify which octaves are active. Audio is not used for localisation.
- **Fingering detector.** Same SSD-style network without audio or octave task; the key-press output crops ~30% of the frame to reduce search space. Bootstrapped from an EgoHands-trained hand detector, then manual finger labels on boxes. Video only (audio carries no finger information).
- **Fingering with known keys (pose pipeline).** If pressed keys are already known, Hough/Sobel key localisation plus a 21-joint hand keypoint detector (Simon et al., CVPR 2017); assign the nearest fingertip to each pressed key in image coordinates.
- **Data.** (a) *One Hand Hanon*: 10 videos (Hanon 1–5, 50–120 s), 35,332 frames; train exercises 1–3 (23,555), test 4–5 (11,777). (b) *Two Hands Hanon*: 5 videos (50–240 s), 51,596 frames; train 2–4 (36,115), test 1 and 5 (15,481). (c) *Real pieces*: six pieces at six difficulty levels, five pianists (two professional, two intermediate, one beginner), 65 minutes at 60 fps, ground truth from synchronised MIDI plus manual labels. Ground-truth key state came from MIDI, so the datasets were collected on a MIDI-equipped piano; the model itself uses only camera and microphone.

### 1.3 Reported results — **Verified** (as reported by the authors; different metrics are not directly comparable)

| Evaluation | Metric | Result |
|---|---|---|
| Pressed key, One Hand Hanon | frame classification accuracy | **85.69%** two-stream multi-task; video-only multi-task 82.37%; two-stream without multi-task 75.05%; video-only 56.43%; audio-only 41.10% |
| Pressed key, Two Hands Hanon | frame accuracy (top-2 boxes) | **75.37%** two-stream multi-task; video-only multi-task 65.82%; two-stream without multi-task 65.33%; video-only 46.33%; audio-only 39.63% |
| Fingering detector, One Hand Hanon | mAP | **0.929** with key-press crop vs 0.856 without |
| Fingering from known keys + 21-joint pose, Hanon | accuracy | 99% (one hand), 97% (two hands) |
| Fingering from known keys + pose, real pieces | accuracy / per-finger P–R–F1 | **>90%**; thumb .939/.943/.941, index .958/.928/.943, middle .964/.843/.899, **ring .708/.850/.773**, little .916/.941/.929 |

### 1.4 Limitations and caveats — **Verified unless marked**

1. **Frame-level classification only.** No note events, onset/offset timing, duration, velocity, pedal or score alignment; the two-hand experiment picks the top two boxes per frame. No standard note-onset F1 or timing-error benchmark.
2. **No temporal modelling.** Authors state the approach does not use temporal information; most errors occur during transitions between keys.
3. **Separate models** for key-press detection and fingering; a unified model is future work. Real-time feedback is explicitly left to future work; the Inception V3 + SSD stack has no on-device or XR latency evidence.
4. **Narrow data.** Hanon data are one pianist, white keys only, fixed top-down camera; real pieces use five pianists and 65 minutes. The ~30% crop assumes a consistent camera pose. Hanon-trained fingering degrades on black keys and large chords (Yiruma *Chaconne* example).
5. **Finger confusions.** Ring finger is weakest; most errors are adjacent fingers (3rd/4th) and thumb/index crossover with occlusion. The nearest-fingertip method assumes pressed keys are exactly known (from MIDI in practice).
6. **No official code, dataset or licence located** on author pages, the IU project page, or web search (accessed 2026-12-26). *Unverified* whether data/code exist on request; do not assume reuse rights.

> **Bottom line.** This is a foundational proof of concept for audio-visual key/finger sensing, not a drop-in component. Later work improves accuracy and adds note-level/offset/velocity outputs, but the core constraints — top-down view, known-key dependency for reliable fingering, occlusion and ring-finger ambiguity — remain.

---

## 2. Follow-up and related work

The primary paper is cited by work on audio-visual transcription, piano skill assessment and visual piano transcription (e.g. Koepke et al. 2020; Parmar et al. 2021; Zhao et al. 2023; Li et al. 2024). Below is a verified selection; "Code/licence" reflects what was found on 2026-12-26.

| Work | Contribution and verified result | Code / data / licence status |
|---|---|---|
| **MacRitchie & McPherson 2015**, *Frontiers in Psychology* 6:702, [DOI](https://doi.org/10.3389/fpsyg.2015.00702) | Fuses optical finger motion capture with capacitive TouchKeys touch events on an acoustic grand; touch sensors give contact timing, camera assigns finger identity after spatio-temporal alignment. | No public code found; licence not verified. |
| **Akbari & Cheng 2015**, *IEEE Trans. Multimedia* 17(12):2113–2121, [DOI](https://doi.org/10.1109/TMM.2015.2473702) | claVision: camera-only real-time piano transcription; precursor cited by Lee et al. | Code/licence not verified. |
| **Koepke, Wiles, Moses, Zisserman 2020**, ICASSP, [DOI](https://doi.org/10.1109/ICASSP40776.2020.9053115), [project](https://www.robots.ox.ac.uk/~vgg/research/sighttosound/) | *Sight to Sound*: ResNet-18 visual onset transcription from top-view video; **PianoYT** (>20 h YouTube, Onsets-and-Frames pseudo-labels); onset F1 **66.63** on PianoYT; fusing audio+video helps under noisy audio. | PianoYT data **CC BY 4.0**; code not located. |
| **Kang, Kim, Yoon 2019**, arXiv[:1910.12539](https://arxiv.org/abs/1910.12539) | *Virtual Piano using Computer Vision*: Hough/threshold keyboard localisation + per-key CNN; key on/off accuracy 92.0% white / 94.1% black; 5-level intensity only 53.2%/57.8%. | Code/licence not verified. |
| **Parmar, Reddy, Morris 2021**, IEEE MMSP, [arXiv](https://arxiv.org/abs/2101.04884) | *Piano Skills Assessment*: multimodal piano skill-assessment dataset and audio/video baselines; cites Lee et al. | arXiv paper **CC BY 4.0**; [repo](https://github.com/ParitoshParmar/Piano-Skills-Assessment) has no licence file; data via Google Drive link in repo. |
| **Moryossef, Elazar, Goldberg 2023**, arXiv[:2303.03745](https://arxiv.org/abs/2303.03745) | Video + synchronised MIDI → fingering labels; **F1 97%** on 6,894 notes from 5 manually labelled pieces; **APFD** 90 pieces / 155,107 notes. | arXiv paper **CC BY-SA 4.0**; official code/repo and APFD download not located — *unverified*. |
| **Labrou, Zaman, Turkyasar, Davis 2023**, CHI EA, [DOI](https://doi.org/10.1145/3544549.3585838) | MR piano learning with visualised teacher hand traces; dataset of 6 performances (3 pianists), motion capture + MIDI + MusicXML. | Dataset "shared openly" per abstract; licence/URL not verified. |
| **Zhao, Wang, Cai 2023**, *Applied Sciences* 13(13):7431, [DOI](https://doi.org/10.3390/app13137431) | ResNet audio-visual fusion for piano skill-level assessment (PISA dataset); cites Lee et al. | Paper **CC BY 4.0**; code/licence not verified. |
| **Li et al. 2024**, *IEEE/ACM TASLP* 32:3618–3630, [DOI](https://doi.org/10.1109/TASLP.2024.3426303) | Two-stage audio-visual fusion with cross-attention; reports **F1 98.60%** on OMAPS2 (authors' protocol). | Paper **CC BY-NC-ND 4.0**; [code repo](https://github.com/itec-hust/AMT_project) has **no licence file** (all rights reserved by default). |
| **Zivanovic, Pilkov, Cancino-Chacón 2025**, IJCAI, [DOI](https://doi.org/10.24963/ijcai.2025.1138), [arXiv](https://arxiv.org/abs/2411.09037) | **PPAN**: ViT visual transcription + offset prediction; introduces **R3** (31 h, 62 sessions, 2 pianists, silent-system pianos); onsetwise F **0.87** on R3s, 0.40 zero-shot PianoYT, 0.68 after fine-tuning; predicts offsets. | [Code](https://github.com/Chromeilion/ppan) has no licence file; [R3 data](https://zenodo.org/records/15921293) **CC BY-NC-SA 4.0**. |
| **Gan, Wang, Wu, Zhu 2025**, ICLR, [arXiv](https://arxiv.org/abs/2406.09326) | **PianoMotion10M**: 116 h bird's-eye piano video, 1,966 pairs, ~10M hand-pose annotations; benchmark for generating hand motion from audio, not finger labels. | Code **Apache-2.0**; dataset **CC BY-NC 4.0**; paper arXiv **CC BY-NC-SA 4.0**. |
| **Kim et al. 2025**, ISMIR, [arXiv](https://arxiv.org/abs/2509.08800), [project](https://yonghyunk1m.github.io/PianoVAM/) | **PianoVAM**: ~21 h, 106 solo recordings, 10 amateur pianists, 38 composers, top-view 1080p60 + audio + Disklavier MIDI + 21 hand landmarks + semi-automatic fingering labels (~3 ms sync). Benchmarks audio-only and audio-visual transcription. | Code **CC BY-NC 4.0**; dataset **CC BY-NC 4.0**. |
| **Liu, Chen, Grüner, Koepke 2026**, [project](https://timbermorph.github.io/PianoVid-R/), [code](https://github.com/Timbermorph/PianoVid-R) | **PianoVid-R / PianoLite**: 39.6 h overhead video of 80 pianists on one Disklavier, 814,554 onsets, MIDI + video-derived fingering labels (98% coverage); joint notes+fingers from video: **92.6 note F1, 80.9% fingering** on PianoVid-R (Lee et al. baseline 26.3 / 47.4 under their protocol). | Code **MIT**; dataset and checkpoints **CC BY-NC 4.0**. |
| **Kim, Sohn, Nam, Lerch 2026**, ISMIR, [arXiv](https://arxiv.org/abs/2608.03419) | **V2N**: video-only onset, physical key-release offset, key-hold and velocity heads (28.2 M params, 125 GFLOPs/s, RTF ≈0.04 on RTX 5080); PianoVAM onset F1 **94.7/97.0** at 50/100 ms, +offset 89.5/95.5, +velocity 82.8/84.5; R3s onset 78.8/91.7. Cross-dataset transfer collapses; no sustain-pedal control prediction. | Code **MIT**; weights follow data: **CC BY-NC 4.0** (PianoVAM) / **CC BY-NC-SA 4.0** (R3). |
| **Chatzigiannis, Panagou, Koziri 2026**, arXiv[:2611.04476](https://arxiv.org/abs/2611.04476) | **KeyWise**: 1.3 M-param per-key ROI + shared RNN; PianoVAM onset F1 **95.0/97.8** at 50/100 ms, +offset 97.0 and +velocity 89.4 at 100 ms; needs fine-tuning for new recording conditions. | No code or licence located (arXiv preprint; *unverified*). |
| **Bae et al. 2026**, ISMIR, [arXiv](https://arxiv.org/abs/2607.27296) | **SKY-Piano**: 11 h, 19 pianists (7 pro/12 amateur), 120 Hz hand/body mocap, up to 4-view video, audio, MIDI, MusicXML scores, pseudo-fingering labels (~3 ms alignment). | Paper **CC BY 4.0**; dataset released per-modality terms; pipeline code via [project page](https://joonhyungbae.github.io/skypiano/), licence not verified. |

**Synthesis.** The field has split into (a) **contact/top-down visual transcription**, now reaching note-level onset/offset/velocity on controlled datasets, and (b) **finger attribution**, usually solved *after* notes are known (from MIDI, or from a strong note detector). No reviewed system delivers both open-loop (no MIDI, no fixed external camera) at headset latency.

---

## 3. Piano key recognition without MIDI

### 3.1 What must be inferred

A playable event needs `(pitch, onset_time, offset_time, velocity/dynamics, hand, finger, confidence, provenance)`. A **contact** event occurs when flesh reaches the key surface and depresses it; a **sound** onset occurs slightly later (hammer/string). Audio observes sound, camera observes key motion, hand tracking observes the hand. They are different physical events and must not be conflated.

### 3.2 Hand-based contact estimation from tracked fingertips

**Available signals — verified.** OpenXR `XR_EXT_hand_tracking` gives **26 joints** per hand ([spec](https://registry.khronos.org/OpenXR/specs/1.1/man/html/XR_HAND_JOINT_COUNT_EXT.html)), joint poses and optional velocities ([extension text](https://github.com/KhronosGroup/OpenXR-Docs/blob/main/specification/sources/chapters/extensions/ext/ext_hand_tracking.adoc)); the Khronos support report lists it on Quest 3, PICO 4 and PICO 4 Ultra ([inventory](https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html)). PICO advertises 60 Hz high-frequency hand tracking on PICO 4 Ultra ([PICO](https://developer.picoxr.com/pico4-ultra)). With a camera, [MediaPipe Hand Landmarker](https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker) returns 21 landmarks incl. world coordinates; Google's Pixel 6 benchmark for the full model is 17.12 ms CPU / 12.27 ms GPU. MediaPipe's model card reports larger landmark error toward fingertips and on blurry/occluded joints; landmarks are **skeletal**, not skin surface ([model card](https://storage.googleapis.com/mediapipe-assets/Model%20Card%20Hand%20Tracking%20%28Lite_Full%29%20with%20Fairness%20Oct%202021.pdf), [landmark semantics](https://discuss.ai.google.dev/t/clarification-on-the-world-landmark-coordinates-of-the-mediapipe-hand-landmarker/86489), [coordinate discussion](https://github.com/google-ai-edge/mediapipe/issues/742)).

> **Unverified / critical.** No public benchmark gives sub-centimetre fingertip or key-contact accuracy for Quest 3 or PICO 4 Ultra OpenXR hand tracking at a piano keybed. Runtime hand tracking is tuned for gross gestures/pinch. Treat mm-level contact accuracy as a Phase 0 hypothesis.

**Verified evidence on finger attribution when notes are known.**
- Lee et al. 2019: nearest fingertip from 21-joint pose + known pressed keys → 99%/97% on Hanon, >90% on real pieces; ring finger F1 0.773 and thumb/index crossover errors.
- PianoVAM 2025: MediaPipe landmarks + keyboard geometry + z-depth/floating-hand check + heuristic candidate scoring; on a 1,500-note audit across 10 pieces, **95.6% precision** for automatically assigned fingers, with **13.0% of notes having no candidate and 5.1% multiple candidates** (weighted; excluding the Ravel outlier, 9.4% and 5.2%). Ambiguous notes required a human GUI. In v1.2, 88.2% of 1,800 manually checked notes received a label, of which 95.7% were correct ([Hugging Face card](https://huggingface.co/datasets/PianoVAM/PianoVAM_v1)).
- Moryossef et al. 2023: 97% F1 assigning fingers to known notes from video+MIDI; APFD labels are machine-generated.
- **Implication:** high finger accuracy depends on top-down visibility and, usually, already knowing the notes. Open-loop note+finger detection from headset hand tracking is a harder, unvalidated problem.

**Proposed contact estimator (design, not validated).**
1. **Calibrate a keyboard frame.** Fit key polygons (88-key default; support 61/76; octave span 164–165 mm, white key ≈23.5 mm, black ≈13.7 mm average — [Lipke-Perry et al. 2019](https://journals.sagepub.com/doi/10.1177/2059204319870733)). Calibrate via four-corner tap/homography, ArUco markers, or tracked keyboard anchors; store in session profile. Recalibrate when tracking origin shifts.
2. **Finger-surface point.** OpenXR/MediaPipe landmarks are joint centres. Add a per-finger radius/thickness offset along the distal phalanx (initial 7–10 mm; tune per user). Do not trust landmark `z` from MediaPipe as metric camera depth.
3. **Filter.** Predict fingertip position/velocity in keyboard frame (constant-velocity Kalman or One-Euro filter); reject jumps inconsistent with hand kinematics; keep per-finger track quality `q`.
4. **Score each finger–key pair.** Initial heuristic: `S(f,k,t) = P_lateral(x_f | key k) · P_along(y_f) · σ((d_contact − depth_f)/τ_z) · (1 + κ·v_down) · q_f(t)` where `depth_f` is fingertip height above key surface, `v_down` is downward speed, and `d_contact` compensates finger radius. Assign with one-finger-per-key one-to-one matching per hand (Hungarian/greedy with margin); keys absent from the keyboard → invalid.
5. **Hysteresis and debounce.** Separate onset threshold `θ_on` > release threshold `θ_off`; onset requires crossing for 2–3 consecutive frames (60 Hz → 33–50 ms) or accumulated evidence; release requires 2 consecutive low scores or lateral exit. Do not emit note-off on a single dropped frame. Keep the assigned finger while the key is held. Repeated notes need a clear release/re-impact dip; finger substitution is a separate event. *Initial constants must be tuned in Phase 0.*
6. **Confidence.** Convert raw scores/margins to calibrated probabilities (Platt/isotonic on held-out calibration trials per device, lighting and user) and check reliability/log-loss. Define onset as `CONFIRMED/ESTIMATED` only when top-1 margin exceeds a calibrated threshold; report top-2 finger alternatives.
7. **Dynamics.** Estimate key-strike strength only as coarse bands (e.g. soft/medium/loud) from downward velocity and deceleration; never present it as MIDI velocity unless calibrated against a MIDI piano.

**Failure modes → mitigations (proposed).**

| Failure | Effect | Mitigation |
|---|---|---|
| Self-occlusion, hand overlap, headset FOV/lighting, fallboard | Missing/ghost fingertips, wrong hand | Per-finger quality `q`; decay confidence, do not instantly release; ask user to reposition; optional external camera |
| Ring vs middle, thumb/index crossover | Misattributed fingers | Adjacent-finger priors, top-2 margin → UNCERTAIN; score-informed expectations only after onset; never nearest-fingertip alone |
| Chords / rolled chords | Multiple fingers compete for nearby keys | One-to-one assignment; timing-aware hand pose; chord-level finger-set confidence |
| Calibration drift / non-88-key or mini keys | Wrong key mapping | Per-session calibration check; key-count/layout selection; drift monitor |
| Fast repeated notes / key bounce | Missed double strikes or duplicate onsets | Refractory window, release-dip detector, velocity reversal check; audio corroboration |
| Tracking loss | Spurious offsets or dropped notes | Hold state 150–250 ms, then UNCERTAIN/INVALID; measure recovery time |

### 3.3 Visual key-motion detection (camera)

**Verified state of the art (top-down, rectified video).**

| System | Setting / data | Verified reported accuracy (authors' protocols) | Notes |
|---|---|---|---|
| Sight to Sound (2020) | PianoYT (19.2 h in later counts), top-view | onset F1 **66.63** (PianoYT) | Onsets only; pseudo-labels from Onsets and Frames |
| Virtual Piano (2019) | 28 videos, 10 players | key on/off 92.0% white / 94.1% black; intensity 53.2%/57.8% | Early per-key CNN; no note-level F1 |
| PPAN (2025) | R3 (31 h, 2 pianists, 2 silent pianos) | onsetwise F **0.87** on R3s; **0.40** zero-shot PianoYT; **0.68** fine-tuned; notewise 0.57 on R3x | ViT; adds offset heads; code no licence |
| V2N (2026) | PianoVAM / R3 | PianoVAM onset F1 **94.7/97.0** @50/100 ms, +offset 89.5/95.5, +velocity 82.8/84.5; R3s onset 78.8/91.7 | 28.2 M params; RTF ≈0.04 on RTX 5080 GPU; physical key release, no sustain pedal |
| KeyWise (2026) | PianoVAM / PianoYT | PianoVAM onset F1 **95.0/97.8** @50/100 ms with 1.3 M params; PianoYT 69.4 @100 ms after PianoVAM pre-training | Lightweight per-key; needs fine-tuning for new conditions; no code |
| PianoLite / PianoVid-R (2026) | PianoVid-R (39.6 h, 80 pianists) | note F1 **92.6**, fingering **80.9%** | Joint notes+fingers; data/checkpoints non-commercial |

**Feasibility and limitations.**
- **Camera geometry is everything.** All strong results use a fixed overhead/keyboard-aligned view (PianoVid-R rectifies to 800×144 grayscale at 25 fps). V2N reports cross-dataset onset F1 collapsing to near zero because the same pixel column maps to different keys after fixed 800×144 warping; geometry-invariant calibration is open. PianoLite says a few minutes of video from a new piano are enough to adapt, and KeyWise says fine-tuning is needed for new recording conditions.
- **Offsets and pedals.** Video can observe physical key release (V2N +offset F1 89.5 @50 ms on PianoVAM) but does not observe sustain-pedal state; audio offsets are pedal-extended, not physical release.
- **Headset cameras.** Quest 3/3S expose forward-facing passthrough cameras via the [Passthrough Camera API](https://developers.meta.com/vr/documentation/unity/unity-pca-overview) (Horizon OS v74+, `CAMERA` or `HEADSET_CAMERA` permission, passthrough enabled; intrinsics/extrinsics/timestamps). PICO provides camera-image APIs for on-device capture ([PICO](https://developer.picoxr.com/document/unity/camera-image-data-management)). But these cameras face forward from the headset: seated over a keyboard they give an oblique, head-motion-affected, hand-occluded view. **No verified study shows VPT accuracy from Quest/PICO passthrough cameras**; an external top-down camera feeding a companion device is the lower-risk path.
- **Cost.** V2N is desktop-GPU real-time (RTF ≈0.04 on RTX 5080); KeyWise's 1.3 M params are promising for mobile, but no headset benchmark exists. *Unverified on Quest 3 / PICO 4 Ultra.*

### 3.4 Acoustic / polyphonic pitch detection and piano transcription

**Model landscape — verified facts; treat cross-paper F1 numbers as non-comparable (different datasets/tolerances).**

| Model / source | Reported accuracy | Latency / real-time | Code, weights, licence |
|---|---|---|---|
| **Onsets and Frames** — Hawthorne et al., ISMIR 2018, [arXiv](https://arxiv.org/abs/1710.11153) | 94.80% onset F1 on MAESTRO as cited by Kong 2021; outperformed by later work, especially on offsets | Offline; an experimental TFLite demo runs pipelined on Raspberry Pi 4 over 4 cores; no official on-headset latency | [Magenta code](https://github.com/magenta/magenta/tree/main/magenta/models/onsets_frames_transcription) **Apache-2.0**; repo archived Jan 2026; [TFLite demo](https://github.com/magenta/magenta/blob/main/magenta/models/onsets_frames_transcription/realtime/README.md) |
| **High-resolution piano transcription** — Kong et al., IEEE/ACM TASLP 2021, [arXiv](https://arxiv.org/abs/2010.01815) | **96.72%** onset F1, **91.86%** pedal-onset F1 on MAESTRO | Offline; no streaming latency reported | [Code](https://github.com/bytedance/piano_transcription) Apache-2.0; [inference package](https://github.com/qiuqiangkong/piano_transcription_inference) MIT; [weights](https://zenodo.org/records/4034264) **CC BY 4.0** |
| **MT3** — Gardner et al., ICLR 2022, [arXiv](https://arxiv.org/abs/2111.03017) | Multi-instrument seq2seq transcription (T5X); not piano-specialist | Offline/Colab; heavy | [Code](https://github.com/magenta/mt3) **Apache-2.0** (no mobile path verified) |
| **Basic Pitch** — Bittner et al., ICASSP 2022, [arXiv](https://arxiv.org/abs/2203.09893) | Lightweight instrument-agnostic polyphonic note + pitch-bend transcription | **Not real-time as shipped**: overlapping ~2 s windows, post-processing expects whole output per maintainers ([#19](https://github.com/spotify/basic-pitch/issues/19), [#108](https://github.com/spotify/basic-pitch/issues/108)); runtime inference faster than real time | [Code/data](https://github.com/spotify/basic-pitch) **Apache-2.0**; TF, CoreML, TFLite, ONNX available |
| **Transkun v2** — Yan & Duan, ISMIR 2024, [arXiv](https://arxiv.org/abs/2404.09466) | Note onset F1 0.9832 (MAESTRO v3, model card); predicts offsets, velocity, pedals | Offline; CPU/GPU inference; no verified real-time benchmark | [Code](https://github.com/Yujia-Yan/Transkun) **MIT**; checkpoints trained on MAESTRO (CC BY-NC-SA 4.0); commercial weight use asked but unanswered ([#43](https://github.com/Yujia-Yan/Transkun/issues/43)) |
| **Onsets & Velocities** — Fernandez, EUSIPCO 2023, [arXiv](https://arxiv.org/abs/2303.04485) | 3.1 M params; onset F1 96.78%, onset+velocity F1 94.50% on MAESTRO; 24 ms frame resolution | Authors provide a real-time demo; Mobile-AMT's comparison lists 4–9 s delay, so real-time claim needs independent verification | [Code](https://github.com/andres-fr/iamusica_training) **GPL-3.0** (copyleft; check app implications) |
| **PAR** — Kwon, Jeong, Nam, IEEE/ACM TASLP 2024, [arXiv](https://arxiv.org/abs/2404.06818) | 320 ms latency; PAR 19.6 M / 97.01 onset F1; compact 2.5–2.7 M / 96.03 | Online block inference, **320 ms** latency (128 ms variant drops accuracy) | [Repo](https://github.com/TaegyunKwon/PARpiano) contains README/docs only; no licence/code verified |
| **Streaming seq2seq** — Wei et al., ISMIR 2024, [arXiv](https://arxiv.org/abs/2503.01362) | **380 ms** latency; 96.52 onset F1, 89.44 onset+offset F1 on MAESTRO; joint sustain-pedal detection | Streaming, hundreds of ms | Code availability/licence not verified |
| **Mobile-AMT** — Kusaka & Maezawa, EUSIPCO 2024, [paper](https://eurasip.org/Proceedings/Eusipco/Eusipco2024/pdfs/0000036.pdf) | 5.9 M params; 96.30 note F1, 76.80 note+offset F1, 75.53 onset+offset+velocity F1 on clean MAESTRO; RTF 0.25/0.35/0.60 on MacBook/iPad/Pixel 6 | Reported 174 ms, **but Hu et al. 2025 identify a non-causal squeeze op adding 10 s latency** | Code availability/licence not verified |
| **Minimum-latency causal baseline** — Hu, Peter, Schlüter, Widmer, ISMIR 2025, [arXiv](https://arxiv.org/abs/2509.07586) | Eliminates non-causal ops; shows accuracy drop from strict causality and a preprocessing-latency/accuracy trade-off at 10–30 ms tolerances | Targets 10–30 ms; strictly causal | [Code + checkpoint](https://github.com/huispaty/rtt) **Apache-2.0** |

**Practical reading for OpenPianoVR.**
- **Offline/host tagging, practice reports and file transcription are feasible now** with Apache/MIT-licensed models. `Basic Pitch` is the easiest small integration; `Onsets and Frames`/`Kong`/`Transkun` are stronger piano-specialists but heavier and mostly MAESTRO-trained.
- **Live in-app audio note detection is not a MIDI substitute.** Published online systems are 128–380 ms; strict-causal 10–30 ms systems lose accuracy; Mobile-AMT's real-time claim is compromised. Processing a 2 s Basic Pitch window is fast, but algorithmic lookahead and whole-clip post-processing dominate latency.
- **No official Quest 3 / PICO 4 Ultra benchmark was found** for any of these models. A community LiteRT port reports ~4.4 ms per 2 s Basic Pitch window on a Pixel 8a ([Hugging Face](https://huggingface.co/litert-community/Basic-Pitch-LiteRT)) — *unverified* and not an official Spotify artefact; it does not solve window/post-processing latency.
- **Physical limits.** Audio cannot recover key release under sustain pedal (motivation of V2N); with pedal, audio offsets are pedal-extended. PianoVAM shows audio-only F1 at 0 dB noise dropping to **57.2** (Onsets and Frames) vs **89.2** after adding visual verification; reverberation gave 64.4 → 64.8. Mobile-AMT reports its augmentation improves note F1 by **14.3 points** on realistic recordings. Dense polyphony, velocity, and offset remain weak points (e.g. PianoVAM Onsets-and-Frames Combined: Note 95.2, w/ Offset 73.5).

**Acoustic piano vs digital piano — verified differences.**
- MAESTRO is acoustic Yamaha Disklavier grand performances from the International Piano-e-Competition (~3 ms audio–MIDI alignment, **CC BY-NC-SA 4.0**) ([MAESTRO](https://magenta.tensorflow.org/datasets/maestro)). Most transcription models are trained on it.
- Real practice rooms differ in piano timbre/tuning, room acoustics, background noise and microphone quality; Mobile-AMT's augmentation explicitly targets these four shifts. PianoVAM (amateur daily practice, Disklavier) has higher pedal usage than MAESTRO.
- A non-MIDI **digital** piano can optionally provide a clean **line-out/USB-audio** signal, removing room/microphone noise and making audio corroboration much easier — but line-in still cannot beat the algorithmic latency, and capture hardware adds cost.

### 3.5 Audio-visual multimodal approaches — **Verified**

- Lee et al. 2019 is an early end-to-end audio-visual key/finger model; audio raises key accuracy mainly by resolving visual occlusion, video resolves harmonic ambiguity.
- Koepke et al. 2020 showed audio+video improves transcription when audio is noisy/corrupted.
- PianoVAM 2025 benchmarks visual post-processing/fusion: visual information helps most in noise/reverb and is complementary to audio (numbers above). This is separate from headset egocentric video and still needs a good keyboard view.
- Li et al. 2024 reports high same-dataset F1 (98.60% on OMAPS2) with cross-attention fusion; no headset evidence, and its code repo has no licence file.
- **Caveat:** all fusion gains are reported on datasets with synchronised, fixed views and clean/controlled or purpose-degraded audio. No reviewed paper demonstrates audio-visual polyphonic transcription on Quest/PICO passthrough streams in real time.

### 3.6 Sensor fusion, provenance and event states — **Proposed**

**Source authority (highest first).**
1. **Virtual keyboard touch / internal input** → authoritative note on/off/velocity/position.
2. **MIDI (USB or BLE)** → authoritative notes, velocity, pedals, channel; BLE latency/jitter must be calibrated separately; use timestamped host receipt in session clock.
3. **Score-aligned acoustic/hand/camera evidence** in guided practice → constrains expected pitch set, but never fabricates a note without physical evidence.
4. **Hand contact** → primary note/finger proposal in non-MIDI modes (timing from contact estimate, not audio).
5. **Camera key-state detection** → independent key-state evidence; if an external top-down camera exists it can outrank hand contact for pitch/timing, with hand tracking for finger ID.
6. **Audio transcription/onset detection** → corroboration and fallback; lowest timing authority.

**Event states.**

| State | Example evidence | Scoring/UI behaviour |
|---|---|---|
| `CONFIRMED` | Virtual/MIDI event; or hand contact and audio/camera onset agree within tolerance with calibrated high confidence | Count fully; solid feedback |
| `ESTIMATED` | Single primary source above high threshold (e.g. unambiguous hand contact, no audio match yet; or audio-only onset with lost hand tracking) | Count with lower weight or show neutral feedback; log source |
| `UNCERTAIN` | Finger margin below threshold, ring/adjacent ambiguity, chord overlap, occlusion, sources disagree by 50–150 ms, tracking stale | Do not penalise; show prompt/"needs review"; exclude from mastery metrics |
| `INVALID` | Duplicate within refractory, impossible pitch/key, evidence below floor, stale tracking, conflicting sources beyond 150 ms | Drop/ignore; never show as a played note |

**Timestamp alignment (proposed).**
- One **session monotonic clock** in microseconds. Every observation stores `t_capture` (sensor/hardware clock) and `t_rx`; convert to session time using per-source offset and drift estimated during calibration.
- **MIDI:** wired USB first; timestamp at host receipt; separately calibrate BLE MIDI offset. Do not trust file timestamps for live events.
- **OpenXR hands:** joint poses are located for a frame/predicted display time; there is no per-fingertip capture timestamp. Attach frame time, and estimate contact-to-reported latency from a tap calibration against MIDI/audio clicks; store per-device offset.
- **Camera:** use driver/hardware timestamps and camera intrinsics/extrinsics (Quest Passthrough Camera API exposes them); align to session clock; compensate known frame exposure/transfer delay.
- **Audio:** timestamp audio frames at capture; estimate buffer + model latency via loopback/click calibration; account for lookahead.
- **Matching windows (initial, tune in Phase 0):** same-note cross-source association ±80 ms (relax to ±150 ms for audio-only); finger-attribution window around onset −60…+40 ms; held-note release must persist ≥2 frames or ≥40 ms. Store raw observations for offline re-scoring.

---

## 4. Automatic piano fingering

### 4.1 Datasets (verified)

| Dataset | Content and scale | Access / licence | Caveats |
|---|---|---|---|
| **PIG** (Nakamura et al. 2020) | 150 classical pieces/sections, **309 fingerings**, 100,044 fingered notes; Bach/Mozart/Chopin subsets with ≥4 pianists each | Registration; **non-profit, academic use only**; cite Nakamura 2020; not redistributable ([site](https://beam.kisarazu.ac.jp/research/PianoFingeringDataset)) | Expert fingerings actually used; one excerpt per piece (~20 bars); v1.12 (2022) |
| **ThumbSet** (Ramoneda et al. 2022) | 2,523 MuseScore pieces, ~52% of notes annotated; 178,737 windows | [Zenodo](https://zenodo.org/records/6433702); request-only; stated **non-profit and academic research only** | Partial, noisy, crowdsourced annotations |
| **APFD** (Moryossef et al. 2023) | 90 pieces, 155,107 notes; auto-labelled from video+MIDI | Paper **CC BY-SA 4.0**; official dataset download/repo not located | Machine labels; availability *unverified* |
| **PianoVAM** (2025, v1.2) | 106 solo recordings (~21 h); 1,050,966 notes; fingering for 106 recordings; manual GT for 11 recordings | [Hugging Face](https://huggingface.co/datasets/PianoVAM/PianoVAM_v1); **CC BY-NC 4.0** | Semi-automatic labels; on 1,800 manual notes, 88.2% labelled, 95.7% of those correct; quality varies by recording |
| **PianoVid-R** (2026) | 39.6 h video, 80 pianists, 814,554 onsets, finger labels for 98% of onsets | Hugging Face gated; **CC BY-NC 4.0** | Fingering from video reconstruction; 97.1% agreement on 1,000 test frames |
| **PianoMotion10M** (2025) | 116 h, ~10M hand-pose frames (not finger labels) | Code Apache-2.0; dataset **CC BY-NC 4.0** | Motion generation; inferred MANO poses, not contact truth |
| **SKY-Piano** (2026) | 11 h, 19 pianists, 35 pieces; 120 Hz hand/body mocap, audio, MIDI, MusicXML, pseudo-fingering | Paper CC BY 4.0; **per-modality dataset terms** via [project page](https://joonhyungbae.github.io/skypiano/) | Pseudo-fingering labels; data licence varies by modality |

> **Licence warning.** PIG, ThumbSet, PianoVAM, PianoVid-R, PianoMotion10M and MAESTRO all restrict commercial use. Do not commit them to the OpenPianoVR repo, ship them in builds, or train shipped models on them without permission/legal review. Commercial-friendly fingering training data is a gap.

### 4.2 Algorithms and evidence (verified)

| Approach | Representative work | Evidence / notes | Availability |
|---|---|---|---|
| Rule/cost model + DP | Parncutt et al. 1997, *Music Perception* 14(4):341–382, [DOI](https://doi.org/10.2307/40285730); Al Kasimi, Nichols & Raphael, ISMIR 2007 ([PDF](https://ismir2007.ismir.net/proceedings/ISMIR2007_p355_kasimi.pdf)) | Parncutt: 12 ergonomic rules for melodic fragments; Al Kasimi: chord-level trellis DP with vertical/horizontal costs | Parncutt/Jacobs/Hart reference implementations in **pydactyl (MIT)**; no code for Al Kasimi |
| HMM / Viterbi | Nakamura, Saito & Yoshii 2020, *Information Sciences* 517:68–85, [arXiv](https://arxiv.org/abs/1904.10237) | 3rd-order HMM on PIG test: `M_gen` **64.5**, `M_high` 71.0, `M_soft` 85.5, `M_rec` 77.8; human reference 71.4/79.1/90.8/84.3. Reported HMM inference 0.30–0.66 ms in Ramoneda et al.'s timing comparison | C++ source public ([demo page](https://statpianofingering.github.io/demo.html)); **no explicit licence found in package** |
| Autoregressive neural | Ramoneda et al. 2022, ACM MM, [DOI](https://doi.org/10.1145/3503161.3548372), [PDF](https://eita-nakamura.github.io/articles/Ramoneda_PianoFingeringFromPartiallyAnnotatedScores_2022.pdf) | ArLSTM (pitch) and ArGNN (polyphonic graph) + beam search, pre-trained on ThumbSet, fine-tuned on PIG. ArGNN both hands: `M_gen` **66.84**, `M_high` 72.62, `M_soft` 86.83; reported inference **161.7 ms** (HMM2 0.49 ms) in their timing comparison | [Code](https://github.com/PRamoneda/Automatic-Piano-Fingering) **MIT**; requires PIG/ThumbSet downloads |
| Frequency/prior neural | Zhao, Guan, Li 2022, *EURASIP JASMP*, [DOI](https://doi.org/10.1186/s13636-022-00237-8), [arXiv](https://arxiv.org/abs/2108.09058) | Pitch-difference fingering match (BiLSTM + hand-crafted playability rules); reports gains over 3rd-order HMM with zero unplayable transitions | No official code located |
| Checklist + RL | Srivatsan & Berg-Kirkpatrick, ISMIR 2022, [arXiv](https://arxiv.org/abs/2209.05622) | Maintains recent-prediction checklist; penalises disfluent patterns (hops, smears, crossed chords); argues per-note accuracy alone is insufficient | Code not located; paper CC BY 4.0 |
| Reinforcement learning | Ramoneda et al. 2021 [arXiv](https://arxiv.org/abs/2111.08009) [code MIT](https://github.com/PRamoneda/RL_PianoFingering); Gao et al. 2023 [DOI](https://doi.org/10.3390/app132011321) [PianoFingering.jl GPL-3.0](https://github.com/JuliaMusic/PianoFingering.jl) | Model-free / model-based RL to reduce hand motion; Gao reports fewer impossible fingerings and less motion | Mixed: MIT / GPL-3.0 (copyleft) |
| Velocity-minimising search | **pianoplayer** ([repo](https://github.com/marcomusy/pianoplayer)); **pydactyl** ([repo](https://github.com/dvdrndlph/pydactyl)) | pianoplayer minimises finger speed over feasible combinations, supports MusicXML/MIDI, hand sizes XXS–XXL, 3D display; pydactyl provides Parncutt/Jacobs/Hart models and evaluation. No controlled accuracy benchmark in repos. | Both **MIT** |
| Joint hand split + fingering | Penner & Hindle 2026, [arXiv](https://arxiv.org/abs/2609.28787) | 8 statistical approaches; Synthesis model: hand separation **90.8%**, joint hand+finger **56.6%** on PIG; full audio→fingered-sheet pipeline | Code/licence not verified |

**Key insight.** Even with expert annotations and known note boundaries, automatic fingering matches one annotator only ~64–67% overall while human annotators agree with each other ~71% (`M_gen`). Fingering is partly individual (hand size, technique). An MVP should suggest playable fingerings, expose alternatives and let teachers/learners override.

### 4.3 MVP fingering suggestion engine — **Proposed**

**Inputs.** Normalised score events with stable IDs, onset in beats/ticks, duration (including ties), pitch, staff/part/voice; optional fixed fingerings (honour them as hard constraints); user hand-size profile (span in semitones/mm, default medium adult).

**Pipeline.**
1. **Hand assignment.** Use MusicXML staff/part and polyphonic voices (RH/LH) when present. For MIDI-only or single-staff input, use a pitch pivot plus voice-continuity heuristic; mark auto-split results as estimated. (Joint hand+finger accuracy is still only ~57% on PIG, so manual correction is essential.)
2. **Slice the hand stream.** Group notes in the same hand whose onsets lie within a chord window (e.g. 30 ms/one subdivision); add sustained notes; order slices by onset. Each slice state is a feasible finger assignment for its notes.
3. **Generate feasible candidates.** For each slice: distinct fingers, ≤5 fingers, span and pairwise stretch within hand-size limits, note order consistent with finger order (except allowed thumb crossings), fixed fingerings respected, sustained notes keep fingers (optional substitution only with explicit support). Cap candidates/keep top-k by local cost.
4. **Transition DP / beam search.** State = (slice finger assignment, hand anchor position); edge cost from previous slice to current: hand shift distance, finger travel, interval-to-finger-span mismatch, thumb-under/turn cost, finger crossing (thumb cheapest, 3/4 crossing expensive, 4/5 crossing near-forbidden), black-key vs white-key position, weak-finger (4/5) penalty, repeated-note same-finger penalty, voice-leading continuity, phrase-boundary reset. Start with weights ≈1 for hard ergonomic violations, 0.2–0.5 for soft preferences; **tune against PIG in a non-commercial internal experiment only** (do not ship PIG-trained parameters without clearance).
5. **Decode and validate.** Beam width ~64–256 (start 128). Deterministic tie-break by lower cost then lexicographic fingers. Hard validation: every eligible note has a finger, no duplicate fingers in a chord, hand span legal, fixed fingerings unchanged, at most five fingers. If no feasible path, relax soft constraints in order (temporarily allow wide stretch, then same-finger repeat, then crossing) and flag the passage.
6. **Output and explain.** Return suggested finger/hand, top-3 alternatives with score margin, confidence category, and reason flags (`large_shift`, `wide_stretch`, `crossing`, `weak_finger`, `forced_relaxation`). Export as MusicXML `<fingering>` plus sidecar JSON; mark `source: auto` vs `user`.

**Performance target (provisional).** Precompute on host or on-device before playback; aim for <100 ms per 100 notes and <10 MB memory on Quest 3/PICO 4 Ultra. A compact DP with a few hundred candidates per slice is a better MVP fit than a neural model.

**What must be verified.** Cost weights and hand-size thresholds against real pianists; hand split from MIDI/score; chord and polyphonic voice handling; crossing and repeated-note rules; acceptance/override rate in user tests; legal clearance for any PIG/ThumbSet-derived weights.

---

## 5. Score formats and OMR

### 5.1 MusicXML, MIDI and the internal `.opvr` package

| Format | What it is | Strengths | Limitations / role |
|---|---|---|---|
| **MusicXML 4.0** | W3C Music Notation Community Group Final Community Group Report (1 June 2021; not a W3C Recommendation), [spec](https://www.w3.org/2021/06/musicxml40/) | De facto interchange standard (250+ apps); notes, spelling, rhythm, voices, staves, repeats, ties, slurs, layout, fingering (`<fingering>` under `<technical>`/`<notations>`, values 1–5, `substitution`/`alternate` attributes — [element reference](https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/fingering/)); `.mxl` is compressed MusicXML | Verbose; OMR export is lossy; different apps may encode equivalent notation differently. **Canonical score source for OpenPianoVR.** |
| **Standard MIDI File** | Time-stamped performance event stream: note on/off, velocity, controllers, pedals, tempo, time signature, tracks ([MIDI Association](https://midi.org/standard-midi-files)) | Compact, universal, ideal for live MIDI input and playback reference | **No notation semantics**: no enharmonic spelling, clefs, staff assignment, beaming, ties/slurs, rests, layout or fingering. Played MIDI timing/velocity is not score timing. **Performance/reference format only, never the canonical score.** |
| **`.opvr`** (**Proposed**) | Versioned ZIP container owned by OpenPianoVR | Stable note IDs link score, events, chord/scale/harmony analysis, fingering, audio preview, assignments and telemetry | Internal format; must validate, checksum and version it. No external standard; specification below is a proposal. |

**Proposed minimum `.opvr` layout.**

```text
package.opvr (ZIP)
├─ manifest.json        # schema version, id/title/composer, created/modified, app version,
│                       # tempo map, PPQ, keyboard range, sha256 checksums, license/provenance
├─ score.musicxml       # canonical notation (or score.mxl); ties, voices, staves, engraved fingerings
├─ events.json          # flattened playable events: stable id, score onset/duration (beats+ticks),
│                       # performance seconds at reference tempo, pitch MIDI + spelling, staff/part, voice,
│                       # hand, chordId, tiedFrom/tiedTo, repeat-expanded order
├─ fingering.json       # per-note-id finger (1-5), hand, source (engraved|user|auto), confidence, alternatives
├─ provenance.json      # origin (MuseScore/MusicXML/OMR/hand-authored), OMR engine+version, warnings, editor
├─ assets/              # optional: reference audio/preview, original scan, source .omr, rendered score
└─ licenses/            # required notices for embedded/derived material
```

**Rules (proposed).** No executable content; all paths relative; validate `events.json` against MusicXML (every note maps to one event ID, tie chains merged for playback, repeats/unfoldings explicit); reject mismatched measure durations; keep original OMR/scan artifacts so corrections are traceable; never overwrite user fingerings with auto suggestions without confirmation.

### 5.2 OMR engines and alternatives — **Verified licence/platform facts**

| Tool | Licence | Platform / status | Capabilities | Verdict for OpenPianoVR |
|---|---|---|---|---|
| **Audiveris** | **AGPL-3.0** ([LICENSE](https://github.com/Audiveris/audiveris/blob/master/LICENSE)) | Java; installers with bundled JRE for **Windows, Linux, macOS**; latest release **5.11.0** (11 Jul 2026, [releases](https://github.com/Audiveris/audiveris/releases)); no Android build | OMR engine + interactive correction editor; GUI + batch CLI (`-batch -export -output`, [CLI docs](https://audiveris.github.io/audiveris/_pages/guides/advanced/cli)); outputs MusicXML 4.0 `.mxl`, `.omr`, PDF; printed CWMN only, no handwriting, common symbols only | **Optional host-side preparation tool** for printed scores with human QA |
| **homr** | **AGPL-3.0** code with additional app permission; model weights **CC BY-SA 4.0**; training-data licence caveats ([LICENSE_FAQ](https://github.com/liebharc/homr/blob/main/LICENSE_FAQ.md)) | Python 3.11/3.12; CPU or optional NVIDIA/AMD GPU; homr 1.0.0 on PyPI (10 Dec 2026) | Camera pictures/PDF → MusicXML; segmentation + transformer; multi-page; reads rhythm/pitch/articulations/dynamics; some symbols unsupported | Strong alternative, but AGPL/app-permission and weight/training-data review required before bundling |
| **Andromr** | **AGPL-3.0** ([repo](https://github.com/aicelen/Andromr)) | Android app (Kivy/Buildozer), uses homr; on Google Play ([listing](https://play.google.com/store/apps/details?id=com.aicelen.andromr)) | Photo/PDF → MusicXML offline on device; Play listing says most devices <1 minute, ≥4 GB RAM | Shows Android OMR exists outside headsets; **not validated on Quest/PICO** and not recommended for MVP |
| **oemer** | Code **MIT** ([repo](https://github.com/BreezeWhite/oemer)); **model checkpoint licence unclear** ([issue #85](https://github.com/BreezeWhite/oemer/issues/85): trained on CVC-MUSCIMA, non-commercial, and DeepScores) | Python; ONNX Runtime (default) or TensorFlow; v0.1.8 (Nov 2024) | Single-image end-to-end OMR → MusicXML + analysis image; deskewing; printed scores | Research/experimentation only until checkpoint licensing is resolved |
| **SMT / SMT++** (Ríos-Vila et al.) | Repo `antoniorv6/SMT` / `SMT-plusplus`; licence not verified | Research code (Python); end-to-end full-page transformer | Outputs Humdrum kern; strong pianoform research results | Monitor; licence and MusicXML conversion need validation |

### 5.3 AGPL implications and Android/Quest feasibility

- **AGPL-3.0 is strong copyleft with a network-use clause.** If OpenPianoVR links AGPL code into the app, bundles Audiveris as part of a distributed work, or offers a modified version as a network service, AGPL obligations can extend to the combined work (source disclosure under AGPL, notices, licence for the whole). *Not legal advice; confirm with counsel.*
- **Recommended boundary:** Audiveris runs as a **separate, optional, host-side desktop tool** during score preparation. OpenPianoVR consumes only its exported MusicXML/output files over a file/CLI boundary; no Audiveris libraries, headers or JARs are linked, copied or bundled in the Godot app. If Audiveris itself is modified and distributed/served, publish those modifications. Keep an explicit dependency notice and track which OMR version produced each score.
- **Android/Quest:** Audiveris publishes only Windows/Linux/macOS installers and is built around Java SE/GUI with a bundled desktop JRE; **there is no Android package or practical Quest path**. Do not plan on-device Audiveris. Running a desktop JVM via compatibility layers on Quest is *unverified*, fragile and not worth the support cost. Android-native OMR exists via homr/Andromr, but it is AGPL, memory-heavy and **unverified on standalone VR**. For MVP, do OMR on a PC/companion device, or accept pre-made MusicXML/MuseScore imports.

### 5.4 OMR accuracy reality and correction workflow

- **Verified limitations.** Audiveris' handbook states handwritten scores are unsupported, only common musical symbols are supported, and "the accuracy of the OMR engine is still far from perfection", so the GUI exists for "quick verification and manual correction" ([handbook](https://audiveris.github.io/audiveris/_pages/handbook)). Audiveris also notes its MusicXML export is **lossy**; keep `.omr` files to regenerate exports ([outputs](https://audiveris.github.io/audiveris/_pages/reference/outputs/README)).
- **Benchmark evidence.** On full-page pianoform scores, Ríos-Vila et al. 2025 report that OMR tools struggle heavily on historic scanned corpora; in their strict protocol Audiveris and oemer produced very high symbol-error rates (Audiveris SER 94.6% / 94.9% after conversion to kern on the Mozarteum / Polish corpora, with 96% / 86% of samples completing without the tool crashing) while a fine-tuned SMT reached 14.1% / 25.8% ([arXiv](https://arxiv.org/abs/2405.12105), Table 6). Protocol/conversion artefacts matter, so treat this as evidence that **OMR is error-prone and edition-dependent**, not as a universal accuracy number. The Sheet Music Benchmark/OMR-NED now provides a finer-grained standard metric ([arXiv](https://arxiv.org/abs/2506.10488)).
- **Correction workflow (proposed).**
  1. Prefer native MusicXML/MuseScore files from the publisher/teacher; use OMR only when no digital score exists and the user has rights to digitise it.
  2. Capture ≥300 DPI grayscale/colour scans, flat and deskewed; avoid phone shadows; split large books.
  3. Run **Audiveris on a host** (GUI for best correction, CLI `-batch -export` for triage); keep `.omr`.
  4. Curator compares output with scan in Audiveris or MuseScore; correct pitches, rhythms, tuplets, voices, ties, repeats, fingerings, and measure counts. (Automated checks: measure-duration sums, voice completeness, tie continuity.)
  5. Export `.mxl`; validate against MusicXML XSD; import into OpenPianoVR builder; normalise into `events.json`; flag any unverified or altered bars.
  6. Store source scan, `.omr`, OMR version and edit log in `.opvr` provenance; never silently auto-accept OMR.
  7. Measure correction effort on the target repertoire (errors per page, minutes per page); do not promise "scan once and play".

---

## 6. Proposed measurable benchmarks and Phase 0 targets

> **Targets below are provisional engineering targets to be ratified after baseline measurement. They are not literature facts.** They are chosen to be measurable in Phase 0 and to fail fast if headset hand tracking cannot deliver usable timing/accuracy.

### 6.1 Measurement protocol and metric definitions — **Proposed**

**Ground truth.** Digital piano or silent piano with MIDI logged on an independent host (never through the OpenPianoVR recognition pipeline). For finger ground truth, manually annotate a stratified subset of notes from synchronised top-down video, or use hand mocap where available. Record device, lighting, keyboard model, player skill, hand size, and whether pedals were used.

**Set-up.** ≥12 participants across beginner/intermediate/advanced; both Quest 3 and PICO 4 Ultra; normal and dim room lighting; at least two keyboards (88-key full-size and, if supported, 61-key); tasks: scales/arpeggios, Hanon-like patterns, 2–4-note chords, two short pieces with held notes/pedal; counterbalanced MIDI/no-MIDI blocks; recalibrate only via the normal user flow. Use held-out pieces/participants; tune thresholds on a separate calibration split only.

**Metric definitions.**
- **Note onset P/R/F1:** one-to-one match when MIDI pitch matches and `|t_pred − t_ref| ≤ 50 ms` (also report 100 ms for comparison with visual-transcription papers). Onset is emission of the first confirmed/estimated note event. Precision = matched predicted onsets / all predicted onsets; Recall = matched / reference onsets.
- **Onset timing error:** on matched notes, signed error `bias` (positive = late), mean absolute error (MAE), and 95th percentile absolute error (P95), in ms.
- **Offset F1 and duration error:** one-to-one match of note release within 100 ms of reference (physical key release on MIDI-capable instruments; fixed key-up definition in non-MIDI mode); duration error = `|duration_pred − duration_ref|`, mean and P95. Report pedal-extended and physical release separately.
- **Chord exact accuracy:** group reference notes within a 50 ms onset window into chords; a chord is correct only if every chord pitch is matched within 50 ms and the predicted cluster contains no extra pitch. Report 2-note and ≥3-note chords separately; also report pitch-level chord F1.
- **Key/finger identification:** on matched notes with finger labels, top-1 finger+hand accuracy (10 classes), per-finger recall (especially ring finger), hand-only accuracy, and joint note+finger accuracy (correct pitch+onset within 50 ms and correct finger). Chord finger-set exact = all fingers in a matched chord correct. Report macro-F1 across fingers.
- **False activation rate:** extra predicted onsets (no reference note of that pitch within 50 ms) per 100 reference notes; report raw count and frame-level false-positive rate where applicable.
- **Latency:** glass-to-state latency = time from reference acoustic/MIDI onset (or, for no-MIDI, independently measured key-bottom contact triggered with a sensor) to the app emitting the event state; report P50 and P95, plus compute/inference time separately. Do not call an event "on time" because it is merely backdated after the fact.
- **Tracking-loss recovery:** percentage of frames with a usable hand track; recovery time from loss to stable re-acquisition (>95% of reference frames over 0.5 s) after (a) brief self-occlusion and (b) leaving/re-entering view. Report P50/P95 and longest unrecovered gap.
- **Calibration error:** keyboard-plane reprojection RMSE and P95 in mm across the 88 keys (or supported range); key-boundary classification error rate from calibration taps; fingertip-to-key-plane depth error MAE and P95 in mm (optical/mocap reference where available).
- **Session/setup burden:** median calibration time and calibration survival across a 20-minute session.

### 6.2 Provisional target table

| Metric | MIDI reference target | No-MIDI release target (provisional) | Phase-0 baseline gate (provisional) |
|---|---|---|---|
| Onset F1 @ ±50 ms | ≥0.999 (event passthrough) | **≥0.95** | ≥0.90 |
| Onset timing error (matched notes) | P95 ≤15 ms (wired USB; BLE measured separately) | bias ≤±10 ms, MAE ≤15 ms, **P95 ≤40 ms** | MAE ≤25 ms, P95 ≤60 ms |
| Offset F1 @ ±100 ms / duration P95 | ≥0.999 / ≤2 frames | **≥0.85** / ≤150 ms | ≥0.75 / ≤200 ms |
| Chord exact accuracy: 2-note / ≥3-note | ≥0.999 | **≥0.92 / ≥0.82** | ≥0.85 / ≥0.70 |
| Finger ID: top-1 / hand / ring recall / chord finger set | 0.92 / 0.99 / 0.85 / 0.90 on matched notes | **0.90 / 0.98 / 0.80 / 0.85** | 0.82 / 0.95 / 0.65 / 0.75 |
| False activations per 100 reference notes | 0 (harness must not drop/duplicate) | **≤2** | ≤5 |
| Glass-to-state latency P50 / P95 | ≤10 / ≤25 ms (USB-MIDI) | **≤50 / ≤100 ms** | ≤80 / ≤150 ms |
| Hand-track coverage / recovery P95 (short occlusion, full loss) | — (notes unaffected by hand loss) | ≥98% coverage; ≤500 ms; ≤1.5 s | ≥95%; ≤1.0 s; ≤2.5 s |
| Keyboard calibration RMSE / P95; fingertip depth MAE / P95 | — | **≤3 / ≤5 mm**; ≤5 / ≤8 mm | ≤5 / ≤8 mm; ≤8 / ≤12 mm |

**Ratification rule.** Run Phase 0 first; publish baseline distributions per device/lighting/skill; then adjust thresholds once. **No-MIDI parity** is achieved only when every no-MIDI release target is met on both Quest 3 and PICO 4 Ultra in the same protocol in which MIDI meets its reference targets. Until then, non-MIDI modes stay labelled experimental and uncertain events are not graded.

**Phase-0 deliverables (proposed).** (1) Ground-truth harness and metric library (single implementation for all modes); (2) calibration UX prototype; (3) hand-contact baseline vs MIDI; (4) audio-only baseline (Basic Pitch or Onsets and Frames host/on-device) on the same tasks; (5) decision memo: ship/limit/defer no-MIDI mode. If hand-only onset F1@50 ms <0.90 or P95 latency >150 ms on baseline, keep hand tracking as *technique-only feedback* and require an external camera or MIDI for note feedback.

---

## 7. Recommended recognition architecture

### 7.1 Overview — **Proposed**

```text
Sources                         Core services                           Consumers
───────                         ─────────────                           ─────────
Virtual keys ─┐
MIDI USB/BLE ─┼─► Source adapters ─► Clock + calibration service ─┐
OpenXR hands ─┼─► (normalise,       (session clock, source offsets,  │
Camera(s) ────┤    timestamp,        keyboard frame, device profile)├─► Fusion & event-state engine
Microphone ───┘    quality flags)                                  │      (CONFIRMED/ESTIMATED/UNCERTAIN/INVALID)
                                                                   ├─► Score follower / assessment
                                                                   ├─► Session log + eval harness
                                                                   └─► Fingering suggestion service (host/offline)
```

**Components.**
1. **Source adapters:** virtual keyboard; MIDI (wired first, BLE second); OpenXR hand tracker (`XR_EXT_hand_tracking`, 26 joints; record runtime/vendor); camera adapter (external top-down first; Quest/PICO passthrough experimental); audio adapter (mic or line-in; capture ring buffer with timestamps).
2. **Clock & calibration service:** session monotonic clock; per-source offset/drift; tap/loopback calibration; keyboard frame and per-key polygons; user hand profile; stores calibration quality and expiry.
3. **Hand contact estimator:** Section 3.2; outputs per-finger/per-key contact scores, assigned fingers, onset/release proposals with confidence and alternatives.
4. **Visual key-state estimator (optional):** rectification + per-key temporal model (research: KeyWise/PianoLite/V2N class); outputs onset/hold/release/velocity per key; must be calibrated to the actual keyboard geometry.
5. **Audio module:** lightweight onset/energy/key-consistency checks for live corroboration; optional offline/host transcription (Basic Pitch/Onsets and Frames) for recordings and post-session reports; never required for note timing in hand-primary mode.
6. **Fusion & event-state engine:** Section 3.6; emits one canonical `PerformanceEvent` stream with state, provenance and confidence; scoring consumes only CONFIRMED/ESTIMATED per policy.
7. **Score/fingering services:** music21/MusicXML parser/normaliser on host or native; `.opvr` builder; fingering DP (Section 4.3); score alignment against expected events for guided practice.
8. **Telemetry/eval harness:** logs raw observations and emitted states with both `t_capture` and `t_rx`; runs Section 6 metrics offline; privacy-preserving local storage by default.

### 7.2 Mode-specific design

| Mode | Primary note source | Finger source | Corroboration / fallback | Expected latency | Main risks |
|---|---|---|---|---|---|
| **MIDI connected** (digital piano, silent piano, USB/BLE MIDI) | **MIDI** (note, velocity, pedal, channel) | OpenXR/optical hand tracking → finger ID + technique | Audio optional for timing calibration; camera not needed | MIDI ~ms (USB) + finger overlay (~hand frame) | BLE jitter/latency; hand-tracking ring/adjacent ambiguity; MIDI clock drift |
| **Non-MIDI physical digital keyboard** | **Hand tracking** (contact onset) | Same hand tracking; score-informed disambiguation only as UNCERTAIN | Audio onset/key-consistency gating; optional external top-down camera; line-out audio if available | Target P95 ≤100 ms (provisional) | Unproven fingertip accuracy; occlusion; no MIDI truth; audio latency too high for timing |
| **Acoustic piano** | **Hand tracking** (contact onset), optional external camera key state | Hand tracking; top-2 alternatives | Audio microphone checks pitch/chord support, noise/reverb degrades it; no pedal state; score-guided expectations | Target P95 ≤100 ms (hand); audio fallback ≥300 ms | Room noise/reverb, tuning, pedal, occlusion, setup/calibration burden; lower confidence than digital |
| **Virtual piano** | **Internal touch/key event** (authoritative) | Optional hand tracking for technique overlay; virtual key under fingertip | None needed | Frame-level (≤1 frame) | Only finger/hand visual feedback accuracy; no acoustic timing issue |

**Recommended initial product cut:** ship **MIDI + virtual piano** as reliable modes; ship **hand tracking as technique/finger overlay** (beta) and **audio as offline/host transcription and corroboration**; defer note-grading without MIDI until Phase 0 passes; treat top-down camera transcription as an optional companion-device research path, not a Quest-native feature.

### 7.3 Reuse candidates and licence status (verified on 2026-12-26)

| Need | Candidate | Licence / weight status | Recommendation |
|---|---|---|---|
| Hand landmarks (camera) | MediaPipe Hand Landmarker | Code/models **Apache-2.0**; Pixel 6 17/12 ms CPU/GPU | Prototype for external camera; benchmark on target hardware |
| XR hand skeleton | OpenXR `XR_EXT_hand_tracking` + runtime | Spec/runtime; no model licence | Primary hand source on Quest 3/PICO |
| Video key/finger model | PianoLite / V2N / KeyWise / PPAN | PianoLite code MIT, weights/data NC; V2N code MIT, weights NC; KeyWise/PPAN no licence found; datasets NC | Research benchmark only; no commercial reuse without permission |
| Offline audio (host) | Basic Pitch (Apache-2.0); Onsets and Frames (Apache-2.0, archived); Kong inference (MIT) | Basic Pitch cleanest; OaF checkpoint terms not separately verified; Kong weights CC BY 4.0 (verify training-data constraints) | Start with Basic Pitch offline; evaluate piano-specialist accuracy on own recordings |
| Live audio | Mobile-AMT / Hu et al. causal baseline / PAR | Hu et al. code Apache-2.0; Mobile-AMT/PAR code/licence not verified; O&V GPL-3.0 | Research spike only; do not depend on for grading |
| Fingering engine | pianoplayer / pydactyl / HMM source | pianoplayer MIT; pydactyl MIT; HMM source no explicit licence; PIG data academic-only | Reimplement DP ideas or port MIT code; avoid shipping PIG-trained models |
| OMR (host) | Audiveris | **AGPL-3.0** | Separate optional host tool; never link/bundle in app |
| OMR (alt) | homr / Andromr / oemer | homr AGPL-3.0 + app permission, weights CC BY-SA 4.0; Andromr AGPL-3.0; oemer MIT code + checkpoint ambiguity | homr only with licence review; oemer blocked on checkpoints; Andromr evidence only |
| Datasets for evaluation | Own MIDI-captured protocol data; MAESTRO (CC BY-NC-SA 4.0), PianoVAM/PianoVid-R (CC BY-NC 4.0) | Non-commercial; internal benchmarking only unless cleared | Collect own consented dataset for commercial product metrics |

### 7.4 Risks and open questions

1. **Hand-tracking accuracy at the keybed is the #1 unknown.** No verified Quest 3/PICO 4 Ultra contact or fingertip mm data; runtime versions change. Phase 0 must measure before promising no-MIDI grading.
2. **Camera access vs view.** Quest 3/3S passthrough camera API and PICO camera APIs exist, but headset-mounted forward cameras see the keybed obliquely and occluded by hands; external top-down camera is more reliable but adds hardware/setup. Passthrough camera frame rate, exposure and permission UX on PICO 4/4 Ultra need confirmation.
3. **Latency floor.** Strict-causal audio at <30 ms trades accuracy; hand tracking + fusion adds frames; BLE MIDI adds jitter. Define what feedback is latency-tolerant (post-note scoring) vs intolerant (real-time note glow).
4. **Physical key release and pedal.** Audio cannot separate pedal-sustained sound from held keys; hand tracking/video can observe physical release but not pedal; MIDI gives both. For acoustic no-MIDI, offset and pedal quality must be marked estimated.
5. **Dataset and model-weight licensing.** PIG/ThumbSet/MAESTRO/PianoVAM/PianoVid-R/PianoMotion10M are restrictive; many public checkpoints were trained on MAESTRO (CC BY-NC-SA 4.0) or other non-commercial data. "Code MIT/Apache" does not automatically clear weights. Legal review required before shipping any trained model.
6. **AGPL contamination.** Keep Audiveris/homr/homr-based Android code out of the app binary; document host-tool usage. Do not copy code from repos with no licence file (PPAN, SMT, Li et al. AMT_project, HMM package without explicit licence).
7. **OMR quality.** Expect material correction effort; never use OMR as ground truth. Budget human curation and test on the actual scores OpenPianoVR users want.
8. **Fingering individuality and hand split.** Human agreement is only ~71% `M_gen`; joint hand+finger accuracy on PIG is ~57% for a recent statistical pipeline. MVP must allow easy override and avoid presenting suggestions as "correct".
9. **Calibration burden and drift.** Keyboard pose, hand size, lighting, and user position change. If calibration takes too long or drifts mid-session, users will disable no-MIDI features.
10. **Evaluation circularity.** Do not label no-MIDI accuracy using the same audio/hand system under test; use independent MIDI/sensor ground truth. Version every runtime/model and report per-device, per-lighting results.

---

## Sources (all accessed 2026-12-26)

1. Lee et al., *Observing Pianist Accuracy and Form with Computer Vision*, WACV 2019 — https://iucvl.github.io/papers/piano2019wacv.pdf ; DOI https://doi.org/10.1109/WACV.2019.00165 ; Semantic Scholar https://www.semanticscholar.org/paper/Observing-Pianist-Accuracy-and-Form-with-Computer-Lee-Doosti/82155ad2e32ebbb7581b6e3359b89daf95030f71
2. Koepke et al., *Sight to Sound*, ICASSP 2020 — https://www.robots.ox.ac.uk/~vgg/research/sighttosound/
3. Moryossef et al., *At Your Fingertips*, arXiv:2303.03745 — https://arxiv.org/abs/2303.03745
4. Zivanovic et al., *Pay Attention to the Keys*, IJCAI 2025 — https://www.ijcai.org/proceedings/2025/1138 ; code https://github.com/Chromeilion/ppan ; R3 data https://zenodo.org/records/15921293
5. Gan et al., *PianoMotion10M*, ICLR 2025 — https://arxiv.org/abs/2406.09326 ; code https://github.com/agnJason/PianoMotion10M
6. Kim et al., *PianoVAM*, ISMIR 2025 — https://arxiv.org/abs/2509.08800 ; code https://github.com/yonghyunk1m/PianoVAM-Code ; dataset https://huggingface.co/datasets/PianoVAM/PianoVAM_v1
7. Liu et al., *A Video Dataset and Key-Aligned Model for Visual Piano Transcription and Fingering Recognition* (PianoVid-R / PianoLite, 2026) — https://timbermorph.github.io/PianoVid-R/ ; code https://github.com/Timbermorph/PianoVid-R ; dataset https://huggingface.co/datasets/Timbermorph/PianoVid-R
8. Kim et al., *Multi-Task Multi-Frame Visual Piano Transcription* (V2N), ISMIR 2026 — https://arxiv.org/abs/2608.03419 ; code https://github.com/yonghyunk1m/V2N
9. Chatzigiannis et al., *KeyWise*, arXiv:2611.04476 — https://arxiv.org/abs/2611.04476
10. Li et al., *A Two-Stage Audio-Visual Fusion Piano Transcription Model Based on the Attention Mechanism*, IEEE/ACM TASLP 2024 — https://ieeexplore.ieee.org/document/10614622 ; code https://github.com/itec-hust/AMT_project
11. Bae et al., *SKY-Piano*, ISMIR 2026 — https://arxiv.org/abs/2607.27296 ; project https://joonhyungbae.github.io/skypiano/
12. MacRitchie & McPherson, *Integrating optical finger motion tracking with surface touch events*, Frontiers in Psychology 2015 — https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2015.00702/full
13. Akbari & Cheng, *Real-Time Piano Music Transcription Based on Computer Vision*, IEEE TMM 2015 — https://dl.acm.org/doi/10.1109/TMM.2015.2473702
14. Kang et al., *Virtual Piano using Computer Vision*, arXiv:1910.12539 — https://arxiv.org/abs/1910.12539
15. Labrou et al., *Following the Master's Hands*, CHI EA 2023 — https://dl.acm.org/doi/10.1145/3544549.3585838
16. Zhao et al., *A ResNet-Based Audio-Visual Fusion Model for Piano Skill Evaluation*, Applied Sciences 2023 — https://www.mdpi.com/2076-3417/13/13/7431 ; Parmar, Reddy & Morris, *Piano Skills Assessment*, IEEE MMSP 2021 — https://arxiv.org/abs/2101.04884 ; repo https://github.com/ParitoshParmar/Piano-Skills-Assessment
17. MediaPipe Hand Landmarker docs and model card — https://ai.google.dev/edge/mediapipe/solutions/vision/hand_landmarker ; https://storage.googleapis.com/mediapipe-assets/Model%20Card%20Hand%20Tracking%20%28Lite_Full%29%20with%20Fairness%20Oct%202021.pdf ; landmark semantics https://discuss.ai.google.dev/t/clarification-on-the-world-landmark-coordinates-of-the-mediapipe-hand-landmarker/86489 ; coordinate discussion https://github.com/google-ai-edge/mediapipe/issues/742 ; keyboard dimensions https://journals.sagepub.com/doi/10.1177/2059204319870733
18. OpenXR hand tracking — https://registry.khronos.org/OpenXR/specs/1.1/man/html/XR_HAND_JOINT_COUNT_EXT.html ; https://github.com/KhronosGroup/OpenXR-Docs/blob/main/specification/sources/chapters/extensions/ext/ext_hand_tracking.adoc ; runtime support https://github.khronos.org/OpenXR-Inventory/runtime_extension_support.html
19. PICO 4 Ultra features / camera data — https://developer.picoxr.com/pico4-ultra ; https://developer.picoxr.com/document/unity/camera-image-data-management
20. Meta Passthrough Camera API — https://developers.meta.com/vr/documentation/unity/unity-pca-overview
21. Hawthorne et al., *Onsets and Frames*, ISMIR 2018 — https://arxiv.org/abs/1710.11153 ; code https://github.com/magenta/magenta/tree/main/magenta/models/onsets_frames_transcription ; realtime TFLite https://github.com/magenta/magenta/blob/main/magenta/models/onsets_frames_transcription/realtime/README.md
22. Kong et al., *High-Resolution Piano Transcription With Pedals*, IEEE/ACM TASLP 2021 — https://arxiv.org/abs/2010.01815 ; code https://github.com/bytedance/piano_transcription ; inference https://github.com/qiuqiangkong/piano_transcription_inference ; weights https://zenodo.org/records/4034264
23. Gardner et al., *MT3*, ICLR 2022 — https://arxiv.org/abs/2111.03017 ; code https://github.com/magenta/mt3
24. Bittner et al., *A Lightweight Instrument-Agnostic Model...* (Basic Pitch), ICASSP 2022 — https://arxiv.org/abs/2203.09893 ; code https://github.com/spotify/basic-pitch ; real-time caveats https://github.com/spotify/basic-pitch/issues/108 and https://github.com/spotify/basic-pitch/issues/19 ; community LiteRT port (unverified) https://huggingface.co/litert-community/Basic-Pitch-LiteRT
25. Yan & Duan, *Scoring Time Intervals using Non-Hierarchical Transformer* (Transkun v2), ISMIR 2024 — https://arxiv.org/abs/2404.09466 ; code https://github.com/Yujia-Yan/Transkun ; weight-licence question https://github.com/Yujia-Yan/Transkun/issues/43
26. Fernandez, *Onsets and Velocities*, EUSIPCO 2023 — https://arxiv.org/abs/2303.04485 ; code https://github.com/andres-fr/iamusica_training
27. Kwon et al., *Towards Efficient and Real-Time Piano Transcription Using Neural Autoregressive Models*, IEEE/ACM TASLP 2024 — https://arxiv.org/abs/2404.06818 ; repo https://github.com/TaegyunKwon/PARpiano
28. Wei et al., *Streaming Piano Transcription Based on Consistent Onset and Offset Decoding with Sustain Pedal Detection*, ISMIR 2024 — https://arxiv.org/abs/2503.01362
29. Kusaka & Maezawa, *Mobile-AMT*, EUSIPCO 2024 — https://eurasip.org/Proceedings/Eusipco/Eusipco2024/pdfs/0000036.pdf
30. Hu et al., *Exploring System Adaptations for Minimum Latency Real-Time Piano Transcription*, ISMIR 2025 — https://arxiv.org/abs/2509.07586 ; code https://github.com/huispaty/rtt
31. MAESTRO dataset — https://magenta.tensorflow.org/datasets/maestro
32. PIG dataset and Nakamura et al. 2020 — https://beam.kisarazu.ac.jp/research/PianoFingeringDataset ; https://arxiv.org/abs/1904.10237 ; code https://statpianofingering.github.io/demo.html
33. Ramoneda et al., *Automatic Piano Fingering from Partially Annotated Scores using Autoregressive Neural Networks*, ACM MM 2022 — https://doi.org/10.1145/3503161.3548372 ; code https://github.com/PRamoneda/Automatic-Piano-Fingering ; ThumbSet https://zenodo.org/records/6433702
34. Parncutt et al. 1997 — https://doi.org/10.2307/40285730 ; Al Kasimi et al. 2007 — https://ismir2007.ismir.net/proceedings/ISMIR2007_p355_kasimi.pdf ; Srivatsan & Berg-Kirkpatrick 2022 — https://arxiv.org/abs/2209.05622 ; Zhao et al. 2022 — https://arxiv.org/abs/2108.09058 ; Penner & Hindle 2026 — https://arxiv.org/abs/2609.28787
35. pianoplayer — https://github.com/marcomusy/pianoplayer ; pydactyl — https://github.com/dvdrndlph/pydactyl ; PianoFingering.jl — https://github.com/JuliaMusic/PianoFingering.jl ; RL_PianoFingering — https://github.com/PRamoneda/RL_PianoFingering
36. MusicXML 4.0 — https://www.w3.org/2021/06/musicxml40/ ; `<fingering>` — https://www.w3.org/2021/06/musicxml40/musicxml-reference/elements/fingering/ ; MIDI files — https://midi.org/standard-midi-files
37. Audiveris — https://github.com/Audiveris/audiveris ; CLI https://audiveris.github.io/audiveris/_pages/guides/advanced/cli ; handbook https://audiveris.github.io/audiveris/_pages/handbook ; outputs https://audiveris.github.io/audiveris/_pages/reference/outputs/README ; releases https://github.com/Audiveris/audiveris/releases
38. homr — https://github.com/liebharc/homr ; licence FAQ https://github.com/liebharc/homr/blob/main/LICENSE_FAQ.md ; Andromr — https://github.com/aicelen/Andromr ; Play listing https://play.google.com/store/apps/details?id=com.aicelen.andromr ; oemer — https://github.com/BreezeWhite/oemer ; checkpoint issue https://github.com/BreezeWhite/oemer/issues/85
39. Ríos-Vila et al., *End-to-End Full-Page Optical Music Recognition for Pianoform Sheet Music* — https://arxiv.org/abs/2405.12105 ; Martinez-Sevilla et al., *Sheet Music Benchmark* — https://arxiv.org/abs/2506.10488
