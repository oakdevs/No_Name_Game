extends RefCounted
## Unit tests for ProgressManager per-map persistence, ranking, and validation.

const TEST_FILE_MISSING: String = "user://test_progress_missing.json"
const TEST_FILE_CORRUPT: String = "user://test_progress_corrupt.json"
const TEST_FILE_WRONG_SCHEMA: String = "user://test_progress_wrong_schema.json"
const TEST_FILE_BAD_ROOT: String = "user://test_progress_bad_root.json"
const TEST_FILE_BAD_MAPS: String = "user://test_progress_bad_maps.json"
const TEST_FILE_MERGE: String = "user://test_progress_merge.json"
const TEST_DIR_NESTED: String = "user://test_progress_dir"
const TEST_FILE_NESTED: String = "user://test_progress_dir/nested/progress.json"
const TEST_FILE_NESTED_DEEP: String = "user://test_progress_dir/roundtrip/deep/progress.json"
const TEST_DIR_EXTENDED: String = "user://test_progress_extended"
const TEST_FILE_EXTENDED: String = "user://test_progress_extended/ladders.json"
const TEST_FILE_CUTSCENES: String = "user://test_progress_cutscenes.json"
const TEST_FILE_CUTSCENES_LEGACY: String = "user://test_progress_cutscenes_legacy.json"
const TEST_FILE_CUTSCENES_MALFORMED: String = "user://test_progress_cutscenes_malformed.json"


func run_tests(t: TestContext) -> void:
	_cleanup_test_files()
	t.run_case("missing_and_corrupt_files_reset_empty", func() -> void: _test_missing_and_corrupt_files_reset_empty(t))
	t.run_case("record_result_semantics_and_best_updates", func() -> void: _test_record_result_semantics_and_best_updates(t))
	t.run_case("story_clear_preserves_trial_best_difficulty", func() -> void: _test_story_clear_preserves_trial_best_difficulty(t))
	t.run_case("list_cleared_sorted_reset_serialize_deserialize", func() -> void: _test_list_cleared_sorted_reset_serialize_deserialize(t))
	t.run_case("save_load_roundtrip_merge_and_validation", func() -> void: _test_save_load_roundtrip_merge_and_validation(t))
	t.run_case("save_creates_nested_user_subdirectories", func() -> void: _test_save_creates_nested_user_subdirectories(t))
	t.run_case("compute_rank_thresholds", func() -> void: _test_compute_rank_thresholds(t))
	t.run_case("per_difficulty_ladders_track_independently", func() -> void:
		_test_per_difficulty_ladders_track_independently(t)
	)
	t.run_case("challenge_badges_compute_persist_and_roundtrip", func() -> void:
		_test_challenge_badges_compute_persist_and_roundtrip(t)
	)
	t.run_case("legacy_and_malformed_records_normalize_extended_fields", func() -> void:
		_test_legacy_and_malformed_records_normalize_extended_fields(t)
	)
	t.run_case("seen_cutscenes_mark_dedupe_list_and_reset", func() -> void:
		_test_seen_cutscenes_mark_dedupe_list_and_reset(t)
	)
	t.run_case("seen_cutscenes_disk_roundtrip_and_legacy", func() -> void:
		_test_seen_cutscenes_disk_roundtrip_and_legacy(t)
	)
	_cleanup_test_files()


func _test_missing_and_corrupt_files_reset_empty(t: TestContext) -> void:
	t.assert_eq(ProgressManager.DEFAULT_PROGRESS_PATH, "user://progress.json")
	t.assert_eq(ProgressManager.SCHEMA_VERSION, 1)
	t.assert_eq(ProgressManager.RANK_ORDER, PackedStringArray(["S", "A", "B", "C"]))

	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("demo_skirmish", true, 6, "S", "normal")
	t.assert_true(progress.has_cleared("demo_skirmish"))

	# Missing file resets to empty and returns false.
	t.assert_false(progress.load_from_disk(TEST_FILE_MISSING), "Missing progress file should return false")
	t.assert_empty(progress.maps, "Missing progress file should reset maps to empty")
	t.assert_false(progress.has_cleared("demo_skirmish"))
	t.assert_empty(progress.list_cleared_maps())
	t.assert_empty(progress.get_map_record("demo_skirmish"))

	# Corrupt JSON resets to empty and returns false.
	_write_text(TEST_FILE_CORRUPT, "{not valid json")
	progress.record_result("ember_vale", true, 8, "A", "normal")
	t.assert_false(progress.load_from_disk(TEST_FILE_CORRUPT), "Corrupt progress file should return false")
	t.assert_empty(progress.maps, "Corrupt progress file should reset maps to empty")
	t.assert_false(progress.has_cleared("ember_vale"))

	# Wrong schema version resets to empty and returns false.
	_write_json(TEST_FILE_WRONG_SCHEMA, {
		"schema_version": 99,
		"maps": {
			"demo_skirmish": _valid_record_dict(true, 1, 1, 7, "A", "normal", 7, "A"),
		},
	})
	progress.record_result("desert_canyon", true, 9, "A", "normal")
	t.assert_false(progress.load_from_disk(TEST_FILE_WRONG_SCHEMA), "Wrong schema version should return false")
	t.assert_empty(progress.maps, "Wrong schema version should reset maps to empty")

	# Non-dictionary root resets to empty.
	_write_text(TEST_FILE_BAD_ROOT, "[]")
	progress.record_result("frostspire_pass", true, 5, "S", "trial")
	t.assert_false(progress.load_from_disk(TEST_FILE_BAD_ROOT), "Non-object root should return false")
	t.assert_empty(progress.maps, "Non-object root should reset maps to empty")

	# Wrong maps field type resets to empty.
	_write_json(TEST_FILE_BAD_MAPS, {
		"schema_version": 1,
		"maps": [],
	})
	progress.record_result("glacier_keep", true, 6, "S", "normal")
	t.assert_false(progress.load_from_disk(TEST_FILE_BAD_MAPS), "Non-object maps field should return false")
	t.assert_empty(progress.maps, "Non-object maps field should reset maps to empty")


