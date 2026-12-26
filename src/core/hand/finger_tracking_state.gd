class_name FingerTrackingState
extends RefCounted
## Derived per-finger tracking state maintained by PianoHandTrackingEngine.
## One instance exists for each of the 10 fingers (2 hands x 5 fingers).

var hand_id: int = OPVRTypes.HandId.UNKNOWN
var finger_id: int = OPVRTypes.FingerId.UNKNOWN
## True only while the current frame provides a reliable fingertip for this finger.
var valid: bool = false
## Last valid fingertip position in piano-local metres.
var tip_position: Vector3 = Vector3.ZERO
## Smoothed fingertip velocity (m/s, piano-local axes; negative Y = downward).
var tip_velocity_mps: Vector3 = Vector3.ZERO
var tip_speed_mps: float = 0.0
## Unit vector from the penultimate joint to the fingertip (last valid frame).
var direction: Vector3 = Vector3.DOWN
## Total finger chain bend in degrees (0 = straight, last valid frame).
var flexion_deg: float = 0.0
## Confidence 0..1: provider-reported when available, otherwise derived coverage.
var confidence: float = 0.0
## "provider" | "derived_coverage" | "none"
var confidence_source: String = "none"
var last_seen_us: int = 0
var first_seen_us: int = 0
var frames_tracked: int = 0


func label() -> String:
	return OPVRTypes.finger_label(hand_id, finger_id)


func describe() -> String:
	return (
		"%s valid=%s tip=(%.3f,%.3f,%.3f) v=%.2f m/s flex=%.0f deg conf=%.2f (%s)"
		% [
			label(),
			str(valid),
			tip_position.x,
			tip_position.y,
			tip_position.z,
			tip_speed_mps,
			flexion_deg,
			confidence,
			confidence_source,
		]
	)
