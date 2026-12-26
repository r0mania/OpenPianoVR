extends TestCase
## Tests for the incremental MIDI 1.0 byte-stream parser.


func _bytes(values: Array) -> PackedByteArray:
	var packed := PackedByteArray()
	for value in values:
		packed.append(int(value) & 0xFF)
	return packed


func test_note_on_and_note_off() -> void:
	var parser := MidiParser.new()
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0x90, 60, 100]), 1000)
	assert_eq(out.size(), 1)
	var on: MidiMessage = out[0]
	assert_eq(on.kind, MidiMessage.Kind.NOTE_ON)
	assert_eq(on.channel, 0)
	assert_eq(on.data1, 60)
	assert_eq(on.data2, 100)
	assert_eq(on.timestamp_us, 1000)
	assert_true(on.is_note_on())
	assert_false(on.is_note_off())
	var off: Array[MidiMessage] = parser.feed_bytes(_bytes([0x81, 60, 0]), 2000)
	assert_eq(off.size(), 1)
	assert_eq(off[0].kind, MidiMessage.Kind.NOTE_OFF)
	assert_eq(off[0].channel, 1)
	assert_true(off[0].is_note_off())
	assert_eq(off[0].timestamp_us, 2000)


func test_velocity_zero_note_on_is_note_off() -> void:
	var parser := MidiParser.new()
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0x90, 60, 0]), 5)
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, MidiMessage.Kind.NOTE_ON)
	assert_true(out[0].is_note_off())
	assert_false(out[0].is_note_on())


func test_running_status_and_split_packets() -> void:
	var parser := MidiParser.new()
	assert_eq(parser.feed_byte(0x90, 10).size(), 0)
	assert_eq(parser.feed_byte(60, 10).size(), 0)
	var first: Array[MidiMessage] = parser.feed_byte(100, 10)
	assert_eq(first.size(), 1)
	assert_eq(first[0].data1, 60)
	assert_eq(parser.get_running_status(), 0x90)
	# Second note reuses running status and is split across two packets.
	assert_eq(parser.feed_bytes(_bytes([64]), 20).size(), 0)
	var second: Array[MidiMessage] = parser.feed_bytes(_bytes([90]), 20)
	assert_eq(second.size(), 1)
	assert_eq(second[0].kind, MidiMessage.Kind.NOTE_ON)
	assert_eq(second[0].data1, 64)
	assert_eq(second[0].data2, 90)
	assert_eq(second[0].timestamp_us, 20)
	var third: Array[MidiMessage] = parser.feed_bytes(_bytes([67, 0]), 30)
	assert_eq(third.size(), 1)
	assert_true(third[0].is_note_off(), "running status note on with velocity 0 is a release")
	assert_eq(third[0].data1, 67)


func test_realtime_interleaved_preserves_state() -> void:
	var parser := MidiParser.new()
	# Real-time bytes are emitted at the position they occur, even between the two
	# data bytes of a channel message. The interrupted message still completes.
	var out: Array[MidiMessage] = parser.feed_bytes(
		_bytes([0x90, 60, 0xF8, 100, 0xFE, 0x80, 60, 0xF8, 0]), 50
	)
	assert_eq(out.size(), 5)
	assert_eq(out[0].kind, MidiMessage.Kind.REALTIME)
	assert_eq(out[0].status, 0xF8)
	assert_eq(out[1].kind, MidiMessage.Kind.NOTE_ON)
	assert_eq(out[1].data1, 60)
	assert_eq(out[1].data2, 100)
	assert_eq(out[2].kind, MidiMessage.Kind.REALTIME)
	assert_eq(out[2].status, 0xFE)
	assert_eq(out[3].kind, MidiMessage.Kind.REALTIME)
	assert_eq(out[3].status, 0xF8)
	assert_eq(out[4].kind, MidiMessage.Kind.NOTE_OFF)
	assert_eq(out[4].data1, 60)
	for msg in out:
		assert_eq(msg.timestamp_us, 50)


func test_sysex_accumulation_with_realtime() -> void:
	var parser := MidiParser.new()
	var out: Array[MidiMessage] = parser.feed_bytes(
		_bytes([0xF0, 0x7E, 0x06, 0xF8, 0x01, 0x02, 0xF7]), 77
	)
	assert_eq(out.size(), 2)
	assert_eq(out[0].kind, MidiMessage.Kind.REALTIME)
	assert_eq(out[1].kind, MidiMessage.Kind.SYSEX)
	assert_eq(out[1].payload, _bytes([0x7E, 0x06, 0x01, 0x02]))
	assert_eq(out[1].timestamp_us, 77)
	assert_eq(parser.truncated_sysex_count, 0)


func test_sysex_cancels_running_status() -> void:
	var parser := MidiParser.new()
	parser.feed_bytes(_bytes([0x90, 60]), 0)  # incomplete running-status message pending
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF0, 0x01, 0xF7, 60, 100]), 10)
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, MidiMessage.Kind.SYSEX)
	assert_eq(out[0].payload.size(), 1)
	assert_eq(parser.get_running_status(), 0)
	assert_eq(parser.dropped_data_bytes, 2, "stray data bytes after SysEx are dropped")


