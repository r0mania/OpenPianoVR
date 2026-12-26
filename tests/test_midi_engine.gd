extends TestCase
## Tests for MidiInputEngine using MockMidiBackend (no hardware required).


func _setup() -> Array:
	var backend := MockMidiBackend.new()
	backend.add_device("usb-1", "Digital Piano 88", OPVRTypes.Transport.USB)
	backend.add_device("ble-1", "BLE Keys 61", OPVRTypes.Transport.BLUETOOTH_LE)
	var engine := MidiInputEngine.new(backend)
	return [backend, engine]


func test_discovery_selection_and_connection() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var events: Array[String] = []
	engine.device_attached.connect(
		func(device: MidiDeviceDescriptor) -> void: events.append("attached:" + device.id)
	)
	engine.device_opened.connect(
		func(device: MidiDeviceDescriptor) -> void: events.append("opened:" + device.id)
	)
	engine.devices_changed.connect(
		func(devices: Array) -> void: events.append("changed:%d" % devices.size())
	)
	engine.refresh_devices()
	assert_eq(engine.get_devices().size(), 2)
	assert_has(events, "attached:usb-1")
	assert_has(events, "attached:ble-1")
	assert_has(events, "changed:2")
	var usb: MidiDeviceDescriptor = engine.get_device("usb-1")
	assert_not_null(usb)
	assert_true(usb.is_usb)
	assert_true(usb.is_keyboard_like())
	assert_true(engine.get_device("ble-1").is_ble)
	assert_true(engine.select_device("usb-1"))
	assert_false(engine.select_device("does-not-exist"))
	assert_eq(engine.get_selected_device_id(), "usb-1")
	assert_false(engine.is_device_connected(), "selecting must not open the device")
	assert_true(engine.connect_device("usb-1", 100))
	assert_true(engine.is_device_connected())
	assert_eq(engine.get_connected_device().id, "usb-1")
	assert_has(events, "opened:usb-1")
	assert_eq(backend.open_id, "usb-1")
	assert_false(engine.connect_device("does-not-exist", 200))
	assert_eq(engine.get_last_error(), "device_not_found")
	# Repeated refresh without changes must not re-emit devices_changed.
	var count_before: int = events.size()
	engine.refresh_devices()
	assert_eq(events.size(), count_before, "unchanged device list must be quiet")


func test_note_on_off_velocity_and_timestamps() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_ons: Array[NoteDetection] = []
	var note_offs: Array[NoteDetection] = []
	var raw: Array[MidiMessage] = []
	engine.note_on.connect(func(det: NoteDetection) -> void: note_ons.append(det))
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.raw_message.connect(func(msg: MidiMessage) -> void: raw.append(msg))
	assert_true(engine.connect_device("usb-1", 100))
	backend.push_packet([0x90, 60, 100], 2000)
	engine.poll(2100)
	assert_eq(note_ons.size(), 1)
	assert_eq(note_offs.size(), 0)
	assert_eq(engine.get_active_note_count(), 1)
	var on: NoteDetection = note_ons[0]
	assert_eq(on.event_type, OPVRTypes.NoteEventType.NOTE_ON)
	assert_eq(on.midi_note, 60)
	assert_eq(on.velocity, 100)
	assert_eq(on.timestamp_us, 2000, "event timestamp comes from the transport packet")
	assert_eq(on.source, OPVRTypes.DetectionSource.MIDI)
	assert_eq(on.status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_almost_eq(on.confidence, 1.0, 0.0001)
	assert_eq(on.source_id, "usb-1")
	assert_eq(on.reason, "midi_note_on:ch0")
	assert_eq(raw.size(), 1)
	# Release.
	backend.push_packet([0x80, 60, 64], 2500)
	engine.poll(2600)
	assert_eq(note_offs.size(), 1)
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs[0].midi_note, 60)
	assert_eq(note_offs[0].timestamp_us, 2500)
	assert_eq(note_offs[0].status, OPVRTypes.DetectionStatus.CONFIRMED)
	assert_eq(note_offs[0].source, OPVRTypes.DetectionSource.MIDI)
	assert_eq(note_offs[0].reason, "midi_note_off:ch0")
	# Stray Note Off is ignored.
	backend.push_packet([0x80, 60, 0], 2700)
	engine.poll(2800)
	assert_eq(note_offs.size(), 1, "Note Off without an active note must be dropped")
	# Note On with velocity 0 is a release.
	backend.push_packet([0x90, 64, 90, 64, 0], 3000)
	engine.poll(3100)
	assert_eq(note_ons.size(), 2)
	assert_eq(note_ons[1].midi_note, 64)
	assert_eq(note_ons[1].velocity, 90)
	assert_eq(note_offs.size(), 2)
	assert_eq(note_offs[1].midi_note, 64)
	assert_eq(note_offs[1].timestamp_us, 3000)
	assert_eq(engine.get_active_note_count(), 0)


