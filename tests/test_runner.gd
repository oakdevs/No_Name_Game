extends SceneTree
## Headless test runner that discovers and runs res://tests/test_*.gd suites.
## Usage:
##   godot --headless --path . --script res://tests/test_runner.gd
##   godot --headless --path . --script res://tests/test_runner.gd -- --suite test_data_registry

const EXCLUDED_FILES: PackedStringArray = [
	"test_runner.gd",
	"test_context.gd",
]


func _initialize() -> void:
	var suite_filter: String = _parse_suite_filter()
	var suite_paths: PackedStringArray = _discover_suites(suite_filter)

	if suite_paths.is_empty():
		if suite_filter != "":
			printerr("No test suite matched filter: %s" % suite_filter)
			quit(1)
			return
		print("No test suites found yet in res://tests/ (bootstrap OK).")
		quit(0)
		return

	var total_suites: int = 0
	var failed_suites: int = 0
	var total_cases: int = 0
	var total_assertions: int = 0
	var total_failures: int = 0

	var script_errors: TestContext.ScriptErrorCounter = TestContext.ScriptErrorCounter.new()
	OS.add_logger(script_errors)

	for path: String in suite_paths:
		var script_res: Resource = load(path)
		if script_res == null or not (script_res is GDScript):
			printerr("[ERROR] Failed to load test script: %s" % path)
			failed_suites += 1
			total_failures += 1
			continue

		var suite_instance: Object = (script_res as GDScript).new()
		if suite_instance == null or not suite_instance.has_method("run_tests"):
			printerr("[ERROR] Test script missing run_tests(t: TestContext): %s" % path)
			failed_suites += 1
			total_failures += 1
			continue

		var ctx: TestContext = TestContext.new()
		ctx.script_errors = script_errors
		ctx.suite_name = path.get_file().get_basename()
		total_suites += 1
		print("=== Suite: %s ===" % ctx.suite_name)
		suite_instance.call("run_tests", ctx)

		total_cases += ctx.cases_run
		total_assertions += ctx.passed_assertions + ctx.failed_assertions
		total_failures += ctx.failed_assertions
		if ctx.failed_assertions > 0:
			failed_suites += 1
			print("Suite %s: FAIL (%d failed assertions)" % [ctx.suite_name, ctx.failed_assertions])
		else:
			print("Suite %s: PASS (%d cases, %d assertions)" % [ctx.suite_name, ctx.cases_run, ctx.passed_assertions])

	OS.remove_logger(script_errors)
	print("----------------------------------------")
	print("Summary: %d suites (%d failed), %d cases, %d assertions, %d failures" % [
		total_suites, failed_suites, total_cases, total_assertions, total_failures
	])

	quit(1 if (failed_suites > 0 or total_failures > 0) else 0)


func _parse_suite_filter() -> String:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(user_args.size()):
		if user_args[i] == "--suite" and i + 1 < user_args.size():
			return user_args[i + 1]
	return ""


func _discover_suites(suite_filter: String) -> PackedStringArray:
	var found: PackedStringArray = []
	var dir: DirAccess = DirAccess.open("res://tests")
	if dir == null:
		return found

	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.begins_with("test_") and fname.ends_with(".gd"):
			if not EXCLUDED_FILES.has(fname):
				var base: String = fname.get_basename()
				if suite_filter == "" or base == suite_filter or fname == suite_filter:
					found.append("res://tests/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()

	found.sort()
	return found
