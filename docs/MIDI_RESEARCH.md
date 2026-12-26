# MIDI Input Research — OpenPianoVR

| Field | Value |
|---|---|
| Research / access date | **2026-12-26** |
| Target platform | Meta Quest 3, PICO 4, PICO 4 Ultra (Android-based OpenXR headsets) |
| Engine baseline | Godot 4.8-stable (Android export, Gradle build) |
| Scope | MIDI **input** (USB, BLE, 5-pin DIN via USB-MIDI interface), Android APIs, Godot integration, parser requirements, device benchmark plan |
| Out of scope | MIDI output / synth (noted where relevant), desktop platforms |

> **Verified vs Unverified/anecdotal.** No headset and no MIDI keyboard were available while writing this document.
> Everything about *Android framework APIs, the BLE-MIDI specification, and Godot's engine behaviour* is verified against official documentation (cited inline).
> Everything about *actual Quest 3 / PICO 4 / PICO 4 Ultra MIDI behaviour* is **`Not yet verified`** unless a source explicitly says otherwise; third-party app claims and forum reports are tagged **[Anecdotal]** and are never treated as vendor statements.

---

## 1. TL;DR and recommendation

1. **Use `android.media.midi` (built into Android since API 23 / Android 6.0) as the single MIDI transport layer** — it covers USB MIDI, BLE MIDI and virtual MIDI with one API and provides monotonic timestamps. ([1], [2], [3])
2. **Build the integration as a thin Godot Android v2 plugin (`GodotPlugin`, Kotlin)** that owns `MidiManager`, device callbacks and ports, and emits **raw byte chunks + nanosecond timestamps** as Godot signals. Parse MIDI in GDScript (`MidiInputEngine`) so the parser is unit-testable without hardware. ([20], [21])
3. **Do not rely on Godot core MIDI on Android:** `OS.open_midi_inputs()` / `InputEventMIDI` is documented as implemented on Linux, macOS, Windows and Web **only**; there is no MIDI output in core. ([22], [23])
4. **Do not ship the companion-app bridge.** It adds a device, Wi-Fi jitter, and failover complexity; keep it only as an optional development harness.
5. **All three headsets are `Not yet verified` for USB and BLE MIDI.** Quest 3 has strong *third-party* evidence for USB MIDI (PianoVision, djay), BLE MIDI is contradictory (*not supported directly* vs. "Bluetooth MIDI" feature text), and **no evidence at all** was found for PICO 4 or PICO 4 Ultra MIDI. Device tests are mandatory before any compatibility claim. ([31]–[36])

---

## 2. Android MIDI APIs (`android.media.midi`)

**Verified** — package `android.media.midi`, added in **API level 23**; transports: **USB, software routing (virtual), BLE**. AOSP: since Android 6.0 device makers can enable optional MIDI support (`android.software.midi` feature); **BLE MIDI is always enabled provided the device supports BLE**; USB MIDI uses ALSA in host mode. MIDI 2.0 (UMP) over USB arrived in Android 13, virtual UMP devices in Android 15. ([1], [2], [3], [4])

| Class / API | Role | Notes |
|---|---|---|
| `MidiManager` | Entry point (`Context.MIDI_SERVICE`) | `getDevicesForTransport(int)` (API 33; `TRANSPORT_MIDI_BYTE_STREAM` / `TRANSPORT_UNIVERSAL_MIDI_PACKETS`), `openDevice()`, `openBluetoothDevice()`, `registerDeviceCallback(int, Executor, DeviceCallback)` (API 33; older overloads deprecated). ([3], [5]) |
| `MidiDevice` | Open connection to a device | `openInputPort(index)` (app → device, exclusive), `openOutputPort(index)` (device → app, multiple clients), `close()`. ([1], [3]) |
| `MidiDeviceInfo` / `PortInfo` | Enumeration metadata | `getInputPortCount()`, `getOutputPortCount()`, `getPorts()`, properties (`PROPERTY_NAME`, `PROPERTY_MANUFACTURER`, `PROPERTY_PRODUCT`, `PROPERTY_SERIAL_NUMBER`, vendor/product IDs). **Directions are the device's point of view.** ([1]) |
| `MidiReceiver` | Callback sink for incoming data | `onSend(byte[] data, int offset, int count, long timestamp)`; bytes are **raw, unaligned**, may contain multiple/partial messages and interleaved System Real-Time bytes. ([1]) |
| `MidiSender` | Attach receivers to a device's ports | Used for virtual devices / patching. ([1]) |
| `MidiInputPort` / `MidiOutputPort` | Send to / receive from a port | `send(buffer, offset, count[, timestampNs])` is non-blocking; `flush()` drops scheduled events → follow with All Notes Off. ([1]) |
| `MidiDeviceService` / `MidiUmpDeviceService` (API 35) | Virtual device service | Not needed for input from hardware. ([1], [4]) |
| `MidiManager.DeviceCallback` | Hot-plug | `onDeviceAdded`, `onDeviceRemoved`, `onDeviceStatusChanged`; register **after** calling `getDevicesForTransport()` to avoid missing devices. ([3], [5]) |
| NDK `AMidi` (API 29+) | C/C++ send/receive | Only send/receive; enumeration and connection stay in Java/Kotlin `android.media.midi`. Recommended when MIDI must be read/written inside an audio callback for lowest latency. ([2], [24], [40]) |