func _test_record_result_semantics_and_best_updates(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()
	t.assert_false(progress.has_cleared("demo_skirmish"))
	t.assert_empty(progress.get_map_record("demo_skirmish"))

	# Loss records last-played fields only.
	var loss_record: Dictionary = progress.record_result("demo_skirmish", false, 9, "C", "story")
	t.assert_false(bool(loss_record.get("cleared", true)))
	t.assert_eq(int(loss_record.get("clears", -1)), 0)
	t.assert_eq(int(loss_record.get("victories", -1)), 0)
	t.assert_eq(int(loss_record.get("best_turns", -1)), 0)
	t.assert_eq(String(loss_record.get("best_rank", "x")), "")
	t.assert_eq(String(loss_record.get("best_difficulty", "x")), "")
	t.assert_eq(int(loss_record.get("last_played_turns", -1)), 9)
	t.assert_eq(String(loss_record.get("last_rank", "")), "C")
	t.assert_false(progress.has_cleared("demo_skirmish"))

	# First victory sets clear, counters, best fields and difficulty.
	var first_win: Dictionary = progress.record_result("demo_skirmish", true, 8, "B", "normal")
	t.assert_true(bool(first_win.get("cleared", false)))
	t.assert_eq(int(first_win.get("clears", 0)), 1)
	t.assert_eq(int(first_win.get("victories", 0)), 1)
	t.assert_eq(int(first_win.get("best_turns", 0)), 8)
	t.assert_eq(String(first_win.get("best_rank", "")), "B")
	t.assert_eq(String(first_win.get("best_difficulty", "")), "normal")
	t.assert_eq(int(first_win.get("last_played_turns", 0)), 8)
	t.assert_eq(String(first_win.get("last_rank", "")), "B")
	t.assert_true(progress.has_cleared("demo_skirmish"))

	# Returned record is a duplicate: mutating it must not corrupt internal state.
	first_win["clears"] = 999
	t.assert_eq(int(progress.get_map_record("demo_skirmish").get("clears", 0)), 1)

	# Worse turns and worse rank do not downgrade best values.
	var second_win: Dictionary = progress.record_result("demo_skirmish", true, 10, "C", "story")
	t.assert_eq(int(second_win.get("clears", 0)), 2)
	t.assert_eq(int(second_win.get("victories", 0)), 2)
	t.assert_eq(int(second_win.get("best_turns", 0)), 8, "Worse turns must not replace best_turns")
	t.assert_eq(String(second_win.get("best_rank", "")), "B", "Worse rank must not replace best_rank")
	t.assert_eq(String(second_win.get("best_difficulty", "")), "normal", "Lower difficulty tier must not replace best_difficulty")
	t.assert_eq(int(second_win.get("last_played_turns", 0)), 10)
	t.assert_eq(String(second_win.get("last_rank", "")), "C")

	# Better turns and better rank promote best values.
	var third_win: Dictionary = progress.record_result("demo_skirmish", true, 6, "A", "trial")
	t.assert_eq(int(third_win.get("clears", 0)), 3)
	t.assert_eq(int(third_win.get("best_turns", 0)), 6, "Lower turns should promote best_turns")
	t.assert_eq(String(third_win.get("best_rank", "")), "A", "A should promote over B")
	t.assert_eq(String(third_win.get("best_difficulty", "")), "trial")
	t.assert_eq(String(third_win.get("last_rank", "")), "A")

	# S rank promotes over A; equal/worse turn does not; lower difficulty does not downgrade best_difficulty.
	var fourth_win: Dictionary = progress.record_result("demo_skirmish", true, 9, "S", "normal")
	t.assert_eq(int(fourth_win.get("clears", 0)), 4)
	t.assert_eq(int(fourth_win.get("best_turns", 0)), 6)
	t.assert_eq(String(fourth_win.get("best_rank", "")), "S")
	t.assert_eq(String(fourth_win.get("best_difficulty", "")), "trial")
	t.assert_eq(int(fourth_win.get("last_played_turns", 0)), 9)
	t.assert_eq(String(fourth_win.get("last_rank", "")), "S")

	# A loss after victory updates last-played fields but preserves all bests/counters.
	var loss_after: Dictionary = progress.record_result("demo_skirmish", false, 3, "B", "trial")
	t.assert_true(bool(loss_after.get("cleared", false)))
	t.assert_eq(int(loss_after.get("clears", 0)), 4)
	t.assert_eq(int(loss_after.get("victories", 0)), 4)
	t.assert_eq(int(loss_after.get("best_turns", 0)), 6)
	t.assert_eq(String(loss_after.get("best_rank", "")), "S")
	t.assert_eq(String(loss_after.get("best_difficulty", "")), "trial")
	t.assert_eq(int(loss_after.get("last_played_turns", 0)), 3)
	t.assert_eq(String(loss_after.get("last_rank", "")), "B")

	# Invalid inputs are sanitized or ignored without crashing.
	var invalid_empty_id: Dictionary = progress.record_result("   ", true, 5, "S", "normal")
	t.assert_empty(invalid_empty_id, "Empty map_id should not create a record")
	t.assert_eq(progress.maps.size(), 1)
	var sanitized: Dictionary = progress.record_result("odd_map", false, -4, "Z", "impossible")
	t.assert_eq(int(sanitized.get("last_played_turns", -1)), 0, "Negative turns should clamp to 0")
	t.assert_eq(String(sanitized.get("last_rank", "")), "C", "Invalid rank should fall back to C")
	t.assert_eq(String(sanitized.get("best_rank", "x")), "")
	t.assert_false(progress.has_cleared("odd_map"))
	var sanitized_win: Dictionary = progress.record_result("odd_win", true, 5, "z", "NIGHTMARE")
	t.assert_eq(String(sanitized_win.get("best_rank", "")), "C")
	t.assert_eq(String(sanitized_win.get("best_difficulty", "")), "normal")

	# Other maps remain independent.
	progress.record_result("ember_vale", true, 7, "A", "normal")
	t.assert_eq(int(progress.get_map_record("demo_skirmish").get("clears", 0)), 4)
	t.assert_eq(int(progress.get_map_record("ember_vale").get("clears", 0)), 1)


func _test_story_clear_preserves_trial_best_difficulty(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()

	# A Trial clear must not be downgraded by later Normal/Story clears.
	var trial_win: Dictionary = progress.record_result("tier_map", true, 9, "A", "trial")
	t.assert_eq(String(trial_win.get("best_difficulty", "")), "trial")
	var story_after: Dictionary = progress.record_result("tier_map", true, 5, "S", "story")
	t.assert_eq(String(story_after.get("best_difficulty", "")), "trial", "Story clear must not overwrite Trial best_difficulty")
	var normal_after: Dictionary = progress.record_result("tier_map", true, 6, "S", "normal")
	t.assert_eq(String(normal_after.get("best_difficulty", "")), "trial", "Normal clear must not overwrite Trial best_difficulty")
	t.assert_eq(String(normal_after.get("last_rank", "")), "S")

	# Normal then Story keeps Normal; Story first starts at Story and promotes upward.
	progress.record_result("normal_first", true, 7, "A", "normal")
	var normal_story: Dictionary = progress.record_result("normal_first", true, 7, "A", "story")
	t.assert_eq(String(normal_story.get("best_difficulty", "")), "normal")
	var story_first: Dictionary = progress.record_result("story_first", true, 7, "A", "story")
	t.assert_eq(String(story_first.get("best_difficulty", "")), "story")
	var story_trial: Dictionary = progress.record_result("story_first", true, 9, "B", "trial")
	t.assert_eq(String(story_trial.get("best_difficulty", "")), "trial")


func _test_save_creates_nested_user_subdirectories(t: TestContext) -> void:
	_remove_dir_recursive(TEST_DIR_NESTED)
	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("nested_map", true, 4, "S", "story")
	t.assert_true(
		progress.save_to_disk(TEST_FILE_NESTED_DEEP),
		"save_to_disk should create deeply nested user:// directories"
	)
	t.assert_true(FileAccess.file_exists(TEST_FILE_NESTED_DEEP), "Nested progress file should exist")
	var loaded: ProgressManager = ProgressManager.new()
	t.assert_true(loaded.load_from_disk(TEST_FILE_NESTED_DEEP), "Nested progress file should load")
	t.assert_true(loaded.has_cleared("nested_map"))
	t.assert_eq(String(loaded.get_map_record("nested_map").get("best_difficulty", "")), "story")


func _test_list_cleared_sorted_reset_serialize_deserialize(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("zebra_map", true, 8, "B", "normal")
	progress.record_result("loss_only", false, 4, "C", "story")
	progress.record_result("alpha_map", true, 5, "S", "trial")
	progress.record_result("middle_map", true, 10, "A", "normal")

	t.assert_eq(progress.list_cleared_maps(), PackedStringArray(["alpha_map", "middle_map", "zebra_map"]))
	t.assert_false(progress.has_cleared("loss_only"))

	var serialized: Dictionary = progress.serialize()
	t.assert_eq(int(serialized.get("schema_version", 0)), 1)
	t.assert_true(serialized.get("maps", null) is Dictionary)
	# Mutating serialized copy should not alter internal state.
	(serialized["maps"] as Dictionary).clear()
	t.assert_true(progress.has_cleared("alpha_map"), "serialize should return a deep copy")

	var roundtrip_data: Dictionary = progress.serialize()
	var restored: ProgressManager = ProgressManager.new()
	restored.deserialize(roundtrip_data)
	t.assert_eq(restored.list_cleared_maps(), PackedStringArray(["alpha_map", "middle_map", "zebra_map"]))
	t.assert_eq(int(restored.get_map_record("alpha_map").get("clears", 0)), 1)
	t.assert_eq(int(restored.get_map_record("alpha_map").get("best_turns", 0)), 5)
	t.assert_eq(String(restored.get_map_record("alpha_map").get("best_difficulty", "")), "trial")
	t.assert_false(restored.has_cleared("loss_only"))
	t.assert_eq(String(restored.get_map_record("loss_only").get("last_rank", "")), "C")

	# Deserialize with wrong schema clears current state safely.
	restored.deserialize({ "schema_version": 2, "maps": { "alpha_map": { "cleared": true } } })
	t.assert_empty(restored.maps, "Invalid schema deserialize should clear records")
	restored.deserialize({ "schema_version": 1, "maps": { "alpha_map": { "cleared": true, "clears": 2, "victories": 2 } } })
	t.assert_true(restored.has_cleared("alpha_map"))

	restored.reset()
	t.assert_empty(restored.maps)
	t.assert_empty(restored.list_cleared_maps())
	t.assert_false(restored.has_cleared("alpha_map"))
	t.assert_empty(restored.get_map_record("alpha_map"))


func _test_save_load_roundtrip_merge_and_validation(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("alpha_map", true, 5, "S", "trial")
	progress.record_result("beta_map", false, 11, "C", "story")
	progress.record_result("alpha_map", true, 9, "B", "normal")

	t.assert_true(progress.save_to_disk(TEST_FILE_NESTED), "save_to_disk should create parent dirs and succeed")
	t.assert_true(FileAccess.file_exists(TEST_FILE_NESTED), "Saved progress file should exist")

	var raw_text: String = FileAccess.get_file_as_string(TEST_FILE_NESTED)
	t.assert_true(raw_text.contains("\n"), "Progress JSON should be pretty-printed")
	var parsed_json: JSON = JSON.new()
	t.assert_eq(parsed_json.parse(raw_text), OK, "Saved progress should be valid JSON")
	if parsed_json.data is Dictionary:
		var root: Dictionary = parsed_json.data as Dictionary
		t.assert_eq(int(root.get("schema_version", 0)), 1)
		t.assert_true(root.get("maps", null) is Dictionary)

	var loaded: ProgressManager = ProgressManager.new()
	t.assert_true(loaded.load_from_disk(TEST_FILE_NESTED), "load_from_disk should succeed")
	t.assert_true(loaded.has_cleared("alpha_map"))
	t.assert_false(loaded.has_cleared("beta_map"))
	t.assert_eq(loaded.list_cleared_maps(), PackedStringArray(["alpha_map"]))
	var alpha_record: Dictionary = loaded.get_map_record("alpha_map")
	t.assert_eq(int(alpha_record.get("clears", 0)), 2)
	t.assert_eq(int(alpha_record.get("victories", 0)), 2)
	t.assert_eq(int(alpha_record.get("best_turns", 0)), 5)
	t.assert_eq(String(alpha_record.get("best_rank", "")), "S")
	t.assert_eq(String(alpha_record.get("best_difficulty", "")), "trial")
	t.assert_eq(int(alpha_record.get("last_played_turns", 0)), 9)
	t.assert_eq(String(alpha_record.get("last_rank", "")), "B")
	var beta_record: Dictionary = loaded.get_map_record("beta_map")
	t.assert_eq(int(beta_record.get("last_played_turns", 0)), 11)
	t.assert_eq(String(beta_record.get("last_rank", "")), "C")

	# load_from_disk merges valid map records and skips malformed entries.
	_write_json(TEST_FILE_MERGE, {
		"schema_version": 1,
		"maps": {
			"gamma_map": _valid_record_dict(true, 1, 1, 7, "A", "normal", 7, "A"),
			"broken_entry": "not an object",
			"empty_entry": {},
			"empty_id_placeholder": {},
		},
	})
	var merge_progress: ProgressManager = ProgressManager.new()
	merge_progress.record_result("local_map", true, 4, "S", "story")
	t.assert_true(merge_progress.load_from_disk(TEST_FILE_MERGE), "Valid file should load and merge")
	t.assert_true(merge_progress.has_cleared("local_map"), "Existing in-memory record should be preserved on merge")
	t.assert_true(merge_progress.has_cleared("gamma_map"), "Valid file record should be merged")
	t.assert_false(merge_progress.has_cleared("broken_entry"))
	t.assert_false(merge_progress.has_cleared("empty_entry"))
	t.assert_empty(merge_progress.get_map_record("broken_entry"))

	# Malformed record fields are normalized safely.
	_write_json(TEST_FILE_MERGE, {
		"schema_version": 1,
		"maps": {
			"weird_map": {
				"cleared": "true",
				"clears": 2.0,
				"victories": -1,
				"best_turns": -5,
				"best_rank": "a",
				"best_difficulty": "TRIAL",
				"last_played_turns": 4.0,
				"last_rank": "unknown",
			},
		},
	})
	var weird_loaded: ProgressManager = ProgressManager.new()
	t.assert_true(weird_loaded.load_from_disk(TEST_FILE_MERGE))
	var weird: Dictionary = weird_loaded.get_map_record("weird_map")
	t.assert_true(bool(weird.get("cleared", false)))
	t.assert_eq(int(weird.get("clears", 0)), 2)
	t.assert_eq(int(weird.get("victories", 0)), 0, "Negative victories should clamp to 0")
	t.assert_eq(int(weird.get("best_turns", -1)), 0)
	t.assert_eq(String(weird.get("best_rank", "")), "A", "Rank should normalize uppercase")
	t.assert_eq(String(weird.get("best_difficulty", "")), "trial")
	t.assert_eq(int(weird.get("last_played_turns", 0)), 4)
	t.assert_eq(String(weird.get("last_rank", "x")), "", "Invalid loaded rank normalizes to empty")

	# Empty path save/load fail safely.
	t.assert_false(loaded.save_to_disk("   "), "Empty save path should fail")
	t.assert_false(loaded.load_from_disk(""), "Empty load path should fail")


func _test_compute_rank_thresholds(t: TestContext) -> void:
	t.assert_eq(ProgressManager.compute_rank(7, 0), "S", "0 deaths and <=7 turns is S")
	t.assert_eq(ProgressManager.compute_rank(5, 0), "S")
	t.assert_eq(ProgressManager.compute_rank(8, 0), "A", "0 deaths above S threshold is A")
	t.assert_eq(ProgressManager.compute_rank(25, 0), "A", "0 deaths always at least A")
	t.assert_eq(ProgressManager.compute_rank(3, 1), "A", "<=10 turns at least A")
	t.assert_eq(ProgressManager.compute_rank(10, 2), "A", "10 turns is A even with deaths")
	t.assert_eq(ProgressManager.compute_rank(11, 1), "B", "1 death is at least B")
	t.assert_eq(ProgressManager.compute_rank(11, 2), "B", "<=15 turns is B")
	t.assert_eq(ProgressManager.compute_rank(15, 5), "B", "15 turns is B")
	t.assert_eq(ProgressManager.compute_rank(16, 1), "B", "1 death is B even past 15 turns")
	t.assert_eq(ProgressManager.compute_rank(16, 2), "C", ">15 turns and >1 death is C")
	t.assert_eq(ProgressManager.compute_rank(30, 3), "C")


func _test_per_difficulty_ladders_track_independently(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()

	var first_record: Dictionary = progress.record_result("ladder_map", true, 8, "B", "story")
	var by_diff: Dictionary = first_record.get("by_difficulty", {}) as Dictionary
	t.assert_true(first_record.get("by_difficulty", null) is Dictionary)
	t.assert_eq(by_diff.size(), 3, "by_difficulty should track story, normal, trial")
	t.assert_true(by_diff.has("story"))
	t.assert_true(by_diff.has("normal"))
	t.assert_true(by_diff.has("trial"))
	t.assert_true(first_record.get("badges", null) is Array)

	var story_rec: Dictionary = progress.get_difficulty_record("ladder_map", "story")
	t.assert_true(bool(story_rec.get("cleared", false)))
	t.assert_eq(int(story_rec.get("clears", 0)), 1)
	t.assert_eq(int(story_rec.get("best_turns", 0)), 8)
	t.assert_eq(String(story_rec.get("best_rank", "")), "B")
	var normal_rec: Dictionary = progress.get_difficulty_record("ladder_map", "normal")
	t.assert_false(bool(normal_rec.get("cleared", true)))
	t.assert_eq(int(normal_rec.get("clears", -1)), 0)
	t.assert_eq(int(normal_rec.get("best_turns", -1)), 0)
	t.assert_eq(String(normal_rec.get("best_rank", "x")), "")
	var trial_rec: Dictionary = progress.get_difficulty_record("ladder_map", "trial")
	t.assert_false(bool(trial_rec.get("cleared", true)))

	# Other difficulties update only their own ladder.
	progress.record_result("ladder_map", true, 7, "S", "normal")
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "story").get("clears", 0)), 1)
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "story").get("best_turns", 0)), 8)
	t.assert_eq(String(progress.get_difficulty_record("ladder_map", "story").get("best_rank", "")), "B")
	var normal_after: Dictionary = progress.get_difficulty_record("ladder_map", "normal")
	t.assert_true(bool(normal_after.get("cleared", false)))
	t.assert_eq(int(normal_after.get("clears", 0)), 1)
	t.assert_eq(int(normal_after.get("best_turns", 0)), 7)
	t.assert_eq(String(normal_after.get("best_rank", "")), "S")

	# Improving a single difficulty updates best turns/rank there only.
	progress.record_result("ladder_map", true, 5, "A", "story")
	var story_improved: Dictionary = progress.get_difficulty_record("ladder_map", "story")
	t.assert_eq(int(story_improved.get("clears", 0)), 2)
	t.assert_eq(int(story_improved.get("best_turns", 0)), 5)
	t.assert_eq(String(story_improved.get("best_rank", "")), "A")

	# Worse result increments clears but keeps best values.
	progress.record_result("ladder_map", true, 9, "C", "story")
	var story_worse: Dictionary = progress.get_difficulty_record("ladder_map", "story")
	t.assert_eq(int(story_worse.get("clears", 0)), 3)
	t.assert_eq(int(story_worse.get("best_turns", 0)), 5)
	t.assert_eq(String(story_worse.get("best_rank", "")), "A")

	# Trial clear is isolated and losses do not mutate the ladder.
	progress.record_result("ladder_map", true, 10, "A", "trial")
	var trial_after: Dictionary = progress.get_difficulty_record("ladder_map", "trial")
	t.assert_true(bool(trial_after.get("cleared", false)))
	t.assert_eq(int(trial_after.get("clears", 0)), 1)
	t.assert_eq(int(trial_after.get("best_turns", 0)), 10)
	t.assert_eq(String(trial_after.get("best_rank", "")), "A")
	progress.record_result("ladder_map", false, 2, "S", "trial")
	var trial_loss: Dictionary = progress.get_difficulty_record("ladder_map", "trial")
	t.assert_eq(int(trial_loss.get("clears", 0)), 1)
	t.assert_eq(int(trial_loss.get("best_turns", 0)), 10)
	t.assert_eq(String(trial_loss.get("best_rank", "")), "A")

	# Case-insensitive valid difficulties and invalid difficulty fallback to normal.
	progress.record_result("ladder_map", true, 6, "S", "TRIAL")
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "trial").get("clears", 0)), 2)
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "trial").get("best_turns", 0)), 6)
	t.assert_eq(String(progress.get_difficulty_record("ladder_map", "trial").get("best_rank", "")), "S")
	progress.record_result("ladder_map", true, 4, "S", "impossible")
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "normal").get("clears", 0)), 2)
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "normal").get("best_turns", 0)), 4)
	t.assert_eq(String(progress.get_difficulty_record("ladder_map", "normal").get("best_rank", "")), "S")

	# Missing map ids return empty records.
	t.assert_empty(progress.get_difficulty_record("missing_map", "story"))
	t.assert_empty(progress.get_difficulty_record("   ", "normal"))

	# Returned difficulty records are deep copies.
	var copy_rec: Dictionary = progress.get_difficulty_record("ladder_map", "normal")
	copy_rec["clears"] = 999
	t.assert_eq(int(progress.get_difficulty_record("ladder_map", "normal").get("clears", 0)), 2)

	# Serialize/deserialize preserves per-difficulty ladders.
	var restored: ProgressManager = ProgressManager.new()
	restored.deserialize(progress.serialize())
	t.assert_eq(int(restored.get_difficulty_record("ladder_map", "story").get("clears", 0)), 3)
	t.assert_eq(int(restored.get_difficulty_record("ladder_map", "normal").get("clears", 0)), 2)
	t.assert_eq(int(restored.get_difficulty_record("ladder_map", "trial").get("clears", 0)), 2)
	t.assert_eq(int(restored.get_difficulty_record("ladder_map", "trial").get("best_turns", 0)), 6)