func test_poll_filters_device_and_defaults_timestamp() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_ons: Array[NoteDetection] = []
	engine.note_on.connect(func(det: NoteDetection) -> void: note_ons.append(det))
	engine.connect_device("usb-1", 100)
	backend.push_packet([0x90, 61, 80], 500, "another-device")
	backend.push_packet([0x90, 62, 80], 600, "")
	backend.push_packet([0x90, 63, 80], 0, "usb-1")  # zero timestamp -> poll(now_us)
	engine.poll(9000)
	assert_eq(note_ons.size(), 2)
	assert_eq(note_ons[0].midi_note, 62)
	assert_eq(note_ons[0].timestamp_us, 600)
	assert_eq(note_ons[1].midi_note, 63)
	assert_eq(note_ons[1].timestamp_us, 9000)


func test_running_status_sustain_pitch_bend_and_controllers() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_ons: Array[NoteDetection] = []
	var note_offs: Array[NoteDetection] = []
	var sustain_events: Array = []
	var bends: Array = []
	var ccs: Array = []
	engine.note_on.connect(func(det: NoteDetection) -> void: note_ons.append(det))
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.sustain_changed.connect(
		func(ch: int, pressed: bool, ts: int) -> void: sustain_events.append([ch, pressed, ts])
	)
	engine.pitch_bend_changed.connect(
		func(ch: int, value: int, ts: int) -> void: bends.append([ch, value, ts])
	)
	engine.control_change.connect(
		func(ch: int, cc: int, value: int, ts: int) -> void: ccs.append([ch, cc, value, ts])
	)
	engine.connect_device("usb-1", 100)
	# Sustain on, running-status notes, sustain off.
	backend.push_packet([0xB0, 64, 127, 0x90, 60, 100, 64, 90, 67, 70], 1000)
	engine.poll(1100)
	assert_eq(note_ons.size(), 3)
	assert_eq(engine.get_sustain(0), true)
	assert_eq(sustain_events.size(), 1)
	assert_eq(sustain_events[0], [0, true, 1000])
	assert_eq(ccs.size(), 1)
	backend.push_packet([0xB0, 64, 0], 1200)
	engine.poll(1300)
	assert_eq(engine.get_sustain(0), false)
	assert_eq(sustain_events.size(), 2)
	assert_eq(sustain_events[1], [0, false, 1200])
	assert_eq(engine.get_active_note_count(), 3, "releasing the pedal does not release keys")
	# Pitch bend.
	backend.push_packet([0xE0, 0x00, 0x40, 0xE0, 0x7F, 0x7F], 1400)
	engine.poll(1500)
	assert_eq(bends.size(), 2)
	assert_eq(bends[0], [0, 8192, 1400])
	assert_eq(bends[1], [0, 16383, 1400])
	assert_eq(engine.get_pitch_bend(0), 16383)
	# Reset all controllers: sustain off, pitch bend centred.
	backend.push_packet([0xB0, 64, 127], 1600)
	engine.poll(1700)
	backend.push_packet([0xB0, 121, 0], 1800)
	engine.poll(1900)
	assert_eq(engine.get_sustain(0), false)
	assert_eq(engine.get_pitch_bend(0), 8192)
	assert_eq(engine.get_control_value(0, 121), 0)
	# All notes off.
	backend.push_packet([0xB0, 123, 0], 2000)
	engine.poll(2100)
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 3)
	for det in note_offs:
		assert_true(det.reason.begins_with("cc123_all_notes_off"), "reason was: %s" % det.reason)
		assert_eq(det.timestamp_us, 2000)
		assert_eq(det.status, OPVRTypes.DetectionStatus.CONFIRMED)
	# All sound off.
	backend.push_packet([0x90, 72, 100, 0xB0, 120, 0], 2200)
	engine.poll(2300)
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 4)
	assert_true(note_offs[3].reason.begins_with("cc120_all_sound_off"))


