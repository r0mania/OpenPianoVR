class_name TestCase
extends RefCounted
## Minimal assertion base class for OpenPianoVR's dependency-free test runner.

var failures: Array[String] = []
var assertions: int = 0
var current_test: String = ""


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(message: String) -> void:
	failures.append(message)


func _check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	_check(condition, "expected true but was false%s" % _suffix(message))


func assert_false(condition: bool, message: String = "") -> void:
	_check(not condition, "expected false but was true%s" % _suffix(message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	assertions += 1
	if not _deep_equal(actual, expected):
		failures.append("expected %s but got %s%s" % [str(expected), str(actual), _suffix(message)])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	assertions += 1
	if _deep_equal(actual, unexpected):
		failures.append("expected value different from %s%s" % [str(unexpected), _suffix(message)])


func assert_almost_eq(
	actual: float, expected: float, epsilon: float = 0.0001, message: String = ""
) -> void:
	assertions += 1
	if is_nan(actual) or absf(actual - expected) > epsilon:
		failures.append(
			"expected %.6f +/- %.6f but got %.6f%s" % [expected, epsilon, actual, _suffix(message)]
		)


func assert_lt(actual: float, limit: float, message: String = "") -> void:
	assertions += 1
	if not (actual < limit):
		failures.append("expected %s < %s%s" % [str(actual), str(limit), _suffix(message)])


func assert_lte(actual: float, limit: float, message: String = "") -> void:
	assertions += 1
	if not (actual <= limit):
		failures.append("expected %s <= %s%s" % [str(actual), str(limit), _suffix(message)])


func assert_gt(actual: float, limit: float, message: String = "") -> void:
	assertions += 1
	if not (actual > limit):
		failures.append("expected %s > %s%s" % [str(actual), str(limit), _suffix(message)])


func assert_gte(actual: float, limit: float, message: String = "") -> void:
	assertions += 1
	if not (actual >= limit):
		failures.append("expected %s >= %s%s" % [str(actual), str(limit), _suffix(message)])


func assert_null(value: Variant, message: String = "") -> void:
	assertions += 1
	if value != null:
		failures.append("expected null but got %s%s" % [str(value), _suffix(message)])


func assert_not_null(value: Variant, message: String = "") -> void:
	assertions += 1
	if value == null:
		failures.append("expected non-null value%s" % _suffix(message))


func assert_has(container: Variant, value: Variant, message: String = "") -> void:
	assertions += 1
	var found: bool = false
	if container is Array or container is PackedStringArray or container is PackedInt32Array:
		found = container.has(value)
	elif container is Dictionary:
		found = container.has(value)
	if not found:
		failures.append("expected container to contain %s%s" % [str(value), _suffix(message)])


func assert_not_has(container: Variant, value: Variant, message: String = "") -> void:
	assertions += 1
	var found: bool = false
	if container is Array or container is PackedStringArray or container is PackedInt32Array:
		found = container.has(value)
	elif container is Dictionary:
		found = container.has(value)
	if found:
		failures.append("expected container not to contain %s%s" % [str(value), _suffix(message)])


func _suffix(message: String) -> String:
	if message.is_empty():
		return ""
	return " (%s)" % message


static func _deep_equal(a: Variant, b: Variant) -> bool:
	if a == null or b == null:
		return a == b
	if (a is Array) and (b is Array):
		if a.size() != b.size():
			return false
		for i in range(a.size()):
			if not _deep_equal(a[i], b[i]):
				return false
		return true
	if (a is Dictionary) and (b is Dictionary):
		if a.size() != b.size():
			return false
		for key in a.keys():
			if not b.has(key):
				return false
			if not _deep_equal(a[key], b[key]):
				return false
		return true
	return a == b
