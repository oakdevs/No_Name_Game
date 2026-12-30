extends RefCounted
## Runs hud_title_skins_probe.gd in a second headless Godot, where the scene tree runs and panels get
## their sizes, and reports each of its cases here.

const PROBE_SCRIPT: String = "res://tests/hud_title_skins_probe.gd"
const CASES: Array[String] = [
	"hud_fits_every_skin_and_window",
	"unit_names_fit_the_unit_card_in_every_skin",
	"terrain_names_fit_the_terrain_card_in_every_skin",
	"title_fits_every_skin_and_window",
	"title_navigation_follows_the_layout",
	"title_keeps_map_and_command_when_the_skin_changes",
	"action_menu_follows_the_layout",
	"two_skin_changes_in_a_frame_keep_the_focus",
	"text_on_the_focus_plate_is_readable",
]


func run_tests(t: TestContext) -> void:
	var output: Array = []
	# --quit-after stops the probe if it fails to load.
	OS.execute(OS.get_executable_path(), [
		"--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "600", "--script", PROBE_SCRIPT,
	], output, true)
	var text: String = "\n".join(output).replace("\r", "")
	t.run_case("probe_runs_without_script_errors", func() -> void:
		t.assert_false(text.contains("SCRIPT ERROR"), "The probe should run cleanly: %s" % text.right(3000))
	)
	for case_name: String in CASES:
		t.run_case(case_name, func() -> void: _report_case(t, text, case_name))


func _report_case(t: TestContext, text: String, case_name: String) -> void:
	for line: String in text.split("\n"):
		var parts: PackedStringArray = line.split("|")
		if parts.size() == 4 and parts[0] == "PROBE" and parts[1] == case_name:
			t.assert_gt(float(parts[3]), 0.0, "The case should check something")
			t.assert_eq(parts[2], "0", "Failed checks in the probe: %s" % text.left(3000))
			return
	t.assert_true(false, "The probe should report this case: %s" % text.right(3000))
