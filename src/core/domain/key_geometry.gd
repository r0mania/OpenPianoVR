class_name KeyGeometry
extends RefCounted
## Axis-aligned geometry of one piano key in piano-local space.
##
## Axes: +X = right (higher pitch), +Z = towards player, +Y = up.
## White keys span z in [z_min, z_max] = [-white_key_depth, 0] with top surface at y = 0.
## Black keys sit above the back part of the white keys: top surface at y = black_key_height.

var midi_note: int = -1
var is_black: bool = false
## For white keys: index among white keys (0-based, left to right).
## For black keys: index of the white key immediately to its left.
var white_index: int = -1
## Index of this key in layout order (ascending MIDI note == left to right).
var order_index: int = -1
var x_min: float = 0.0
var x_max: float = 0.0
var z_min: float = 0.0
var z_max: float = 0.0
var top_y: float = 0.0


func center_x() -> float:
	return (x_min + x_max) * 0.5


func center_z() -> float:
	return (z_min + z_max) * 0.5


func width() -> float:
	return x_max - x_min


func depth() -> float:
	return z_max - z_min


## Centre of the playable top surface.
func top_center() -> Vector3:
	return Vector3(center_x(), top_y, center_z())


func contains_x(x: float) -> bool:
	return x >= x_min and x <= x_max


func contains_xz(x: float, z: float) -> bool:
	return x >= x_min and x <= x_max and z >= z_min and z <= z_max


func get_aabb() -> AABB:
	return AABB(Vector3(x_min, 0.0, z_min), Vector3(width(), top_y, depth()))


## Signed vertical clearance of a point above the key's top surface (metres).
## Negative means the point is below the top surface.
func clearance_of(point: Vector3) -> float:
	return point.y - top_y


## Horizontal distance from a point's XZ projection to this key's footprint
## (0 if the projection is inside the footprint).
func horizontal_distance_xz(x: float, z: float) -> float:
	var dx: float = 0.0
	if x < x_min:
		dx = x_min - x
	elif x > x_max:
		dx = x - x_max
	var dz: float = 0.0
	if z < z_min:
		dz = z_min - z
	elif z > z_max:
		dz = z - z_max
	return sqrt(dx * dx + dz * dz)


func describe() -> String:
	return (
		"midi=%d %s x=[%.4f,%.4f] z=[%.4f,%.4f] top_y=%.4f"
		% [midi_note, "black" if is_black else "white", x_min, x_max, z_min, z_max, top_y]
	)