- **Timestamps:** Android MIDI timestamps use the **monotonic nanosecond system timer** (`System.nanoTime()`), consistent with audio and input timers. Future-dated sends are supported to mask jitter. ([1])
- **Receiving notes:** open the keyboard's **output port** and connect a `MidiReceiver`; to send to a synth, open the synth's **input port**. ([1])
- **Manifest:** declare `<uses-feature android:name="android.software.midi" android:required="false"/>` and check `PackageManager.hasSystemFeature(PackageManager.FEATURE_MIDI)` at runtime (required="true" hides the app from devices lacking MIDI). ([1])
- **Permissions:** `android.media.midi` needs **no runtime permission** for USB MIDI; the system MIDI/USB service prompts the user once to allow the app to access the USB MIDI interface (observed on Quest 3 in a community walkthrough). BLE MIDI needs Bluetooth scan/connect permissions (§3.2). ([1], [34], [8])
- **Device filters:** `res/xml/device_filter.xml` + `USB_DEVICE_ATTACHED` intent filters belong to the raw `android.hardware.usb` host API and are **not required** for `android.media.midi`; `MidiService` enumerates class-compliant USB MIDI devices itself. Raw USB host access would additionally need `<uses-feature android:name="android.hardware.usb.host"/>` and explicit `UsbManager.requestPermission()`. ([6], [7])

---

## 3. BLE MIDI

### 3.1 Specification (MMA/AMEI RP-052, BLE-MIDI 1.0, 2015-11-01) — **Verified**
Sources: MIDI Association spec page and the spec text. ([9], [10])

| Item | Specification |
|---|---|
| Roles | **Central** (initiator: phone/headset) connects to **Peripheral** (BLE-MIDI instrument/dongle); roles mirror GATT central/peripheral. |
| GATT service | `03B80E5A-EDE8-4B33-A751-6CE34EC4C700` (MIDI Service) |
| GATT characteristic | `7772E5DB-3868-4112-A1A9-F2669D106BF3` (MIDI Data I/O) — properties: **write without response (required)**, read (respond with empty payload), notify; encryption recommended. |
| Connection interval | Peripheral requests **≤ 15 ms**; use the lowest interval supported by both sides (BLE minimum is 7.5 ms). |
| MTU | MTU negotiation mandatory; packets ≤ negotiated MTU − 3 bytes (typically ≥ 20 bytes). |
| Packet format | Header byte (bit7 = 1, bit6 = 0, bits5–0 = `timestampHigh`, 6 bits) → for each message: timestamp byte (bit7 = 1, bits6–0 = `timestampLow`, 7 bits) + MIDI message (full status or running status). |
| Timestamps | 13-bit **millisecond** values, monotonic per sender, wrap at 8192 ms (max 8191); overflow detected by low-7-bit wrap within a packet; timestamps are in the **sender's clock domain**, never future-dated; receiver clock correlation is **out of scope** of the spec. |
| Running status | Allowed only **inside a packet**, after a full message with the same status; cleared at packet end; System Common/Real-Time do not cancel it but the next running-status message needs a timestamp byte. |
| System Real-Time | Must be **de-interleaved** from other messages (except inside SysEx); SysEx spans packets with 7-bit data and EOX (`F7`). |
| Stated performance | 1 ms timestamps give jitter "comparable to the USB Class Specification for MIDI Devices 1.0"; the connection interval places a **lower bound on latency**; wireless packet delays "may occur unexpectedly at any time". |

### 3.2 Android BLE MIDI reality — **Verified + Anecdotal**