func _test_challenge_badges_compute_persist_and_roundtrip(t: TestContext) -> void:
	var loss_badges: Array[String] = ProgressManager.compute_challenge_badges(
		false, 5, 0, false, "trial"
	)
	t.assert_empty(loss_badges, "Defeats never award challenge badges")

	var none_badges: Array[String] = ProgressManager.compute_challenge_badges(
		true, 12, 1, true, "normal"
	)
	t.assert_empty(none_badges)

	var standard_badges: Array[String] = ProgressManager.compute_challenge_badges(
		true, 7, 0, false, "normal"
	)
	t.assert_eq(standard_badges.size(), 3)
	t.assert_true(standard_badges.has("no_rollback"))
	t.assert_true(standard_badges.has("no_casualties"))
	t.assert_true(standard_badges.has("speed_clear"))
	t.assert_false(standard_badges.has("trial_clear"))
	t.assert_eq(String(standard_badges[0]), "no_rollback")
	t.assert_eq(String(standard_badges[1]), "no_casualties")
	t.assert_eq(String(standard_badges[2]), "speed_clear")

	var trial_badges: Array[String] = ProgressManager.compute_challenge_badges(
		true, 8, 2, false, "trial"
	)
	t.assert_eq(trial_badges.size(), 2)
	t.assert_true(trial_badges.has("no_rollback"))
	t.assert_true(trial_badges.has("trial_clear"))
	t.assert_false(trial_badges.has("speed_clear"), "8 turns exceeds speed_clear threshold")
	t.assert_false(trial_badges.has("no_casualties"))

	var all_badges: Array[String] = ProgressManager.compute_challenge_badges(
		true, 6, 0, false, "TRIAL"
	)
	t.assert_eq(all_badges.size(), 4)
	t.assert_true(all_badges.has("no_rollback"))
	t.assert_true(all_badges.has("no_casualties"))
	t.assert_true(all_badges.has("speed_clear"))
	t.assert_true(all_badges.has("trial_clear"))

	# Persist badges sorted and unique across victories; losses do not award.
	var progress: ProgressManager = ProgressManager.new()
	t.assert_empty(progress.get_map_badges("badge_map"))
	t.assert_empty(progress.get_map_badges("   "))
	var win_record: Dictionary = progress.record_result(
		"badge_map", true, 6, "S", "trial", all_badges
	)
	t.assert_true(win_record.get("badges", null) is Array)
	var stored: Array[String] = progress.get_map_badges("badge_map")
	t.assert_eq(stored.size(), 4)
	t.assert_eq(String(stored[0]), "no_casualties")
	t.assert_eq(String(stored[1]), "no_rollback")
	t.assert_eq(String(stored[2]), "speed_clear")
	t.assert_eq(String(stored[3]), "trial_clear")

	var extra_badges: Array[String] = ["trial_clear", "", "custom_badge", "custom_badge"]
	progress.record_result("badge_map", true, 12, "B", "story", extra_badges)
	var merged: Array[String] = progress.get_map_badges("badge_map")
	t.assert_eq(merged.size(), 5, "Badges should be a sorted unique union")
	t.assert_eq(String(merged[0]), "custom_badge")
	t.assert_eq(String(merged[4]), "trial_clear")
	var unique_count: Dictionary = {}
	for badge: String in merged:
		unique_count[badge] = int(unique_count.get(badge, 0)) + 1
	t.assert_eq(unique_count.size(), 5)
	t.assert_false(merged.has(""), "Empty badge strings should be filtered")

	# Mutating the returned badge array must not corrupt internal state.
	merged.clear()
	t.assert_eq(progress.get_map_badges("badge_map").size(), 5)

	# Losses never add badges and preserve previously earned ones.
	progress.record_result("badge_map", false, 4, "S", "trial", all_badges)
	t.assert_eq(progress.get_map_badges("badge_map").size(), 5)

	var loss_only: ProgressManager = ProgressManager.new()
	loss_only.record_result("loss_only_map", false, 4, "C", "normal", ["no_rollback"])
	t.assert_false(loss_only.has_cleared("loss_only_map"))
	t.assert_empty(loss_only.get_map_badges("loss_only_map"))

	# Lost victory then loss with new badges keeps only victory badges.
	loss_only.record_result("later_win", true, 9, "A", "normal", ["no_casualties"])
	loss_only.record_result("later_win", false, 3, "S", "trial", ["trial_clear"])
	var later_badges: Array[String] = loss_only.get_map_badges("later_win")
	t.assert_eq(later_badges.size(), 1)
	t.assert_eq(String(later_badges[0]), "no_casualties")

	# Save/load roundtrip persists both ladders and badges.
	progress.record_result("ladder_badge_map", true, 7, "S", "story", ["no_casualties"])
	progress.record_result("ladder_badge_map", true, 8, "A", "trial", ["trial_clear"])
	t.assert_true(progress.save_to_disk(TEST_FILE_EXTENDED), "Extended progress save should succeed")
	var loaded: ProgressManager = ProgressManager.new()
	t.assert_true(loaded.load_from_disk(TEST_FILE_EXTENDED), "Extended progress load should succeed")
	t.assert_eq(loaded.get_map_badges("badge_map").size(), 5)
	t.assert_eq(loaded.get_map_badges("ladder_badge_map").size(), 2)
	t.assert_eq(
		String(loaded.get_difficulty_record("ladder_badge_map", "trial").get("best_rank", "")),
		"A"
	)
	t.assert_eq(
		int(loaded.get_difficulty_record("ladder_badge_map", "trial").get("best_turns", 0)),
		8
	)
	t.assert_eq(
		int(loaded.get_difficulty_record("ladder_badge_map", "story").get("best_turns", 0)),
		7
	)