func test_retrigger_releases_previous_instance_first() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var log: Array[String] = []
	var offs: Array[NoteDetection] = []
	engine.note_on.connect(func(det: NoteDetection) -> void: log.append("on:%d" % det.midi_note))
	engine.note_off.connect(
		func(det: NoteDetection) -> void:
			log.append("off:%d" % det.midi_note)
			offs.append(det)
	)
	engine.connect_device("usb-1", 100)
	backend.push_packet([0x90, 60, 100, 60, 64], 1000)
	engine.poll(1100)
	assert_eq(log, ["on:60", "off:60", "on:60"])
	assert_eq(offs.size(), 1)
	assert_true(offs[0].reason.begins_with("midi_retrigger"))
	assert_eq(engine.get_active_note_count(), 1)


func test_explicit_disconnect_releases_notes_and_disables_auto_reconnect() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_offs: Array[NoteDetection] = []
	var closed: Array[String] = []
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.device_closed.connect(
		func(device_id: String, reason: String) -> void:
			closed.append("%s:%s" % [device_id, reason])
	)
	engine.connect_device("usb-1", 100)
	backend.push_packet([0x90, 64, 80, 0x90, 60, 80], 200)
	engine.poll(300)
	assert_eq(engine.get_active_note_count(), 2)
	engine.disconnect_device(5000)
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 2)
	assert_eq(note_offs[0].midi_note, 60, "release order is deterministic (ascending note)")
	assert_eq(note_offs[1].midi_note, 64)
	assert_eq(note_offs[0].timestamp_us, 5000)
	assert_true(note_offs[0].reason.begins_with("user_disconnect"))
	assert_eq(closed, ["usb-1:user_disconnect"])
	assert_false(engine.is_device_connected())
	assert_gt(float(backend.close_calls), 0.0)
	# Auto-reconnect must NOT fire after an explicit disconnect.
	engine.poll(10000000)
	assert_false(engine.is_device_connected())
	# Manual reconnect works.
	assert_true(engine.connect_device("usb-1", 10000001))
	assert_true(engine.is_device_connected())


func test_hot_unplug_releases_notes_and_replug_reconnects() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_offs: Array[NoteDetection] = []
	var log: Array[String] = []
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.device_detached.connect(
		func(device_id: String) -> void: log.append("detached:" + device_id)
	)
	engine.device_closed.connect(
		func(device_id: String, reason: String) -> void:
			log.append("closed:%s:%s" % [device_id, reason])
	)
	engine.device_opened.connect(
		func(device: MidiDeviceDescriptor) -> void: log.append("opened:" + device.id)
	)
	engine.connect_device("usb-1", 100)
	backend.push_packet([0x90, 60, 100], 200)
	engine.poll(300)
	assert_eq(engine.get_active_note_count(), 1)
	# Unplug.
	backend.unplug("usb-1")
	engine.poll(1000)
	assert_false(engine.is_device_connected())
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 1)
	assert_eq(note_offs[0].midi_note, 60)
	assert_eq(note_offs[0].timestamp_us, 1000)
	assert_true(note_offs[0].reason.begins_with("device_detached"))
	assert_has(log, "detached:usb-1")
	assert_has(log, "closed:usb-1:device_detached")
	# Still unplugged: polls must not reconnect or spam attempts.
	engine.poll(1500)
	assert_false(engine.is_device_connected())
	# Replug: auto-reconnect on a later poll.
	backend.add_device("usb-1", "Digital Piano 88", OPVRTypes.Transport.USB)
	engine.poll(2000000)
	assert_true(
		engine.is_device_connected(), "device must be reconnected automatically after replug"
	)
	assert_eq(engine.get_connected_device().id, "usb-1")
	assert_has(log, "opened:usb-1")
	backend.push_packet([0x90, 62, 90], 2000100)
	engine.poll(2000200)
	assert_eq(engine.get_active_note_count(), 1)


