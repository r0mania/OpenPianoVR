# Security and Privacy — OpenPianoVR

| Field | Value |
|---|---|
| Status | Active baseline for Phase 0/1 |
| Scope | App, host tools, plugins, data handling, supply chain |
| Last updated | 2026-12-26 |

## 1. Privacy principles

1. **On-device by default.** Hand tracking, MIDI, audio recognition and gameplay run on
   the headset. Core functionality requires no account, no cloud service and no network.
2. **Sensors are used only for the active feature.** Camera images (if/when camera-based
   recognition is enabled) and microphone audio (if/when acoustic recognition is enabled)
   are processed in memory for note recognition and never recorded, uploaded or logged by
   default.
3. **Data minimisation.** Only calibration profiles and user settings are persisted, in
   `user://` (app-private storage). No biometric templates, camera frames, audio buffers,
   MIDI logs or performance recordings are stored unless the user explicitly exports them.
4. **Clear consent and permissions.** `CAMERA`, `RECORD_AUDIO`, `BLUETOOTH_CONNECT` and
   USB host access are requested only when the user enables the corresponding feature, with
   an explanation of why. Denying a permission must degrade gracefully — never block
   non-MIDI, hand-tracking or virtual-piano play because camera/mic/MIDI is unavailable.

## 2. Permissions map (planned)

| Feature | Android / Horizon permission | Notes |
|---|---|---|
| OpenXR hand tracking | none (runtime-provided) | Quest may request hand-tracking data permission via runtime; PICO via export flags |
| USB MIDI | USB host permission dialog (per device) | `android.media.midi`; no storage access |
| BLE MIDI | `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` (Android 12+) | Pairing/scan only when user opens MIDI settings |
| Audio input recognition | `RECORD_AUDIO` | Requested on enabling acoustic recognition; prefer unprocessed audio capture (see AUDIO_RESEARCH) |
| Camera-based CV | `CAMERA` (and `horizonos.permission.HEADSET_CAMERA` for Quest PCA per platform research) | Only for optional visual key/hand verification; not in the common core |
| Passthrough | platform runtime permission/enablement | No image data leaves the device |

## 3. Threat model and controls

| Asset / risk | Control |
|---|---|
| Camera/mic data leakage | No persistence/upload code path; no logging of raw frames/samples; explicit feature gates; review any network feature separately |
| Malicious MIDI device flooding events | Parser caps SysEx at 16 KB, ignores malformed/truncated input, bounded voice/note state; rate limits on BLE connections |
| Malicious profile files (`.opvr-piano.json`) | Schema validation via `PianoCalibrationEngine.validate()`; range checks on all numeric fields; bounded key count; no code execution |
| Malicious score/mod packages (Phase 8) | Declarative data only; no scripts in packages; size/entry limits; licence metadata required; sandboxed plugin API |
| Supply chain / licence contamination | Dependency register, per-component licence audit, pinned versions/hashes, CI docs/licence checks, no unvetted binaries |
| Secrets / signing keys | Never committed (`.gitignore` covers keystores, `.env`, `local.properties`); CI uses repository secrets |
| Vulnerabilities in Godot/vendor plugins | Track releases; re-audit after upgrades; PICO crash #525 tracked in risk register |

## 4. Security testing and reporting

- Unit tests must cover malformed MIDI streams, invalid profiles, out-of-range values and
  state resets (already present for parser, profile store, engines).
- Before any release: dependency review, permission audit, static analysis (`gdlint`),
  and a device test confirming no unexpected network/file access.
- **Reporting a vulnerability:** contact the maintainers privately (do not open a public
  issue). Include affected version/commit, reproduction steps, impact and suggested fix.
  Maintainers acknowledge within a reasonable period and coordinate disclosure after a fix.

## 5. Out of scope for now

Online library accounts, community uploads, telemetry/analytics, crash reporting SDKs and
any paid cloud service are not part of the current design. If introduced in Phase 8, they
must be opt-in, open-source-friendly, self-hostable and documented here and in an ADR.
