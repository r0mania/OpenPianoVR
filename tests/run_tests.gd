extends SceneTree
## Dependency-free GDScript test runner.
## Usage: godot --headless --path . --script res://tests/run_tests.gd
## Discovers tests/test_*.gd, instantiates them and runs every method named test_*.


func _init() -> void:
	_run_all()


func _run_all() -> void:
	var filter: String = OS.get_environment("OPVR_TEST_FILTER")
	var test_files: Array[String] = []
	var dir := DirAccess.open("res://tests")
	if dir == null:
		push_error("Unable to open res://tests")
		quit(2)
		return
	for file_name in dir.get_files():
		if file_name.begins_with("test_") and file_name.ends_with(".gd"):
			if filter.is_empty() or file_name.contains(filter):
				test_files.append(file_name)
	test_files.sort()

	var total: int = 0
	var passed: int = 0
	var failed: int = 0
	var all_failures: Array[String] = []
	var start_ms: int = Time.get_ticks_msec()

	for file_name in test_files:
		var script: Script = load("res://tests/" + file_name) as Script
		if script == null or not script.can_instantiate():
			print("LOAD FAIL %s" % file_name)
			failed += 1
			total += 1
			all_failures.append("%s: failed to load script (parse error?)" % file_name)
			continue
		var instance: Variant = script.new()
		if not (instance is TestCase):
			print("SKIP %s (not a TestCase)" % file_name)
			continue
		var test_methods: Array[String] = []
		for method_info in instance.get_method_list():
			var method_name: String = str(method_info["name"])
			if method_name.begins_with("test_") and not test_methods.has(method_name):
				test_methods.append(method_name)
		test_methods.sort()
		print("== %s (%d tests)" % [file_name, test_methods.size()])
		for method_name in test_methods:
			total += 1
			instance.failures.clear()
			instance.assertions = 0
			instance.current_test = method_name
			instance.before_each()
			instance.call(method_name)
			instance.after_each()
			if instance.failures.is_empty():
				passed += 1
				print("  PASS %s (%d assertions)" % [method_name, instance.assertions])
			else:
				failed += 1
				print("  FAIL %s" % method_name)
				for failure in instance.failures:
					print("       - %s" % failure)
					all_failures.append("%s::%s - %s" % [file_name, method_name, failure])

	var elapsed_ms: int = Time.get_ticks_msec() - start_ms
	print("------------------------------------------------------------")
	print("TOTAL %d  PASS %d  FAIL %d  (%d ms)" % [total, passed, failed, elapsed_ms])
	if failed > 0:
		print("FAILURES:")
		for failure in all_failures:
			print("  * %s" % failure)
	quit(0 if failed == 0 else 1)
