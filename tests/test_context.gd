class_name TestContext
extends RefCounted
## Lightweight typed assertion context passed to headless test suites.

## Counts GDScript runtime errors. A script error aborts the running test function without
## failing an assertion, so without this a crashed case would be reported as passed.
class ScriptErrorCounter extends Logger:
	var count: int = 0
	var _mutex: Mutex = Mutex.new()

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		_code: String,
		_rationale: String,
		_editor_notify: bool,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			_mutex.lock()
			count += 1
			_mutex.unlock()


var script_errors: ScriptErrorCounter = null
var suite_name: String = ""
var current_case: String = ""
var passed_assertions: int = 0
var failed_assertions: int = 0
var cases_run: int = 0
var cases_failed: int = 0
var failure_messages: Array[String] = []


func run_case(case_name: String, fn: Callable) -> void:
	current_case = case_name
	cases_run += 1
	var before_failures: int = failed_assertions
	var before_errors: int = script_errors.count if script_errors != null else 0
	fn.call()
	if script_errors != null and script_errors.count > before_errors:
		_record_failure("%d script error(s) during this case (see log above)." % (script_errors.count - before_errors))
	if failed_assertions > before_failures:
		cases_failed += 1
		print("  [FAIL] %s" % case_name)
	else:
		print("  [PASS] %s" % case_name)
	current_case = ""


func _record_failure(detail: String) -> void:
	failed_assertions += 1
	var label: String = "%s::%s" % [suite_name, current_case] if current_case != "" else suite_name
	var msg: String = "%s -> %s" % [label, detail]
	failure_messages.append(msg)
	printerr("    ASSERT FAILED: %s" % msg)


func assert_true(condition: bool, message: String = "") -> void:
	if condition:
		passed_assertions += 1
	else:
		_record_failure("Expected true. %s" % message)


func assert_false(condition: bool, message: String = "") -> void:
	if not condition:
		passed_assertions += 1
	else:
		_record_failure("Expected false. %s" % message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual == expected:
		passed_assertions += 1
	else:
		_record_failure("Expected <%s> == <%s>. %s" % [str(actual), str(expected), message])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	if actual != unexpected:
		passed_assertions += 1
	else:
		_record_failure("Expected <%s> != <%s>. %s" % [str(actual), str(unexpected), message])


func assert_gt(actual: float, threshold: float, message: String = "") -> void:
	if actual > threshold:
		passed_assertions += 1
	else:
		_record_failure("Expected %s > %s. %s" % [str(actual), str(threshold), message])


func assert_gte(actual: float, threshold: float, message: String = "") -> void:
	if actual >= threshold:
		passed_assertions += 1
	else:
		_record_failure("Expected %s >= %s. %s" % [str(actual), str(threshold), message])


func assert_lt(actual: float, threshold: float, message: String = "") -> void:
	if actual < threshold:
		passed_assertions += 1
	else:
		_record_failure("Expected %s < %s. %s" % [str(actual), str(threshold), message])


func assert_lte(actual: float, threshold: float, message: String = "") -> void:
	if actual <= threshold:
		passed_assertions += 1
	else:
		_record_failure("Expected %s <= %s. %s" % [str(actual), str(threshold), message])


func assert_not_null(value: Variant, message: String = "") -> void:
	if value != null:
		passed_assertions += 1
	else:
		_record_failure("Expected non-null value. %s" % message)


func assert_null(value: Variant, message: String = "") -> void:
	if value == null:
		passed_assertions += 1
	else:
		_record_failure("Expected null, got <%s>. %s" % [str(value), message])


func assert_empty(collection: Variant, message: String = "") -> void:
	if collection is Array or collection is Dictionary or collection is PackedStringArray or collection is String:
		if collection.is_empty():
			passed_assertions += 1
		else:
			_record_failure("Expected empty collection, got size %d (%s). %s" % [collection.size(), str(collection), message])
	else:
		_record_failure("assert_empty called on unsupported type: %s. %s" % [typeof(collection), message])