func test_interrupted_sysex_is_discarded_and_new_status_processed() -> void:
	var parser := MidiParser.new()
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF0, 0x01, 0x02, 0x90, 60, 100]), 10)
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, MidiMessage.Kind.NOTE_ON)
	assert_eq(out[0].data1, 60)
	assert_eq(parser.truncated_sysex_count, 1)


func test_system_common_cancels_running_status() -> void:
	var parser := MidiParser.new()
	var first: Array[MidiMessage] = parser.feed_bytes(_bytes([0x90, 60, 100]), 0)
	assert_eq(first.size(), 1)
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF2, 0x10, 0x20, 64, 100]), 10)
	assert_eq(out.size(), 1)
	assert_eq(out[0].kind, MidiMessage.Kind.SYSTEM_COMMON)
	assert_eq(out[0].status, 0xF2)
	assert_eq(out[0].data1, 0x10)
	assert_eq(out[0].data2, 0x20)
	assert_eq(parser.dropped_data_bytes, 2)
	assert_eq(parser.get_running_status(), 0)
	# Tune request has zero data bytes and completes immediately.
	var tune: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF6]), 20)
	assert_eq(tune.size(), 1)
	assert_eq(tune[0].status, 0xF6)
	# MTC quarter frame (1 data byte) and song select (1 data byte).
	var mtc: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF1, 0x2A, 0xF3, 0x07]), 30)
	assert_eq(mtc.size(), 2)
	assert_eq(mtc[0].status, 0xF1)
	assert_eq(mtc[0].data1, 0x2A)
	assert_eq(mtc[1].status, 0xF3)
	assert_eq(mtc[1].data1, 0x07)


func test_pitch_bend_14_bit() -> void:
	var parser := MidiParser.new()
	var center: Array[MidiMessage] = parser.feed_bytes(_bytes([0xE0, 0x00, 0x40]), 0)
	assert_eq(center.size(), 1)
	assert_eq(center[0].kind, MidiMessage.Kind.PITCH_BEND)
	assert_eq(center[0].pitch_bend_raw(), 8192)
	assert_eq(center[0].pitch_bend_centered(), 0)
	var top: Array[MidiMessage] = parser.feed_bytes(_bytes([0xE0, 0x7F, 0x7F]), 0)
	assert_eq(top[0].pitch_bend_raw(), 16383)
	assert_eq(top[0].pitch_bend_centered(), 8191)
	var bottom: Array[MidiMessage] = parser.feed_bytes(_bytes([0xE0, 0x00, 0x00]), 0)
	assert_eq(bottom[0].pitch_bend_raw(), 0)
	assert_eq(bottom[0].pitch_bend_centered(), -8192)


func test_one_data_byte_messages() -> void:
	var parser := MidiParser.new()
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([0xC2, 5, 0xD2, 77, 0xC2, 9]), 0)
	assert_eq(out.size(), 3)
	assert_eq(out[0].kind, MidiMessage.Kind.PROGRAM_CHANGE)
	assert_eq(out[0].channel, 2)
	assert_eq(out[0].data1, 5)
	assert_eq(out[1].kind, MidiMessage.Kind.CHANNEL_PRESSURE)
	assert_eq(out[1].channel, 2)
	assert_eq(out[1].data1, 77)
	assert_eq(out[2].kind, MidiMessage.Kind.PROGRAM_CHANGE)
	assert_eq(out[2].data1, 9, "running status applies to one-data-byte messages")
	var poly: Array[MidiMessage] = parser.feed_bytes(_bytes([0xA0, 60, 55]), 0)
	assert_eq(poly.size(), 1)
	assert_eq(poly[0].kind, MidiMessage.Kind.POLY_AFTERTOUCH)
	assert_eq(poly[0].data1, 60)
	assert_eq(poly[0].data2, 55)


func test_malformed_input_recovery() -> void:
	var parser := MidiParser.new()
	var stray: Array[MidiMessage] = parser.feed_bytes(_bytes([60, 100]), 0)
	assert_eq(stray.size(), 0)
	assert_eq(parser.dropped_data_bytes, 2)
	# New status byte interrupts an incomplete message.
	var recovered: Array[MidiMessage] = parser.feed_bytes(_bytes([0x90, 60, 0x90, 64, 100]), 0)
	assert_eq(recovered.size(), 1)
	assert_eq(recovered[0].data1, 64)
	assert_eq(recovered[0].data2, 100)
	# Undefined status bytes 0xF4/0xF5 are ignored.
	var undefined: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF4, 0xF5]), 0)
	assert_eq(undefined.size(), 0)
	# Out-of-order EOX outside SysEx is ignored.
	var eox: Array[MidiMessage] = parser.feed_bytes(_bytes([0xF7]), 0)
	assert_eq(eox.size(), 0)


func test_reset_clears_running_status_and_pending_data() -> void:
	var parser := MidiParser.new()
	parser.feed_bytes(_bytes([0x90, 60]), 0)
	parser.reset()
	var out: Array[MidiMessage] = parser.feed_bytes(_bytes([62, 100]), 0)
	assert_eq(out.size(), 0)
	assert_eq(parser.dropped_data_bytes, 2)
	var fresh: Array[MidiMessage] = parser.feed_bytes(_bytes([0x90, 62, 100]), 0)
	assert_eq(fresh.size(), 1)
	assert_eq(fresh[0].data1, 62)