func _test_legacy_and_malformed_records_normalize_extended_fields(t: TestContext) -> void:
	# Legacy schema records without by_difficulty/badges still load cleanly and
	# migrate their legacy best result into the matching difficulty ladder.
	var progress: ProgressManager = ProgressManager.new()
	progress.deserialize({
		"schema_version": 1,
		"maps": {
			"legacy_map": _valid_record_dict(true, 3, 3, 6, "A", "trial", 9, "B"),
		},
	})
	t.assert_true(progress.has_cleared("legacy_map"))
	var legacy_trial: Dictionary = progress.get_difficulty_record("legacy_map", "trial")
	t.assert_true(bool(legacy_trial.get("cleared", false)))
	t.assert_eq(int(legacy_trial.get("clears", 0)), 3)
	t.assert_eq(int(legacy_trial.get("best_turns", 0)), 6)
	t.assert_eq(String(legacy_trial.get("best_rank", "")), "A")
	t.assert_false(bool(progress.get_difficulty_record("legacy_map", "normal").get("cleared", true)))
	t.assert_empty(progress.get_map_badges("legacy_map"))
	var legacy_record: Dictionary = progress.get_map_record("legacy_map")
	t.assert_true(legacy_record.get("by_difficulty", null) is Dictionary)
	t.assert_true(legacy_record.get("badges", null) is Array)

	# Malformed by_difficulty/badges fields normalize safely.
	progress.deserialize({
		"schema_version": 1,
		"maps": {
			"weird_map": {
				"cleared": true,
				"clears": 1,
				"victories": 1,
				"best_turns": 5,
				"best_rank": "S",
				"best_difficulty": "normal",
				"last_played_turns": 5,
				"last_rank": "S",
				"by_difficulty": {
					"story": {
						"cleared": "true",
						"clears": 2.0,
						"best_turns": 7.0,
						"best_rank": "b",
					},
					"normal": "not an object",
					"trial": {},
				},
				"badges": ["no_rollback", "", "no_rollback", "speed_clear", 7],
			},
		},
	})
	var weird_story: Dictionary = progress.get_difficulty_record("weird_map", "story")
	t.assert_true(bool(weird_story.get("cleared", false)))
	t.assert_eq(int(weird_story.get("clears", 0)), 2)
	t.assert_eq(int(weird_story.get("best_turns", 0)), 7)
	t.assert_eq(String(weird_story.get("best_rank", "")), "B")
	var weird_normal: Dictionary = progress.get_difficulty_record("weird_map", "normal")
	t.assert_false(bool(weird_normal.get("cleared", true)))
	var weird_badges: Array[String] = progress.get_map_badges("weird_map")
	t.assert_eq(weird_badges.size(), 2)
	t.assert_eq(String(weird_badges[0]), "no_rollback")
	t.assert_eq(String(weird_badges[1]), "speed_clear")

	# Malformed record-level by_difficulty/badges types do not crash.
	progress.deserialize({
		"schema_version": 1,
		"maps": {
			"bad_extended": {
				"cleared": true,
				"clears": 1,
				"victories": 1,
				"best_turns": 4,
				"best_rank": "S",
				"best_difficulty": "story",
				"last_played_turns": 4,
				"last_rank": "S",
				"by_difficulty": [],
				"badges": "oops",
			},
		},
	})
	var migrated_story: Dictionary = progress.get_difficulty_record("bad_extended", "story")
	t.assert_true(bool(migrated_story.get("cleared", false)))
	t.assert_eq(int(migrated_story.get("best_turns", 0)), 4)
	t.assert_empty(progress.get_map_badges("bad_extended"))


