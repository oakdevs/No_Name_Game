extends SceneTree
## Headless test runner that discovers and runs res://tests/test_*.gd suites.
## Usage:
##   godot --headless --path . --script res://tests/test_runner.gd
##   godot --headless --path . --script res://tests/test_runner.gd -- --suite test_data_registry
## A suite with "const NEEDS_TREE: bool = true" runs after the others, with the root in the
## tree, and its run_tests() may await frames between cases.

const EXCLUDED_FILES: PackedStringArray = [
	"test_runner.gd",
	"test_context.gd",
]

var _total_suites: int = 0
var _failed_suites: int = 0
var _total_cases: int = 0
var _total_assertions: int = 0
var _total_failures: int = 0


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

	var script_errors: TestContext.ScriptErrorCounter = TestContext.ScriptErrorCounter.new()
	OS.add_logger(script_errors)

	# Until the first frame the root is not inside the tree yet: no focus, no layout.
	var in_tree_paths: PackedStringArray = []
	for path: String in suite_paths:
		if _needs_tree(path):
			in_tree_paths.append(path)
		else:
			await _run_suite(path, script_errors)
	if not in_tree_paths.is_empty():
		await process_frame
		for path: String in in_tree_paths:
			await _run_suite(path, script_errors)

	OS.remove_logger(script_errors)
	print("----------------------------------------")
	print("Summary: %d suites (%d failed), %d cases, %d assertions, %d failures" % [
		_total_suites, _failed_suites, _total_cases, _total_assertions, _total_failures
	])

	quit(1 if (_failed_suites > 0 or _total_failures > 0) else 0)


func _needs_tree(path: String) -> bool:
	var script: GDScript = load(path) as GDScript
	return script != null and bool(script.get_script_constant_map().get("NEEDS_TREE", false))


func _run_suite(path: String, script_errors: TestContext.ScriptErrorCounter) -> void:
	var script: GDScript = load(path) as GDScript
	# A script with a parse error loads, but new() on it would end the runner without quit().
	if script == null or not script.can_instantiate():
		printerr("[ERROR] Failed to load test script: %s" % path)
		_failed_suites += 1
		_total_failures += 1
		return

	var suite_instance: Object = script.new()
	if suite_instance == null or not suite_instance.has_method("run_tests"):
		printerr("[ERROR] Test script missing run_tests(t: TestContext): %s" % path)
		_failed_suites += 1
		_total_failures += 1
		return

	var ctx: TestContext = TestContext.new()
	ctx.script_errors = script_errors
	ctx.suite_name = path.get_file().get_basename()
	_total_suites += 1
	print("=== Suite: %s ===" % ctx.suite_name)
	await suite_instance.call("run_tests", ctx)

	_total_cases += ctx.cases_run
	_total_assertions += ctx.passed_assertions + ctx.failed_assertions
	_total_failures += ctx.failed_assertions
	if ctx.failed_assertions > 0:
		_failed_suites += 1
		print("Suite %s: FAIL (%d failed assertions)" % [ctx.suite_name, ctx.failed_assertions])
	else:
		print("Suite %s: PASS (%d cases, %d assertions)" % [ctx.suite_name, ctx.cases_run, ctx.passed_assertions])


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
