extends RefCounted
## Runs input_probe.gd in a second headless Godot, where simulated input goes the way a player's does,
## and reports each of its cases here. It gets its own user folder, so no real settings are touched.

const PROBE_SCRIPT: String = "res://tests/input_probe.gd"
const USER_DIR_VARIABLES: PackedStringArray = ["APPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME"]


func run_tests(t: TestContext) -> void:
	var lines: PackedStringArray = _run_probe()
	var case_names: Array[String] = []
	for line: String in lines:
		var parts: PackedStringArray = line.split("|", true, 3)
		if parts.size() == 4 and parts[0] == "PROBE" and not case_names.has(parts[1]):
			case_names.append(parts[1])
	t.run_case("probe_ran_to_the_end", func() -> void:
		t.assert_gte(case_names.size(), 12.0, "Every probe case should report")
		for line: String in lines:
			t.assert_false(line.contains("SCRIPT ERROR"), line)
	)
	t.run_case("old_controls_file_gains_keypad_enter", func() -> void:
		var config: InputConfig = InputConfig.new()
		var space: Dictionary = {"type": "key", "code": KEY_SPACE}
		var keypad_enter: Dictionary = {"type": "key", "code": KEY_KP_ENTER}
		config.deserialize({"version": 1, "bindings": {"confirm": [space]}})
		t.assert_eq(config.get_bindings("confirm"), [space, keypad_enter], "Version 1 files get keypad Enter")
		config.deserialize({"version": 2, "bindings": {"confirm": [space]}})
		t.assert_eq(config.get_bindings("confirm"), [space], "A later choice without it is kept")
	)
	t.run_case("interrupted_controls_save_is_recovered", func() -> void:
		var path: String = "user://test_interrupted_controls.json"
		var config: InputConfig = InputConfig.new()
		config.set_primary_binding("confirm", {"type": "key", "code": KEY_J})
		t.assert_eq(config.save_to_file(path), OK, "The first save should succeed")
		t.assert_false(FileAccess.file_exists(path + ".tmp"), "A finished save leaves no temp file")
		DirAccess.rename_absolute(
			ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".tmp")
		)
		var reloaded: InputConfig = InputConfig.new()
		t.assert_eq(reloaded.load_from_file(path), OK, "The temp file should be picked up")
		t.assert_eq(reloaded.get_bindings("confirm"), config.get_bindings("confirm"), "The new key is kept")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	)
	for case_name: String in case_names:
		t.run_case(case_name, _report_case.bind(t, lines, case_name))


func _report_case(t: TestContext, lines: PackedStringArray, case_name: String) -> void:
	var finished: bool = false
	for line: String in lines:
		var parts: PackedStringArray = line.split("|", true, 3)
		if parts.size() < 4 or parts[0] != "PROBE" or parts[1] != case_name:
			continue
		if parts[2] == "done":
			finished = true
		else:
			t.assert_eq(parts[2], "ok", parts[3])
	t.assert_true(finished, "The case should run to its end")


func _run_probe() -> PackedStringArray:
	var user_dir: String = ProjectSettings.globalize_path("user://test_input_probe")
	DirAccess.make_dir_recursive_absolute(user_dir)
	var saved: Dictionary = {}
	for variable: String in USER_DIR_VARIABLES:
		if OS.has_environment(variable):
			saved[variable] = OS.get_environment(variable)
		OS.set_environment(variable, user_dir)
	var output: Array = []
	OS.execute(OS.get_executable_path(), [
		"--headless", "--audio-driver", "Dummy",
		"--path", ProjectSettings.globalize_path("res://"), "--script", PROBE_SCRIPT,
	], output, true)
	for variable: String in USER_DIR_VARIABLES:
		if saved.has(variable):
			OS.set_environment(variable, String(saved[variable]))
		else:
			OS.unset_environment(variable)
	return String(output[0]).replace("\r", "").split("\n") if not output.is_empty() else PackedStringArray()
