class_name MidiDeviceDescriptor
extends RefCounted
## Transport-neutral description of a MIDI input device.

var id: String = ""
var name: String = ""
var manufacturer: String = ""
var transport: int = OPVRTypes.Transport.UNKNOWN
var input_ports: int = 0
var output_ports: int = 0
var connected: bool = true
var is_ble: bool = false
var is_usb: bool = false
var extra: Dictionary = {}


static func make(
	p_id: String, p_name: String, p_transport: int, p_input_ports: int = 1
) -> MidiDeviceDescriptor:
	var descriptor := MidiDeviceDescriptor.new()
	descriptor.id = p_id
	descriptor.name = p_name
	descriptor.transport = p_transport
	descriptor.input_ports = p_input_ports
	descriptor.is_usb = p_transport == OPVRTypes.Transport.USB
	descriptor.is_ble = p_transport == OPVRTypes.Transport.BLUETOOTH_LE
	descriptor.manufacturer = ""
	descriptor.output_ports = 0
	descriptor.connected = true
	return descriptor


## Convenience predicate so the UI can suggest MIDI for digital pianos without ever
## blocking non-MIDI play.
func is_keyboard_like() -> bool:
	if is_usb or is_ble:
		return true
	var lower: String = name.to_lower()
	return (
		lower.contains("piano")
		or lower.contains("keyboard")
		or lower.contains("midi")
		or lower.contains("keys")
	)


func describe() -> String:
	return (
		"%s [%s, %s, in=%d out=%d]"
		% [name, id, OPVRTypes.transport_name(transport), input_ports, output_ports]
	)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"manufacturer": manufacturer,
		"transport": OPVRTypes.transport_name(transport),
		"input_ports": input_ports,
		"output_ports": output_ports,
		"connected": connected,
	}