func _test_seen_cutscenes_mark_dedupe_list_and_reset(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()
	t.assert_false(progress.has_seen_cutscene("intro_a"))
	t.assert_empty(progress.list_seen_cutscenes())

	progress.mark_cutscene_seen(" intro_b ")
	progress.mark_cutscene_seen("intro_a")
	progress.mark_cutscene_seen("")
	progress.mark_cutscene_seen("   ")
	t.assert_true(progress.has_seen_cutscene("intro_b"))
	t.assert_true(progress.has_seen_cutscene(" intro_a "), "Lookup should trim whitespace")
	t.assert_false(progress.has_seen_cutscene(""))
	t.assert_false(progress.has_seen_cutscene("missing_scene"))
	t.assert_eq(progress.list_seen_cutscenes(), PackedStringArray(["intro_a", "intro_b"]))

	# Duplicate marks are ignored and list stays sorted.
	progress.mark_cutscene_seen("intro_a")
	progress.mark_cutscene_seen("intro_b")
	t.assert_eq(progress.list_seen_cutscenes().size(), 2, "Duplicate cutscene keys should be deduplicated")
	t.assert_eq(progress.list_seen_cutscenes(), PackedStringArray(["intro_a", "intro_b"]))

	# list_seen_cutscenes returns a copy.
	var listed: PackedStringArray = progress.list_seen_cutscenes()
	listed.append("mutated_scene")
	t.assert_false(progress.has_seen_cutscene("mutated_scene"), "List copy mutations must not affect internal state")

	# serialize persists seen_cutscenes at top level and deep-copies the array.
	var serialized: Dictionary = progress.serialize()
	t.assert_true(serialized.get("seen_cutscenes", null) is Array)
	var serialized_seen: Array = serialized.get("seen_cutscenes", []) as Array
	t.assert_eq(serialized_seen.size(), 2)
	serialized_seen.clear()
	t.assert_eq(progress.list_seen_cutscenes().size(), 2, "serialize should deep-copy seen_cutscenes")

	# deserialize restores seen cutscenes and invalid schema clears them.
	var restored: ProgressManager = ProgressManager.new()
	restored.deserialize(progress.serialize())
	t.assert_eq(restored.list_seen_cutscenes(), PackedStringArray(["intro_a", "intro_b"]))
	t.assert_true(restored.has_seen_cutscene("intro_b"))
	restored.deserialize({ "schema_version": 99, "maps": {}, "seen_cutscenes": ["stale"] })
	t.assert_empty(restored.list_seen_cutscenes(), "Invalid schema deserialize should clear seen cutscenes")

	# reset clears both maps and seen cutscenes.
	progress.record_result("demo_skirmish", true, 6, "S", "normal")
	progress.reset()
	t.assert_empty(progress.maps)
	t.assert_empty(progress.list_seen_cutscenes())
	t.assert_false(progress.has_seen_cutscene("intro_a"))


func _test_seen_cutscenes_disk_roundtrip_and_legacy(t: TestContext) -> void:
	var progress: ProgressManager = ProgressManager.new()
	progress.record_result("alpha_map", true, 5, "S", "normal")
	progress.mark_cutscene_seen("outro_alpha")
	progress.mark_cutscene_seen("intro_alpha")

	t.assert_true(progress.save_to_disk(TEST_FILE_CUTSCENES), "Progress with seen cutscenes should save")
	var raw_text: String = FileAccess.get_file_as_string(TEST_FILE_CUTSCENES)
	var parsed_json: JSON = JSON.new()
	t.assert_eq(parsed_json.parse(raw_text), OK)
	if parsed_json.data is Dictionary:
		var root: Dictionary = parsed_json.data as Dictionary
		t.assert_eq(int(root.get("schema_version", 0)), 1)
		t.assert_true(root.get("seen_cutscenes", null) is Array, "Saved JSON should contain seen_cutscenes array")

	var loaded: ProgressManager = ProgressManager.new()
	t.assert_true(loaded.load_from_disk(TEST_FILE_CUTSCENES), "Progress with seen cutscenes should load")
	t.assert_true(loaded.has_cleared("alpha_map"))
	t.assert_true(loaded.has_seen_cutscene("intro_alpha"))
	t.assert_true(loaded.has_seen_cutscene("outro_alpha"))
	t.assert_eq(loaded.list_seen_cutscenes(), PackedStringArray(["intro_alpha", "outro_alpha"]))

	# Legacy progress file missing seen_cutscenes loads safely with an empty list.
	_write_json(TEST_FILE_CUTSCENES_LEGACY, {
		"schema_version": 1,
		"maps": {
			"legacy_map": _valid_record_dict(true, 1, 1, 6, "A", "normal", 6, "A"),
		},
	})
	var legacy: ProgressManager = ProgressManager.new()
	t.assert_true(legacy.load_from_disk(TEST_FILE_CUTSCENES_LEGACY), "Legacy progress without seen_cutscenes should load")
	t.assert_true(legacy.has_cleared("legacy_map"))
	t.assert_false(legacy.has_seen_cutscene("intro_alpha"))
	t.assert_empty(legacy.list_seen_cutscenes(), "Missing seen_cutscenes should default empty")

	# Malformed seen_cutscenes values are sanitized without crashing.
	_write_json(TEST_FILE_CUTSCENES_MALFORMED, {
		"schema_version": 1,
		"maps": {},
		"seen_cutscenes": ["b", "", 7, "a", "a", " b ", null],
	})
	var malformed: ProgressManager = ProgressManager.new()
	t.assert_true(malformed.load_from_disk(TEST_FILE_CUTSCENES_MALFORMED), "Malformed seen_cutscenes list should load")
	t.assert_eq(malformed.list_seen_cutscenes(), PackedStringArray(["a", "b"]))
	t.assert_true(malformed.has_seen_cutscene("a"))
	t.assert_false(malformed.has_seen_cutscene("7"))

	_write_json(TEST_FILE_CUTSCENES_MALFORMED, {
		"schema_version": 1,
		"maps": {},
		"seen_cutscenes": "not-an-array",
	})
	var malformed_type: ProgressManager = ProgressManager.new()
	t.assert_true(malformed_type.load_from_disk(TEST_FILE_CUTSCENES_MALFORMED), "Non-array seen_cutscenes should load safely")
	t.assert_empty(malformed_type.list_seen_cutscenes())


func _valid_record_dict(
	cleared: bool,
	clears: int,
	victories: int,
	best_turns: int,
	best_rank: String,
	best_difficulty: String,
	last_played_turns: int,
	last_rank: String
) -> Dictionary:
	return {
		"cleared": cleared,
		"clears": clears,
		"victories": victories,
		"best_turns": best_turns,
		"best_rank": best_rank,
		"best_difficulty": best_difficulty,
		"last_played_turns": last_played_turns,
		"last_rank": last_rank,
	}


func _write_json(path: String, data: Variant) -> void:
	_write_text(path, JSON.stringify(data, "  "))


func _write_text(path: String, content: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _cleanup_test_files() -> void:
	for path: String in [
		TEST_FILE_MISSING,
		TEST_FILE_CORRUPT,
		TEST_FILE_WRONG_SCHEMA,
		TEST_FILE_BAD_ROOT,
		TEST_FILE_BAD_MAPS,
		TEST_FILE_MERGE,
		TEST_FILE_CUTSCENES,
		TEST_FILE_CUTSCENES_LEGACY,
		TEST_FILE_CUTSCENES_MALFORMED,
	]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_remove_dir_recursive(TEST_DIR_NESTED)
	_remove_dir_recursive(TEST_DIR_EXTENDED)


func _remove_dir_recursive(dir_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full: String = abs_dir + "/" + entry
			if dir.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