- **No separate BLE MIDI API is needed or exists in the public SDK** beyond the MIDI package's Bluetooth hooks: scan with `BluetoothLeScanner` using a `ScanFilter` on the BLE-MIDI service UUID, then call `MidiManager.openBluetoothDevice(bluetoothDevice, listener, handler)`. Once opened anywhere in the system, the device appears as a regular `MidiDevice`; closing it removes it system-wide; keep the `MidiDevice` referenced or it may be garbage-collected/closed. ([1], [5])
- **Permissions (Android 12+):** runtime `BLUETOOTH_SCAN` (with `neverForLocation` if location is not derived) and `BLUETOOTH_CONNECT`; pre-Android 12 requires `BLUETOOTH`, `BLUETOOTH_ADMIN` and location permission for scanning. ([8])
- **Android OS bug (SysEx over BLE):** Google issue 246412047 — sending SysEx ≥ 18 bytes over BLE MIDI was broken starting Android 13 (MTU negotiation regression); fixed in **Android 13 QPR2** ("part of Android T QPR2"), followed by AOSP MTU header fix in Jan 2024. Community guidance (TouchDAW) treats **Android < 14** as affected in BLE central mode; workaround is chunking SysEx into < 20-byte pieces. **Relevant to OpenPianoVR:** Quest 3 is Android 14-based, PICO 4 is community-reported Android 10-based → if BLE MIDI exists on PICO 4, expect SysEx-send bugs (input is unaffected by this particular bug). ([11], [12], [13], [14])
- **Lifecycle pitfall [Anecdotal]:** a Dec 2026 developer write-up reports `openBluetoothDevice` returns a `MidiDevice` **before a radio link exists** (even for a switched-off piano or headphones), with the device disappearing ~30 s later. Recommended pattern: pre-connect GATT yourself (retry once on status 133), verify the MIDI service UUID is present, *then* call `openBluetoothDevice`, keep the link alive while open, debounce `ACL_DISCONNECTED` (2 s grace, ignore your own close broadcast), reconnect with 1, 2, 4, 8, then every 10 s backoff. ([15])
- **Android 16:** CTS Verifier's Bluetooth MIDI loopback test was updated to run without a USB MIDI peripheral; no public API change for MIDI 1.0 BLE clients. ([16])
- **BLE MIDI 2.0 (future):** a draft (MIDI Association TSB #274, unpublished as of 2026) reuses the same GATT service with a second UMP characteristic `C3B10ECF-88F5-4F7D-BFFA-8AD2C91FBAFE`; a central discovering both must subscribe to the UMP characteristic. Out of scope for v1 but relevant if Android/PICO add BLE UMP. ([19])
- **Free libraries:** `android.media.midi` itself (recommended). For Godot: **godot-rtmidi** (MIT; Android arm64/x86_64, API 29+; exposes `show_bluetooth_devices()` system picker; known issue: `deltatime` is always 0 on Android; output port is exclusive across apps; no virtual ports on Android) and Snopek Games' **MIDI Device Extension** (MIT; raw byte arrays only). Both are GDExtension wrappers over the platform MIDI API — they do not give OpenPianoVR the device model, timestamp fidelity or hot-plug/panic semantics designed here, but godot-rtmidi is a useful fallback/reference. ([24], [25])

---

## 4. USB vs BLE latency and jitter expectations

| Aspect | USB MIDI (class-compliant) | BLE MIDI 1.0 |
|---|---|---|
| Transport granularity | USB full-speed bulk transfers inside 1 ms frames; serial MIDI 1.0 is 31.25 kbaud (≈ 320 µs/byte) | GATT notifications/Write-Without-Response once per connection interval (≥ 7.5 ms; device requests ≤ 15 ms) |
| Buffering | Device + host + Android `MidiService` queue | Instrument buffers events per connection interval; receiver must unwrap 13-bit ms timestamps |
| Typical jitter | Low and mostly deterministic; OS scheduling + app callback latency dominate | Bursty; timestamps remove intra-packet spacing error but not packet delivery delay; unexpected stalls are explicitly allowed by the spec |
| Spec / industry guidance | Reference transport for low latency (wired) | "Expect more latency and jitter than over a cable, and choose USB or DIN when timing is critical" — MIDI Field Guide; spec: connection interval is the latency lower bound. ([9], [17]) |
| Extra failure modes | USB power draw, hubs, cable/port wear, permission prompt | Pairing/GATT quirks, `openBluetoothDevice` early-success bug, Android 13 SysEx bug, 2.4 GHz congestion, reconnect flapping, one central per peripheral |

**Not yet verified:** no vendor (Meta, PICO) or independent measurement of MIDI latency on Quest 3, PICO 4 or PICO 4 Ultra was found. This must be measured with the benchmark plan in §10. Design implication: **score on event timestamps** (which BLE carries) rather than arrival time, and keep visual/audio feedback latency budgets independent of the transport.

---

## 5. Direct USB MIDI on Quest 3 / PICO 4 / PICO 4 Ultra

| Device | USB-C host/OTG (official) | Power notes | MIDI-specific evidence | Status (OpenPianoVR) |
|---|---|---|---|---|
| **Meta Quest 3** | No Meta document found describing general USB-host/OTG support for apps; Meta docs only cover USB networking (NCM) where the headset is the device. `android.hardware.usb.host` availability undocumented. ([26]) | No official current limit; community guides recommend a **powered USB hub** for keyboards needing more power. ([35]) | **[Anecdotal]** PianoVision documents direct USB cable from keyboard to Quest ("USB to host" → USB-C) and lists USB/DIN per model; a walkthrough shows the system prompt "allow … to access USB MIDI interface" then notes working; djay on Meta Quest advertises **USB MIDI controllers** on Quest 2/Pro/3/3S; an Unreal/AMidi sample repo claims Quest 3 operation. **No Meta statement that `android.software.midi` is enabled.** ([31], [32], [33], [34]) | **Not yet verified** (third-party evidence positive) |
| **PICO 4** | PICO 4 FAQ: Type-C port current output is restricted to **USB 2.0 spec 500 mA**; higher-draw devices need an external power source / docking-station adaptor. Bluetooth keyboard/mouse added in PICO OS 5.12.0 (home space only). ([27], [28], [38]) | 500 mA cap → keyboard directly may work; **USB-MIDI DIN adapters or bus-powered boards may need a powered hub**. | No PICO documentation and no community report of USB MIDI on PICO 4 found. | **Not yet verified** |
| **PICO 4 Ultra** | No PICO statement on OTG/host current found. Retailer listings claim "USB-C 3.0 OTG (adapter required)" (not a PICO source). Community reports say PICO OS supports USB-C docks/hubs, USB 2/3 devices and charging through the dock. ([36], [29]) | Unknown; assume a powered hub for larger keyboards until measured. | No PICO documentation and no community report of USB MIDI on PICO 4 Ultra found. | **Not yet verified** |

**Practical expectations (general MIDI knowledge, not device-verified):** most modern digital pianos/keyboards with a "USB to Host" port are USB-MIDI class-compliant and need no driver; devices with only 5-pin DIN need a USB-MIDI interface (and some cheap USB-C MIDI cables require IN↔OUT crossed, per the Quest 3 walkthrough); keyboards that only expose a proprietary vendor driver or only "USB to Device" (flash-drive) ports will not enumerate. ([31], [34])

---

## 6. Godot integration options

**Verified engine baseline:** Godot core exposes MIDI input via `OS.open_midi_inputs()`, `OS.get_connected_midi_inputs()` and `InputEventMIDI`, but the 4.8 docs state these are **implemented on Linux, macOS, Windows, and Web**; there is no MIDI output (PR #98134 open) and no Android MIDI implementation. ([22], [23], [30])

| Option | How | Pros | Cons | Verdict |
|---|---|---|---|---|
| **(a) Godot Android v2 plugin wrapping `android.media.midi`** | Kotlin/Java library extending `GodotPlugin`; `@UsedByGodot` methods; signals via `getPluginSignals()` / `SignalInfo` / `emitSignal()`; loaded with Gradle build + `org.godotengine.plugin.v2.<Name>` manifest entry. ([20], [21]) | Direct access to all transports, hot-plug callbacks, Android monotonic timestamps; pure JVM, no NDK; testable on any Android phone/emulator with a USB-C MIDI keyboard; keeps parser in GDScript | One more AAR to build/sign; callbacks arrive on a binder thread (must copy + marshal); raw byte stream parsing in GDScript must be efficient | **Recommended** |
| (b) Companion Android/PC app bridging over localhost/UDP | Second device runs `android.media.midi`, forwards events over Wi-Fi/USB-NCM | Fast to prototype without Gradle plugin work | Extra device, Wi-Fi jitter/loss, pairing UX, no BLE-on-headset path, battery | Dev harness only |
| (c) GDExtension / C++ JNI + `AMidi` NDK | JNI from C++ or a small Java shim; `AMidi` receive in native thread / audio callback | Lowest latency, can align with audio callback | Most effort; enumeration still via Java `MidiManager`; `AMidi` needs API 29+; harder to test | Phase 2 optimisation if benchmarks demand it |

**Notes on the plugin approach (verified from Godot docs/source):** v2 plugins require Godot ≥ 4.2 and the Gradle build (see Godot's Android export and Gradle build prerequisites, [41]); the init class receives `Godot`, uses `getActivity()` for `Context`; `emitSignal` validates arguments and posts to the render thread via `godot.runOnRenderThread(...)`; callable/signal integration from plugins is supported. Template: `m4gr3d/Godot-Android-Plugin-Template`. Godot 4.4+ also offers `JavaClassWrapper`, but subclassing `MidiReceiver` and bridging binder-thread callbacks is cleaner in a compiled `GodotPlugin`. ([20], [21], [37])

### 6.1 Recommended plugin protocol — `OpenPianoVRMidi` (singleton name)

| Method (`@UsedByGodot`) | Returns | Behaviour |
|---|---|---|
| `getPluginVersion()` | `String` | Protocol semver, e.g. `"1.0.0"`. |
| `listDevices()` | `String` (JSON array) | Snapshot of MIDI byte-stream devices: `{id, name, manufacturer, product, serial, transport:"usb"\|"ble"\|"virtual", input_ports:[{index,name}], output_ports:[{index,name}], is_open}`. Device ids are stable strings (`usb:<vid>:<pid>:<serial-or-path>`, `ble:<mac>`). |
| `refreshDevices()` | `void` | Re-enumerates and emits `devices_changed`. |
| `openInput(deviceId, portIndex)` | `int` (request id) | Asynchronously opens the device's **output port** (device → app) and connects a `MidiReceiver`. Emits `device_connected` or `midi_error`. |
| `closeInput()` | `void` | Closes receiver, port and device; emits `device_disconnected` with reason `"local_close"`. |
| `startBleScan()` / `stopBleScan()` | `bool` | Scans with `ScanFilter` on `03B80E5A-…`; emits `bluetooth_device_found`; requires `BLUETOOTH_SCAN`. |
| `connectBle(address)` | `int` (request id) | Calls `openBluetoothDevice` (optionally after GATT pre-check) and opens the output port. |
| `getDiagnostics()` | `String` (JSON) | Counters: chunks, bytes, max chunk, dropped/coalesced, open/close events, last error, MIDI feature flag, transport. |

| Signal (`SignalInfo(name, args…)`) | Payload | Notes |
|---|---|---|
| `devices_changed(devices_json: String)` | Full JSON snapshot | From `MidiManager.DeviceCallback.onDeviceAdded/Removed` (registered for `TRANSPORT_MIDI_BYTE_STREAM`). |
| `device_connected(request_id: int, device_id: String, name: String)` | — | After `onDeviceOpened` + output port connected. |
| `device_disconnected(device_id: String, reason: String)` | `reason` ∈ `unplugged`, `hotplug_removed`, `link_lost`, `local_close`, `open_failed`, `error:<code>` | Emitted for both local and hot-plug removal. |
| `midi_bytes(device_id: String, data: PackedByteArray, timestamp_ns: int)` | Raw chunk copied from `onSend`; `timestamp_ns` = Android monotonic ns | Chunk boundaries are arbitrary; real-time bytes may be interleaved. Never blocks the binder thread. |
| `bluetooth_device_found(address: String, name: String, rssi: int)` | — | BLE scan results filtered to the MIDI service UUID. |
| `midi_error(code: int, message: String)` | — | Codes: `1` feature missing, `2` permission denied, `3` device not found, `4` open failed, `5` port failed, `6` transport error, `7` unsupported. |

**Threading rules:** `MidiReceiver.onSend` runs on a MIDI-service binder thread → copy `data[offset..offset+count]` immediately, never call back into Godot from that thread directly (use `emitSignal`, which marshals to the render thread), and aggregate counters atomically. `midi_bytes` volume at 1000 msg/s × 3 bytes ≈ 3 KB/s — negligible; coalescing to a per-frame buffer in GDScript is still advisable for high-rate pitch-bend/aftertouch streams.

---

## 7. MIDI protocol essentials OpenPianoVR must parse/emit

**Verified against MIDI 1.0 wire format and Android docs.** All channel-voice messages are `status + 1–2 data bytes`; data bytes are `0x00–0x7F`; channels are 1–16 encoded as low nibble 0–15. ([1], [18])

| Message | Status byte | Data | OpenPianoVR handling |
|---|---|---|---|
| Note Off | `0x80–0x8F` | note, velocity | End note; keep release velocity in raw event. |
| Note On | `0x90–0x9F` | note, velocity (1–127 on, **0 = Note Off**) | Normalise velocity-0 Note On to Note Off before scoring. |
| Polyphonic key pressure | `0xA0–0xAF` | note, pressure | Optional (aftertouch); expose for future. |
| Control Change | `0xB0–0xBF` | controller, value | **CC64 sustain pedal** (≥ 64 = on; latch notes), **CC66 sostenuto**, **CC67 soft/una corda**, CC120 all sound off, CC121 reset all controllers, CC123 all notes off, CC1/CC7/CC10/CC11 etc. pass-through/diagnostics. |
| Program Change | `0xC0–0xCF` | program | Log / ignore for scoring. |
| Channel Pressure | `0xD0–0xDF` | pressure | Optional. |
| Pitch Bend | `0xE0–0xEF` | LSB (7 bits), MSB (7 bits) | 14-bit value 0–16383, centre 8192; used by pedals/expression. |
| System Exclusive | `0xF0` … `0xF7` | 7-bit payload, arbitrary length | Collect across chunks/packets; cap stored size (e.g. 4 KB); forward/ignore; never let a truncated SysEx wedge the parser. |
| System Common | `0xF1` MTC quarter frame, `0xF2` song position (2 data), `0xF3` song select, `0xF6` tune request, `0xF7` EOX | — | Skip correctly; `0xF0–0xF7` cancels running status. |
| System Real-Time | `0xF8` clock, `0xFA` start, `0xFB` continue, `0xFC` stop, `0xFE` active sensing, `0xFF` reset | none | May appear **between any two bytes**, even inside other messages; handle out-of-band; do not cancel running status. |

**Parser rules (state machine, one instance per open device):**
1. **Stream framing:** bytes can split anywhere across `midi_bytes` chunks (especially BLE and Android `MidiReceiver`). Buffer partial messages; emit an event once complete, stamped with the timestamp of the chunk containing its **status byte** (first byte).
2. **Running status:** channel-voice status latches (0x80–0xEF); subsequent data bytes reuse it; System Common (`0xF0–0xF7`) clears it; Real-Time (`0xF8–0xFF`) never clears it; a new status byte always resets the expected data count.
3. **SysEx:** after `0xF0`, collect data until `0xF7`; real-time bytes inside SysEx are dispatched immediately without corrupting the SysEx buffer; running status is cancelled by `0xF0`.
4. **Hot-unplug / panic:** track active notes per channel (from normalised Note On/Off), pedal state (CC64/66/67) and pitch bend. On `device_disconnected`, synthesize Note Off (or local "voice release") for every active note and released pedal state, reset parser state, emit `panic_completed(device_id, notes_released)`; if an output/synth path exists, send **CC123 All Notes Off**, **CC64=0**, **CC66=0**, **CC67=0**, **CC121 Reset All Controllers** and pitch-bend centre before closing; never call `flush()` without following it with All Notes Off (Android docs warn of stuck notes). ([1])
5. **MIDI 2.0 / UMP (optional future):** Android 13+ exposes UMP USB devices via `getDevicesForTransport(TRANSPORT_UNIVERSAL_MIDI_PACKETS)` (4-byte-aligned packets, network order; MIDI 1.0 Channel Voice UMP message type `0x2`); Android 15 adds virtual UMP devices (`MidiUmpDeviceService`). Out of scope for v1; keep the parser boundary `raw bytes → events` so a second UMP parser can be added. ([1], [4], [5])

---

## 8. Compatibility list template and known limitations

### 8.1 Keyboard / interface compatibility record (one row per tested unit)
| Model | Vendor / USB IDs | Connection tested | Class-compliant? | Headset + OS | Hub / power used | Firmware | Tester / date | Result | Notes (stuck notes, SysEx, pedal, latency) |
|---|---|---|---|---|---|---|---|---|---|
| | | USB-C direct / USB hub / powered hub / BLE / 5-pin DIN via USB-MIDI interface | yes / no / unknown | | | | | Pass / Fail / Partial | |

### 8.2 Known limitations to communicate to users
- **Proprietary / non-class-compliant keyboards:** some instruments need a vendor driver or a specific "USB MIDI" mode; keyboards with only "USB to Device" ports or 5-pin DIN without an interface will not appear. ([31], [34])
- **Power-hungry keyboards (88-key, motorised, illuminated, built-in speakers):** PICO 4's Type-C port is limited to **500 mA**; use a powered USB-C hub / docking station with PD pass-through. Quest 3 and PICO 4 Ultra limits are undocumented — assume the same guidance until measured. ([27], [36])
- **USB-C hubs:** require OTG/host support and PD pass-through to keep the headset charged; hub firmware can hide MIDI interfaces. Test direct vs. hub separately.
- **Android USB permission prompts:** expect a system dialog on first attach ("allow access to USB MIDI interface"); denial must surface as a clear `midi_error` with retry instructions. Hot-plug re-attach may prompt again depending on OS policy.
- **BLE pairing quirks:** pair/bonding and encryption recommendations, `openBluetoothDevice` can report success before a link exists, connection-interval negotiation is central-controlled (Android usually picks a compromise; some peripherals behave badly), Android 13 SysEx-send bug (fixed in QPR2), lost-link flapping, one piano paired to multiple centrals, BLE-air congestion in busy 2.4 GHz rooms. ([9], [11], [15])
- **Direct BLE MIDI on Quest 3 is contested** (PianoVision's list says direct Bluetooth is not supported and recommends a CME WIDI Bud Pro USB dongle; V4 store text lists "Bluetooth MIDI"). Test both native BLE and the USB-dongle path. ([31], [32])
- **Output-port exclusivity:** on Android an output port can only be open in one consumer at a time (also across apps) per godot-rtmidi's docs; if another app holds the keyboard, open fails. ([24])
- **MIDI DIN adapter quirks:** some cables are mislabelled/require IN↔OUT crossing; adapters draw power. ([34])
- **Active sensing / clock floods:** some keyboards emit `0xFE` ~3×/s or `0xF8` at 24 PPQN; the parser must handle them without overhead or false note events.
- **No BLE/UDP timing guarantee equals USB:** score on timestamps; display transport quality (jitter, dropped chunks) in diagnostics.

---

## 9. Recommended `MidiInputEngine` architecture and public contract

```
┌────────────────────────────── Headset (Android) ──────────────────────────────┐
│  OpenPianoVRMidi (Godot Android v2 plugin, Kotlin)                            │
│    MidiManager ── DeviceCallback ── MidiDevice(outputPort) ── MidiReceiver    │
│         │ devices_changed / device_connected / device_disconnected            │
│         └ midi_bytes(device_id, PackedByteArray, timestamp_ns)                │
│                              │ Godot signals (render thread)                  │
│  MidiInputEngine (GDScript, class_name MidiInputEngine extends Node)          │
│    DeviceRegistry → ConnectionManager (retry/backoff, grace 2 s)              │
│    MidiStreamParser (running status, SysEx, real-time) → NoteState/PedalState │
│    EventBus signals → Lesson/Scoring/Metronome/UI; Diagnostics ring buffer    │
└────────────────────────────────────────────────────────────────────────────────┘
```

**Public contract (GDScript facade — names are proposals for the interfaces doc):**
- Signals: `devices_changed(devices: Array[Dictionary])`, `device_connected(info: Dictionary)`, `device_disconnected(device_id: String, reason: String)`, `note_on(channel: int, note: int, velocity: int, ts_us: int)`, `note_off(channel: int, note: int, velocity: int, ts_us: int)`, `control_change(channel: int, controller: int, value: int, ts_us: int)`, `pitch_bend(channel: int, value: int, ts_us: int)`, `sysex(payload: PackedByteArray, ts_us: int)`, `realtime(byte: int, ts_us: int)`, `panic_completed(device_id: String, notes_released: int)`, `transport_state_changed(state: String)` (`disconnected|scanning|connecting|connected|reconnecting|error`), `error(code: int, message: String)`.
- Methods: `list_devices() -> Array[Dictionary]`, `refresh_devices()`, `connect_device(device_id: String) -> bool`, `disconnect_device()`, `get_active_device() -> Dictionary`, `start_ble_scan()`, `stop_ble_scan()`, `connect_ble(address: String) -> bool`, `get_diagnostics() -> Dictionary`, `reset_diagnostics()`, `simulate_bytes(data: PackedByteArray, ts_us: int = 0)` (test hook).
- Behaviour: single active input device for v1 (hot-swap allowed); on `hotplug_removed`/`unplugged` → immediate `midi_bytes` drain, parser finish, panic, state `disconnected`, optional auto-reconnect by device id with backoff (1, 2, 4, 8, 10 s cap, 3 min window) only for link-lost BLE; 2 s grace before declaring BLE link lost to avoid flapping. ([15])
- Timestamps: convert Android `timestamp_ns` to the engine's `ts_us` at the plugin boundary; never substitute GDScript `Time.get_ticks_usec()` for the transport timestamp (keep arrival time separately for jitter stats).
- Latency measurement hooks: plugin exposes `getClockOffsetUs()` (Android `System.nanoTime()` minus Godot ticks at handshake) and a `sendTestOutput(bytes, delay_ms)` when output is available; engine logs per-1000-events latency/jitter histograms.
- Testability: `MidiStreamParser` and `NoteState` are pure classes with byte-vector unit tests covering split messages, running status, interleaved real-time, SysEx chunking, velocity-0 note on, sustain/sostenuto/soft logic, and unplug panic.

---

## 10. Benchmark plan (USB and BLE latency/jitter, per device)

**Applies to:** Meta Quest 3, PICO 4, PICO 4 Ultra (independently; record OS build, plugin version, keyboard model, hub). **Status: not yet executed — no hardware attached.**

**Transports to measure:** (1) USB-C direct, (2) USB via powered hub, (3) BLE MIDI direct (if supported), (4) 5-pin DIN via USB-MIDI interface.

**Method A — timestamped loopback (event timing):**
1. Use a MIDI loopback (keyboard Local On/Thru or an external USB-MIDI interface wired OUT→IN, as in AOSP's CTS Verifier procedure). Send synthetic Note On bursts scheduled with `MidiInputPort.send(..., futureNs)` at 10 s, 1 s, 100 ms spacing; record `System.nanoTime()` at scheduling and at `MidiReceiver.onSend`.
2. Metrics: schedule-to-receive latency (median, p95, p99, max), **event spacing error** vs. scheduled spacing (jitter), out-of-order events, drops. Run SysEx (64 B / 512 B), pitch-bend sweep, CC flood at 1,000 msg/s, and a 10-minute soak.
3. For BLE, record negotiated connection interval and MTU if accessible from the peripheral/GATT logs; compare arrival spacing vs. 13-bit timestamp spacing.

**Method B — acoustic / visual ground truth (end-to-end, human-relevant):**
1. High-speed camera (240–1000 fps) captures a MIDI-triggered LED/visual flash and the headset audio click / on-screen key highlight in the same frame sequence, OR an oscilloscope/audio-interface loopback records the headset speaker output and the key-press contact closure.
2. Metrics: physical key-press onset → engine event (`note_on.ts_us`), engine event → audio onset, engine event → rendered frame, total key-to-feedback. Report distributions, not single numbers. For the audio leg, record the stream's performance mode and buffer size against Android's low-latency audio guidance (AAudio/Oboe, 48 kHz, exclusive/low-latency mode). ([39])

**Acceptance targets to set after first baseline (suggested):** zero lost/out-of-order events in a 10-minute soak; zero stuck notes on hot-unplug with sustain held; parser error count 0; USB event-spacing jitter p99 ≤ 2 ms and BLE p99 consistent with the negotiated connection interval; end-to-end key-to-sound latency budget agreed with the learning-design owner before any rhythm-mode claim. ([16])

---

## 11. What could not be verified (open items)
- Whether `android.software.midi`, `MidiService`, USB host mode and BLE MIDI are actually enabled on Horizon OS, PICO OS 5.13.x (PICO 4) and PICO OS 5.15.x (PICO 4 Ultra).
- Any first-party latency or jitter number for MIDI or audio output on these headsets.
- USB-C current limits / OTG behaviour on Quest 3 and PICO 4 Ultra (PICO 4's 500 mA limit is documented).
- Whether Quest 3 supports BLE MIDI directly (conflicting third-party statements).
- PICO `XR_BD_spatial_anchor` / `XR_EXT_spatial_entity` interop with Godot core (relevant if anchors are later combined with MIDI setup).

---

## 12. Sources (all accessed 2026-12-26)

1. Android Developers — `android.media.midi` package summary (transports, terminology, timestamps, device/port usage, BLE MIDI, MIDI 2.0): https://developer.android.com/reference/android/media/midi/package-summary
2. Android Open Source Project — MIDI (optional platform feature from Android 6.0; BLE always enabled; AMidi NDK from Android 10; MIDI 2.0 USB from Android 13; virtual UMP Android 15): https://source.android.google.cn/docs/core/audio/midi
3. Android Developers — `MidiManager` reference (API 33 `getDevicesForTransport`, `registerDeviceCallback`, `openBluetoothDevice` semantics): https://developer.android.google.cn/reference/android/media/midi/MidiManager
4. Android Developers — Features and APIs overview, Android 15 ("Virtual MIDI 2.0 devices"): https://developer.android.google.cn/about/versions/15/features
5. AOSP — `MidiManager.java` (`openBluetoothDevice` / UMP notes): https://android.googlesource.com/platform/frameworks/base/+/master/media/java/android/media/midi/MidiManager.java
6. Android Developers — USB host overview (`android.hardware.usb.host`, `UsbManager.requestPermission`, device_filter.xml): https://developer.android.com/develop/connectivity/usb/host
7. AOSP — `android.media.midi` package overview (`package.html`; transports, UMP, virtual device services): https://android.googlesource.com/platform/frameworks/base/+/master/media/java/android/media/midi/package.html
8. Android Developers — Bluetooth permissions (`BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `neverForLocation`, legacy location requirement): https://developer.android.com/develop/connectivity/bluetooth/bt-permissions
9. MIDI Association — "MIDI over Bluetooth Low Energy (BLE-MIDI)" specification page (MMA/AMEI RP-052): https://midi.org/midi-over-bluetooth-low-energy-ble-midi
10. MMA — *Specification for MIDI over Bluetooth Low Energy (BLE-MIDI) 1.0*, Nov 1 2015 (full-text mirror: service/characteristic UUIDs, connection interval, packet encoding, timestamps, running status, performance): https://www.hangar42.nl/wp-content/uploads/2017/10/BLE-MIDI-spec.pdf
11. Google Issue Tracker — "【BLE MIDI】Can't send a long SysEx Message" #246412047 (regression Android 13, fixed in Android T QPR2): https://issuetracker.google.com/issues/246412047
12. TouchDAW manual (community) — Bluetooth LE MIDI, SysEx bug note, Android 12+ Nearby Devices permission: https://www.xmmc.de/touchdaw/man_midi_ble.htm
13. AOSP-derived commit — "BluetoothMidiService: Subtract header from MTU" (Jan 2024): https://github.com/PixelOS-AOSP/android_frameworks_base/commit/a40880a4a2ad17eca2b8904dd38c8d66bdc5b1a5
14. AOSP-derived commit — "Bluetooth MIDI: Set MTU after service discovery" (Sep 2022): https://github.com/PixelOS-AOSP/android_frameworks_base/commit/803d71a21185d58c3be029b45d5505e104be5bc8
15. DEV Community — "Reading a digital piano from Flutter on Android: USB and Bluetooth MIDI without a package" (2026-12-21; `openBluetoothDevice` early-success, GATT pre-check, reconnect policy): https://dev.to/mahdimolavi/reading-a-digital-piano-from-flutter-on-android-usb-and-bluetooth-midi-without-a-package-21a3
16. Android Open Source Project — CTS Verifier MIDI tests (loopback peripherals) and Android 16 release notes (BLE MIDI loopback test update): https://source.android.com/docs/compatibility/cts/cts-midi , https://source.android.google.cn/docs/whatsnew/android-16-release
17. MIDI Field Guide (community) — Transports / BLE-MIDI packet format, latency guidance: https://midi.community/docs/transports/
18. SparkFun Learn — MIDI BLE tutorial (service/characteristic UUIDs, packet layout): https://learn.sparkfun.com/tutorials/midi-ble-tutorial/all
19. Microsoft — Bluetooth LE MIDI Transport Architecture (BLE MIDI 1.0 + 2.0 draft, UMP characteristic `C3B10ECF-88F5-4F7D-BFFA-8AD2C91FBAFE`, timestamp-domain notes): https://microsoft.github.io/MIDI/kb/ble-midi-transport-architecture/
20. Godot 4.8 docs — Android plugins (v2 architecture, `GodotPlugin`, `@UsedByGodot`, `getPluginSignals`, `emitSignal`): https://docs.godotengine.org/en/4.8/tutorials/platform/android/android_plugin.html
21. Godot source — `GodotPlugin.java` (`emitSignal` → `runOnRenderThread`; `getActivity()` migration note): https://github.com/godotengine/godot/blob/master/platform/android/java/lib/src/org/godotengine/godot/plugin/GodotPlugin.java
22. Godot 4.8 class reference — `OS` (`open_midi_inputs` / `get_connected_midi_inputs` implemented on Linux, macOS, Windows, and Web): https://docs.godotengine.org/en/4.8/classes/class_os.html
23. Godot 4.8 — `InputEventMIDI` class reference: https://docs.godotengine.org/en/4.8/classes/class_inputeventmidi.html
24. NullMember/godot-rtmidi (MIT; Android arm64/x86_64, API 29+, BLE picker plugin, `deltatime` = 0 bug on Android, output-port exclusivity; release page describes the MIDI Device API): https://github.com/NullMember/godot-rtmidi
25. Godot Asset Store — MIDI Device Extension by Snopek Games (MIT; GDExtension over OS MIDI API, raw bytes, Android listed): https://store.godotengine.org/asset/snopek-games/godot-midi-device/
26. Meta — AOSP features on Horizon OS (USB networking NCM only; no USB host statement): https://developers.meta.com/vr/documentation/android-apps/features-overview/
27. PICO 4 FAQs (PDF) — Type-C port current output limited to USB 2.0 spec 500 mA; docking station adaptor for higher draw: https://m.media-amazon.com/images/I/91cwo4uYlQL.pdf
28. PICO Community (official forum) — PICO 4 Ultra V5.12.0.U release notes (Bluetooth keyboard/mouse in home space): https://bbs.picoxr.com/post/7425298180235722793
29. overpressure/phoenix releases (community; PICO OS USB-C docks/hubs/charging parity): https://github.com/overpressure/phoenix/releases
30. Godot proposals #2321 (MIDI output, open) and #5805 (MIDI improvements discussion): https://github.com/godotengine/godot-proposals/issues/2321 , https://github.com/godotengine/godot-proposals/discussions/5805
31. PianoVision — Keyboard compatibility list (USB / DIN / Bluetooth dongle; "The Quest doesn't support direct Bluetooth connections"): https://www.pianovision.com/keyboard-compatibility-list/
32. PianoVision on Meta Quest store listing ("Bluetooth MIDI" in V4, Quest 3/3S): https://www.meta.com/experiences/pianovision/5271074762922599/
33. Algoriddim Community — djay on Meta Quest (USB MIDI controllers; Quest 2/Pro/3/3S): https://community.algoriddim.com/t/announcement-algoriddim-launches-djay-app-on-meta-quest/31841
34. "How to connect your MIDI keyboard to your VR head via a USBC/MIDI cable" (YouTube walkthrough; "allow … to access USB MIDI interface" prompt on Quest 3; DIN IN↔OUT tip): https://www.youtube.com/watch?v=buqWtf5bm8Y
35. vrheaven (third-party guide) — Keyboards for PianoVision (powered hub setup, 88-key keyboards): https://vrheaven.io/keyboards-for-pianovision/
36. MediaMarkt listing (retailer, not PICO) — PICO 4 Ultra "USB-C 3.0 OTG (adapter required)", PD: https://www.mediamarkt.de/de/product/_pico-4-ultra-vr-headset-2946735.html
37. Godot 4.8 docs — Integrating with Android APIs (`JavaClassWrapper`): https://docs.godotengine.org/en/4.8/tutorials/platform/android/javaclasswrapper_and_androidruntimeplugin.html
38. PICO Developer — Hardware and software requirements (PICO 4 series OS 5.13.0, PICO 4 Ultra OS 5.14.0+ for Unity SDK 3.x): https://developer.picoxr.com/document/unity/hardware-and-software-requirements/
39. Android Developers — Low latency audio (AAudio/Oboe recommendations; context for audio-feedback latency): https://developer.android.google.cn/games/sdk/oboe/low-latency-audio
40. MIDI.org — "Developing MIDI applications on Android" (JVM vs Native MIDI API comparison): https://midi.org/developing-midi-applications-on-android
41. Godot 4.8 docs — Exporting for Android (Gradle build prerequisites for plugins): https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html