func test_failed_open_and_retry_with_cooldown() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	backend.fail_open_for["usb-1"] = "busy"
	assert_false(engine.connect_device("usb-1", 1000))
	assert_false(engine.is_device_connected())
	assert_eq(engine.get_last_error(), "busy")
	# Auto-retry only after the cooldown.
	engine.poll(1100000)  # attempt 1 at 1.1s -> fails again (last attempt 1.1s)
	assert_false(engine.is_device_connected())
	backend.fail_open_for.erase("usb-1")
	engine.poll(1300000)  # 0.2s after last attempt -> cooldown not elapsed
	assert_false(engine.is_device_connected())
	engine.poll(1600000)  # 0.5s after last attempt -> retry succeeds
	assert_true(engine.is_device_connected())


func test_switching_devices_releases_and_resets_parser() -> void:
	var pair: Array = _setup()
	var backend: MockMidiBackend = pair[0]
	var engine: MidiInputEngine = pair[1]
	var note_offs: Array[NoteDetection] = []
	var log: Array[String] = []
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	engine.device_closed.connect(
		func(device_id: String, reason: String) -> void:
			log.append("closed:%s:%s" % [device_id, reason])
	)
	engine.device_opened.connect(
		func(device: MidiDeviceDescriptor) -> void: log.append("opened:" + device.id)
	)
	engine.connect_device("usb-1", 100)
	backend.push_packet([0x90, 60, 100], 200)  # holds note 60
	backend.push_packet([0x90, 65], 210)  # incomplete message left in parser
	engine.poll(300)
	assert_eq(engine.get_active_note_count(), 1)
	assert_true(engine.connect_device("ble-1", 400))
	assert_eq(engine.get_connected_device().id, "ble-1")
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_offs.size(), 1)
	assert_eq(note_offs[0].midi_note, 60)
	assert_eq(note_offs[0].timestamp_us, 400)
	assert_true(note_offs[0].reason.begins_with("switching_device"))
	assert_has(log, "closed:usb-1:switching_device")
	assert_has(log, "opened:ble-1")
	# Parser state from the old device must not leak into the new device.
	backend.push_packet([0x90, 67, 80], 500, "ble-1")
	engine.poll(600)
	assert_eq(engine.get_active_note_count(), 1)
	var active: Array[Dictionary] = engine.get_active_notes()
	assert_eq(
		active[0]["note"], 67, "stale partial message from usb-1 must not corrupt ble-1 stream"
	)


func test_direct_raw_bytes_multi_channel_and_sustain_state() -> void:
	var engine := MidiInputEngine.new()
	var note_ons: Array[NoteDetection] = []
	var note_offs: Array[NoteDetection] = []
	engine.note_on.connect(func(det: NoteDetection) -> void: note_ons.append(det))
	engine.note_off.connect(func(det: NoteDetection) -> void: note_offs.append(det))
	# Same pitch on two channels is tracked independently.
	engine.ingest_raw_bytes(PackedByteArray([0x90, 60, 100, 0x91, 60, 70]), 100)
	assert_eq(note_ons.size(), 2)
	assert_eq(engine.get_active_note_count(), 2)
	engine.ingest_raw_bytes(PackedByteArray([0x80, 60, 0]), 200)
	assert_eq(note_offs.size(), 1)
	assert_eq(engine.get_active_note_count(), 1)
	engine.ingest_raw_bytes(PackedByteArray([0x91, 60, 0]), 300)
	assert_eq(note_offs.size(), 2)
	assert_eq(engine.get_active_note_count(), 0)
	assert_eq(note_ons[0].source_id, "")
	assert_true(note_ons[0].reason.ends_with(":ch0"))
	assert_true(note_ons[1].reason.ends_with(":ch1"))
