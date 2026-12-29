extends RefCounted
## Headless unit tests for SaveManager mid-battle Suspend Saves and deterministic Replay logs.

const TEST_ROOT: String = "user://test_saves"
const TEST_SUSPEND_PATH: String = "user://test_saves/nested/suspend_save.json"
const TEST_CORRUPT_PATH: String = "user://test_saves/corrupt_suspend.json"
const TEST_BAD_VER_PATH: String = "user://test_saves/bad_version.json"
const TEST_EMPTY_SNAP_PATH: String = "user://test_saves/empty_snapshot.json"
const TEST_MISSING_PATH: String = "user://test_saves/does_not_exist.json"
const TEST_DELETE_PATH: String = "user://test_saves/to_delete.json"
const TEST_REPLAY_PATH: String = "user://test_saves/replays/skirmish_replay.json"
const TEST_LARGE_SEED_REPLAY_PATH: String = "user://test_saves/replays/large_seed_replay.json"


func run_tests(t: TestContext) -> void:
	_cleanup_dir_recursive(TEST_ROOT)

	t.run_case("suspend_save_roundtrip_and_identical_next_attack", func() -> void:
		_test_suspend_save_roundtrip_and_next_attack(t)
	)
	t.run_case("corrupted_and_missing_saves_fail_cleanly", func() -> void:
		_test_corrupted_and_missing_saves(t)
	)
	t.run_case("delete_suspend_save_removes_file_cleanly", func() -> void:
		_test_delete_suspend_save(t)
	)
	t.run_case("replay_log_reproduces_exact_battle_state_and_rng", func() -> void:
		_test_replay_roundtrip_determinism(t)
	)
	t.run_case("replay_preserves_large_64bit_seed_and_rejects_corrupt", func() -> void:
		_test_replay_large_seed_and_validation(t)
	)
	t.run_case("replay_meta_and_legacy_compatibility", func() -> void:
		_test_replay_meta_and_legacy_compatibility(t)
	)
	t.run_case("replay_path_building_and_listing_sort", func() -> void:
		_test_replay_path_building_and_listing_sort(t)
	)
	t.run_case("delete_replay_removes_file_cleanly", func() -> void:
		_test_delete_replay(t)
	)

	_cleanup_dir_recursive(TEST_ROOT)
	t.assert_false(
		DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(TEST_ROOT)),
		"Temporary user://test_saves directory should be cleaned up"
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	return reg


func _extract_strikes(events: Array[Dictionary]) -> Array[Dictionary]:
	var strikes: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_strike":
			strikes.append(ev)
	return strikes


func _test_suspend_save_roundtrip_and_next_attack(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var orig: BattleState = BattleState.new()
	orig.setup(reg, "demo_skirmish", 4242)

	# Advance battle into a non-trivial mid-battle state (RNG advanced, Turn 2 Player Phase,
	# player_1 already adjacent to enemy_1 and ready to attack again).
	var path: Array[Vector2i] = orig.find_move_path("player_1", Vector2i(9, 7))
	t.assert_true(path.size() >= 2, "Rowan should have a valid path to (9, 7)")
	t.assert_true(bool(orig.execute(BattleCommand.move("player_1", path))["ok"]))
	t.assert_true(bool(orig.execute(BattleCommand.attack("player_1", "enemy_1"))["ok"]))

	# End Player Phase and Enemy Phase so Turn 2 Player Phase starts with player_1 ready to strike enemy_1
	t.assert_true(bool(orig.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(orig.get_current_faction(), "enemy")
	t.assert_true(bool(orig.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(orig.get_current_faction(), "player")
	t.assert_eq(orig.get_turn_number(), 2)

	var enemy_1: UnitInstance = orig.get_unit("enemy_1")
	t.assert_not_null(enemy_1)
	t.assert_true(enemy_1.alive, "enemy_1 should still be alive for the post-restore attack check")

	var meta: Dictionary = {
		"map_id": orig.map_id,
		"map_name": "Border Crossing",
		"turn": orig.get_turn_number(),
		"faction": orig.get_current_faction(),
	}

	t.assert_false(SaveManager.has_suspend_save(TEST_SUSPEND_PATH), "Suspend save should not exist before write")
	var save_err: Error = SaveManager.save_suspend(orig.serialize_snapshot(), meta, TEST_SUSPEND_PATH)
	t.assert_eq(save_err, OK, "save_suspend should succeed and auto-create nested directories")
	t.assert_true(SaveManager.has_suspend_save(TEST_SUSPEND_PATH), "has_suspend_save should return true after save")

	# Peek metadata without restoring full state
	var peek: Dictionary = SaveManager.peek_suspend_meta(TEST_SUSPEND_PATH)
	t.assert_true(bool(peek.get("ok", false)), "peek_suspend_meta should succeed")
	t.assert_gt(float(int(peek.get("saved_at_unix", 0))), 0.0, "saved_at_unix should be a positive timestamp")
	var peek_meta: Dictionary = peek.get("meta", {}) as Dictionary
	t.assert_eq(String(peek_meta.get("map_name", "")), "Border Crossing")
	t.assert_eq(int(peek_meta.get("turn", 0)), 2)
	t.assert_eq(String(peek_meta.get("faction", "")), "player")

	# Load suspend save into a brand-new BattleState
	var loaded: Dictionary = SaveManager.load_suspend(TEST_SUSPEND_PATH)
	t.assert_true(bool(loaded.get("ok", false)), "load_suspend should succeed")
	t.assert_eq(String(loaded.get("error", "")), "")
	var loaded_meta: Dictionary = loaded.get("meta", {}) as Dictionary
	t.assert_eq(String(loaded_meta.get("map_name", "")), "Border Crossing")

	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(loaded["snapshot"] as Dictionary)

	t.assert_eq(restored.map_id, orig.map_id)
	t.assert_eq(restored.get_turn_number(), orig.get_turn_number())
	t.assert_eq(restored.get_current_faction(), orig.get_current_faction())
	t.assert_eq(restored.rng.serialize(), orig.rng.serialize(), "Restored RNG seed and internal state must match")
	t.assert_eq(restored.command_log.size(), orig.command_log.size())

	# Execute the exact same next attack on both original and restored BattleState
	var orig_atk: Dictionary = orig.execute(BattleCommand.attack("player_1", "enemy_1"))
	var rest_atk: Dictionary = restored.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_true(bool(orig_atk["ok"]), "Original post-save attack should succeed")
	t.assert_true(bool(rest_atk["ok"]), "Restored post-load attack should succeed")

	var orig_strikes: Array[Dictionary] = _extract_strikes(orig_atk["events"] as Array[Dictionary])
	var rest_strikes: Array[Dictionary] = _extract_strikes(rest_atk["events"] as Array[Dictionary])
	t.assert_gt(float(orig_strikes.size()), 0.0, "Attack should emit combat strikes")
	t.assert_eq(rest_strikes.size(), orig_strikes.size(), "Strike count must match identically")

	for i: int in range(orig_strikes.size()):
		t.assert_eq(int(rest_strikes[i]["hit_roll"]), int(orig_strikes[i]["hit_roll"]), "Hit roll must match bit-for-bit")
		t.assert_eq(int(rest_strikes[i]["crit_roll"]), int(orig_strikes[i]["crit_roll"]), "Crit roll must match bit-for-bit")
		t.assert_eq(int(rest_strikes[i]["damage"]), int(orig_strikes[i]["damage"]), "Damage must match identically")
		t.assert_eq(bool(rest_strikes[i]["hit"]), bool(orig_strikes[i]["hit"]), "Hit outcome must match")
		t.assert_eq(bool(rest_strikes[i]["crit"]), bool(orig_strikes[i]["crit"]), "Crit outcome must match")
		t.assert_eq(
			int(rest_strikes[i]["target_hp_after"]),
			int(orig_strikes[i]["target_hp_after"]),
			"Target HP after strike must match"
		)

	t.assert_eq(restored.get_unit("player_1").hp, orig.get_unit("player_1").hp, "Attacker HP must match")
	t.assert_eq(restored.get_unit("enemy_1").hp, orig.get_unit("enemy_1").hp, "Defender HP must match")
	t.assert_eq(restored.rng.serialize(), orig.rng.serialize(), "Post-attack RNG state must remain identical")


func _test_corrupted_and_missing_saves(t: TestContext) -> void:
	# 1. Missing suspend save
	t.assert_false(SaveManager.has_suspend_save(TEST_MISSING_PATH))
	var missing_peek: Dictionary = SaveManager.peek_suspend_meta(TEST_MISSING_PATH)
	t.assert_false(bool(missing_peek.get("ok", true)), "Missing file peek must return ok=false")
	var missing_load: Dictionary = SaveManager.load_suspend(TEST_MISSING_PATH)
	t.assert_false(bool(missing_load.get("ok", true)), "Missing file load must return ok=false")
	t.assert_ne(String(missing_load.get("error", "")), "", "Missing file load must provide error message")

	# 2. Corrupted JSON syntax
	_write_raw_text(TEST_CORRUPT_PATH, "{ this is not valid JSON [!!")
	var corrupt_peek: Dictionary = SaveManager.peek_suspend_meta(TEST_CORRUPT_PATH)
	t.assert_false(bool(corrupt_peek.get("ok", true)), "Corrupted JSON peek must return ok=false")
	var corrupt_load: Dictionary = SaveManager.load_suspend(TEST_CORRUPT_PATH)
	t.assert_false(bool(corrupt_load.get("ok", true)), "Corrupted JSON load must return ok=false")
	t.assert_ne(String(corrupt_load.get("error", "")), "")

	# 3. Unsupported schema_version
	_write_raw_text(TEST_BAD_VER_PATH, JSON.stringify({
		"schema_version": 999,
		"saved_at_unix": 1700000000,
		"meta": { "map_name": "Future Map" },
		"snapshot": { "map_id": "demo_skirmish" },
	}))
	var ver_peek: Dictionary = SaveManager.peek_suspend_meta(TEST_BAD_VER_PATH)
	t.assert_false(bool(ver_peek.get("ok", true)), "Unsupported schema_version peek must return ok=false")
	var ver_load: Dictionary = SaveManager.load_suspend(TEST_BAD_VER_PATH)
	t.assert_false(bool(ver_load.get("ok", true)), "Unsupported schema_version load must return ok=false")
	t.assert_ne(String(ver_load.get("error", "")), "")

	# 4. Empty snapshot
	_write_raw_text(TEST_EMPTY_SNAP_PATH, JSON.stringify({
		"schema_version": SaveManager.SCHEMA_VERSION,
		"saved_at_unix": 1700000000,
		"meta": {},
		"snapshot": {},
	}))
	var empty_peek: Dictionary = SaveManager.peek_suspend_meta(TEST_EMPTY_SNAP_PATH)
	t.assert_false(bool(empty_peek.get("ok", true)), "Empty snapshot peek must return ok=false")
	var empty_load: Dictionary = SaveManager.load_suspend(TEST_EMPTY_SNAP_PATH)
	t.assert_false(bool(empty_load.get("ok", true)), "Empty snapshot load must return ok=false")
	t.assert_ne(String(empty_load.get("error", "")), "")

	# 5. Reject saving an empty snapshot
	var err_empty: Error = SaveManager.save_suspend({}, {}, TEST_EMPTY_SNAP_PATH)
	t.assert_eq(err_empty, ERR_INVALID_PARAMETER, "Saving empty snapshot should return ERR_INVALID_PARAMETER")


func _test_delete_suspend_save(t: TestContext) -> void:
	var save_err: Error = SaveManager.save_suspend(
		{ "map_id": "demo_skirmish" },
		{ "turn": 1 },
		TEST_DELETE_PATH
	)
	t.assert_eq(save_err, OK)
	t.assert_true(SaveManager.has_suspend_save(TEST_DELETE_PATH))

	var del_err: Error = SaveManager.delete_suspend_save(TEST_DELETE_PATH)
	t.assert_eq(del_err, OK, "delete_suspend_save should succeed")
	t.assert_false(SaveManager.has_suspend_save(TEST_DELETE_PATH), "File should be removed after delete_suspend_save")

	# Second delete on already-absent file should remain clean/idempotent
	var del_again: Error = SaveManager.delete_suspend_save(TEST_DELETE_PATH)
	t.assert_eq(del_again, OK, "Deleting an already-removed suspend save should return OK")


func _test_replay_roundtrip_determinism(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var seed_val: int = 80802026
	var orig: BattleState = BattleState.new()
	orig.setup(reg, "demo_skirmish", seed_val)

	# Play a full Turn 1 (Player commands + Enemy AI commands) into Turn 2 Player Phase
	t.assert_true(bool(orig.execute(BattleCommand.equip_weapon("player_1", 0))["ok"]))
	var p1_path: Array[Vector2i] = orig.find_move_path("player_1", Vector2i(9, 7))
	t.assert_true(bool(orig.execute(BattleCommand.move("player_1", p1_path))["ok"]))
	t.assert_true(bool(orig.execute(BattleCommand.attack("player_1", "enemy_1"))["ok"]))

	var p2_path: Array[Vector2i] = orig.find_move_path("player_2", Vector2i(6, 13))
	t.assert_true(bool(orig.execute(BattleCommand.move("player_2", p2_path))["ok"]))
	for pu: UnitInstance in orig.get_faction_units("player", true):
		if orig.can_unit_act(pu.unit_id):
			t.assert_true(bool(orig.execute(BattleCommand.wait(pu.unit_id))["ok"]))

	t.assert_eq(orig.get_current_faction(), "enemy", "All player units acted -> Enemy Phase")

	# Execute deterministic AI commands for the enemy phase
	var safety: int = 0
	while orig.get_current_faction() == "enemy" and not orig.battle_over and safety < 20:
		safety += 1
		var next_ai_id: String = ""
		for u: UnitInstance in orig.get_faction_units("enemy", true):
			if orig.can_unit_act(u.unit_id):
				next_ai_id = u.unit_id
				break
		if next_ai_id == "":
			break
		var plan: Array[BattleCommand] = AiController.decide_unit_actions(orig, next_ai_id)
		for cmd: BattleCommand in plan:
			var res: Dictionary = orig.execute(cmd)
			t.assert_true(bool(res["ok"]), "AI command '%s' failed: %s" % [cmd.type, String(res["error"])])
			if orig.battle_over or orig.get_current_faction() != "enemy":
				break

	t.assert_eq(orig.get_turn_number(), 2, "Battle should have reached Turn 2")
	t.assert_gt(float(orig.command_log.size()), 5.0, "Command log should contain player and AI commands")

	# Save replay to disk and load it back
	var save_err: Error = SaveManager.save_replay(orig.map_id, seed_val, orig.command_log, TEST_REPLAY_PATH)
	t.assert_eq(save_err, OK, "save_replay should succeed")

	var loaded: Dictionary = SaveManager.load_replay(TEST_REPLAY_PATH)
	t.assert_true(bool(loaded.get("ok", false)), "load_replay should succeed")
	t.assert_eq(String(loaded.get("error", "")), "")
	t.assert_eq(String(loaded.get("map_id", "")), orig.map_id)
	t.assert_eq(int(loaded.get("rng_seed", 0)), seed_val)

	var replay_cmds: Array[Dictionary] = loaded["commands"] as Array[Dictionary]
	t.assert_eq(replay_cmds.size(), orig.command_log.size(), "Loaded command count must match original log")

	# Replay every command on a fresh BattleState from the saved rng_seed
	var replayed: BattleState = BattleState.new()
	replayed.setup(reg, String(loaded["map_id"]), int(loaded["rng_seed"]))
	for i: int in range(replay_cmds.size()):
		var cmd: BattleCommand = BattleCommand.deserialize(replay_cmds[i])
		var exec_res: Dictionary = replayed.execute(cmd)
		t.assert_true(
			bool(exec_res["ok"]),
			"Replayed command %d (%s) failed: %s" % [i, cmd.type, String(exec_res["error"])]
		)

	# Assert bit-for-bit identical final battle state
	t.assert_eq(replayed.get_turn_number(), orig.get_turn_number(), "Final turn number must match")
	t.assert_eq(replayed.get_current_faction(), orig.get_current_faction(), "Final active faction must match")
	t.assert_eq(replayed.battle_over, orig.battle_over, "Final battle_over flag must match")
	t.assert_eq(replayed.winner_faction, orig.winner_faction, "Final winner_faction must match")
	t.assert_eq(replayed.rng.serialize(), orig.rng.serialize(), "Final BattleRng seed and state must match")

	for uid: String in orig.unit_order:
		var orig_u: UnitInstance = orig.get_unit(uid)
		var rep_u: UnitInstance = replayed.get_unit(uid)
		t.assert_not_null(rep_u, "Replayed state missing unit '%s'" % uid)
		t.assert_eq(rep_u.pos, orig_u.pos, "Unit '%s' position mismatch" % uid)
		t.assert_eq(rep_u.hp, orig_u.hp, "Unit '%s' HP mismatch" % uid)
		t.assert_eq(rep_u.alive, orig_u.alive, "Unit '%s' alive mismatch" % uid)
		t.assert_eq(rep_u.has_acted, orig_u.has_acted, "Unit '%s' has_acted mismatch" % uid)
		t.assert_eq(rep_u.has_moved, orig_u.has_moved, "Unit '%s' has_moved mismatch" % uid)
		t.assert_eq(rep_u.job_xp, orig_u.job_xp, "Unit '%s' job_xp mismatch" % uid)
		var orig_w: ItemInstance = orig_u.get_equipped_weapon()
		var rep_w: ItemInstance = rep_u.get_equipped_weapon()
		if orig_w == null:
			t.assert_null(rep_w, "Unit '%s' should have no equipped weapon" % uid)
		else:
			t.assert_not_null(rep_w, "Unit '%s' should have equipped weapon" % uid)
			t.assert_eq(rep_w.item_id, orig_w.item_id, "Unit '%s' equipped weapon id mismatch" % uid)
			t.assert_eq(rep_w.uses, orig_w.uses, "Unit '%s' equipped weapon uses mismatch" % uid)

	# Confirm subsequent RNG draws continue matching identically
	for _i: int in range(5):
		t.assert_eq(replayed.rng.roll_100(), orig.rng.roll_100())


func _test_replay_large_seed_and_validation(t: TestContext) -> void:
	# Seed larger than 2^53 to verify exact 64-bit integer round-trip through JSON
	var big_seed: int = 9007199254740995
	var empty_cmds: Array[Dictionary] = []
	var err: Error = SaveManager.save_replay("demo_skirmish", big_seed, empty_cmds, TEST_LARGE_SEED_REPLAY_PATH)
	t.assert_eq(err, OK)

	var loaded: Dictionary = SaveManager.load_replay(TEST_LARGE_SEED_REPLAY_PATH)
	t.assert_true(bool(loaded.get("ok", false)))
	t.assert_eq(int(loaded.get("rng_seed", 0)), big_seed, "64-bit rng_seed must round-trip without float precision loss")

	# Missing replay file fails cleanly
	var missing_rep: Dictionary = SaveManager.load_replay(TEST_MISSING_PATH)
	t.assert_false(bool(missing_rep.get("ok", true)))
	t.assert_ne(String(missing_rep.get("error", "")), "")

	# Corrupted replay file fails cleanly
	var bad_rep: Dictionary = SaveManager.load_replay(TEST_CORRUPT_PATH)
	t.assert_false(bool(bad_rep.get("ok", true)))
	t.assert_ne(String(bad_rep.get("error", "")), "")


func _test_replay_meta_and_legacy_compatibility(t: TestContext) -> void:
	var meta_path: String = TEST_ROOT + "/replay_meta.json"
	var commands: Array[Dictionary] = [
		{ "type": "move", "actor_id": "player_1", "payload": { "path": [] } },
		{ "type": "wait", "actor_id": "player_1", "payload": {} },
	]
	var meta: Dictionary = {
		"map_name": "Border Crossing",
		"turn": 3,
		"flags": { "no_rollback": true },
	}
	var save_err: Error = SaveManager.save_replay("demo_skirmish", 999, commands, meta_path, meta)
	t.assert_eq(save_err, OK, "save_replay with meta should succeed")
	meta["turn"] = 99

	var loaded: Dictionary = SaveManager.load_replay(meta_path)
	t.assert_true(bool(loaded.get("ok", false)), "Replay with meta should load")
	t.assert_eq(String(loaded.get("error", "x")), "")
	t.assert_eq(String(loaded.get("map_id", "")), "demo_skirmish")
	t.assert_eq(int(loaded.get("rng_seed", 0)), 999)
	t.assert_eq((loaded.get("commands", []) as Array).size(), 2)
	t.assert_gt(float(int(loaded.get("saved_at_unix", 0))), 0.0, "saved_at_unix should be populated")
	var loaded_meta: Dictionary = loaded.get("meta", {}) as Dictionary
	t.assert_eq(String(loaded_meta.get("map_name", "")), "Border Crossing")
	t.assert_eq(int(loaded_meta.get("turn", 0)), 3)
	t.assert_true(bool((loaded_meta.get("flags", {}) as Dictionary).get("no_rollback", false)))

	# Mutating returned meta does not alias internal copy.
	loaded_meta["turn"] = 42
	t.assert_eq(int((loaded.get("meta", {}) as Dictionary).get("turn", 0)), 42)

	# Backward compatibility: legacy replay without "meta" or "saved_at_unix".
	var legacy_path: String = TEST_ROOT + "/replay_legacy_no_meta.json"
	_write_raw_text(legacy_path, JSON.stringify({
		"schema_version": 1,
		"saved_at_unix": 1700000000,
		"map_id": "ember_vale",
		"rng_seed": 4242,
		"rng_seed_str": "4242",
		"commands": [],
	}))
	var legacy: Dictionary = SaveManager.load_replay(legacy_path)
	t.assert_true(bool(legacy.get("ok", false)), "Legacy replay without meta should load")
	t.assert_eq(String(legacy.get("map_id", "")), "ember_vale")
	t.assert_eq(int(legacy.get("rng_seed", 0)), 4242)
	t.assert_true(legacy.get("meta", null) is Dictionary, "Legacy replay meta should default to {}")
	t.assert_true((legacy.get("meta", {}) as Dictionary).is_empty())
	t.assert_eq(int(legacy.get("saved_at_unix", -1)), 1700000000)

	# Replay file missing saved_at_unix defaults to 0.
	var no_time_path: String = TEST_ROOT + "/replay_legacy_no_time.json"
	_write_raw_text(no_time_path, JSON.stringify({
		"schema_version": 1,
		"map_id": "highland_fortress",
		"rng_seed": 7,
		"rng_seed_str": "7",
		"commands": [],
	}))
	var no_time: Dictionary = SaveManager.load_replay(no_time_path)
	t.assert_true(bool(no_time.get("ok", false)))
	t.assert_eq(int(no_time.get("saved_at_unix", -1)), 0)
	t.assert_true((no_time.get("meta", {}) as Dictionary).is_empty())

	# Non-dictionary meta falls back safely to {}.
	var bad_meta_path: String = TEST_ROOT + "/replay_bad_meta.json"
	_write_raw_text(bad_meta_path, JSON.stringify({
		"schema_version": 1,
		"saved_at_unix": 123,
		"map_id": "demo_skirmish",
		"rng_seed": 1,
		"rng_seed_str": "1",
		"commands": [],
		"meta": "not-an-object",
	}))
	var bad_meta: Dictionary = SaveManager.load_replay(bad_meta_path)
	t.assert_true(bool(bad_meta.get("ok", false)))
	t.assert_true(bad_meta.get("meta", null) is Dictionary)
	t.assert_true((bad_meta.get("meta", {}) as Dictionary).is_empty())

	# Error return includes default meta and saved_at_unix fields.
	var missing: Dictionary = SaveManager.load_replay(TEST_MISSING_PATH)
	t.assert_false(bool(missing.get("ok", true)))
	t.assert_true(missing.get("meta", null) is Dictionary)
	t.assert_true((missing.get("meta", {}) as Dictionary).is_empty())
	t.assert_eq(int(missing.get("saved_at_unix", -1)), 0)


func _test_replay_path_building_and_listing_sort(t: TestContext) -> void:
	t.assert_eq(
		SaveManager.build_replay_path("Demo Skirmish!", 1700000000),
		"user://saves/replays/replay_demoskirmish_1700000000.json",
		"Map id should be lowercased and sanitized with default replay dir"
	)
	t.assert_eq(
		SaveManager.build_replay_path("Ember_Vale-2", 1700000001, "user://test_saves/replay_dir/"),
		"user://test_saves/replay_dir/replay_ember_vale-2_1700000001.json",
		"Allowed characters including _ and - should be preserved and trailing slash trimmed"
	)
	t.assert_eq(
		SaveManager.build_replay_path("!!!", 12),
		"user://saves/replays/replay_battle_12.json",
		"Empty sanitized map id should fall back to battle"
	)
	var auto_path: String = SaveManager.build_replay_path("demo_skirmish")
	t.assert_true(auto_path.begins_with("user://saves/replays/replay_demo_skirmish_"))
	t.assert_true(auto_path.ends_with(".json"))
	t.assert_false(auto_path.contains("_-1.json"), "Negative timestamp should resolve to current unix time")

	var listing_dir: String = TEST_ROOT + "/replay_listing"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(listing_dir))
	_write_raw_text(listing_dir + "/b_two.json", JSON.stringify({
		"schema_version": 1,
		"saved_at_unix": 100,
		"map_id": "map_b",
		"rng_seed": 22,
		"rng_seed_str": "22",
		"commands": [{ "type": "wait" }, { "type": "wait" }],
		"meta": { "label": "B" },
	}))
	_write_raw_text(listing_dir + "/a_one.json", JSON.stringify({
		"schema_version": 1,
		"saved_at_unix": 100,
		"map_id": "map_a",
		"rng_seed": 11,
		"rng_seed_str": "11",
		"commands": [{ "type": "wait" }],
		"meta": { "label": "A" },
	}))
	_write_raw_text(listing_dir + "/c_new.json", JSON.stringify({
		"schema_version": 1,
		"saved_at_unix": 200,
		"map_id": "map_c",
		"rng_seed": 33,
		"rng_seed_str": "33",
		"commands": [],
		"meta": {},
	}))
	_write_raw_text(listing_dir + "/z_corrupt.json", "{broken json [")
	_write_raw_text(listing_dir + "/notes.txt", "not a replay")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(listing_dir + "/subdir.json"))

	var listed: Array[Dictionary] = SaveManager.list_replays(listing_dir)
	t.assert_eq(listed.size(), 3, "Corrupt, non-json, and directory entries should be skipped")
	if listed.size() == 3:
		t.assert_eq(String(listed[0].get("filename", "")), "c_new.json", "Newest saved_at_unix sorts first")
		t.assert_eq(String(listed[1].get("filename", "")), "a_one.json", "Ties sort by filename ascending")
		t.assert_eq(String(listed[2].get("filename", "")), "b_two.json")

		var c_entry: Dictionary = listed[0]
		t.assert_eq(String(c_entry.get("path", "")), listing_dir + "/c_new.json")
		t.assert_eq(String(c_entry.get("map_id", "")), "map_c")
		t.assert_eq(int(c_entry.get("rng_seed", 0)), 33)
		t.assert_eq(int(c_entry.get("command_count", -1)), 0)
		t.assert_eq(int(c_entry.get("saved_at_unix", 0)), 200)
		t.assert_true((c_entry.get("meta", null) is Dictionary))

		var a_entry: Dictionary = listed[1]
		t.assert_eq(String(a_entry.get("map_id", "")), "map_a")
		t.assert_eq(int(a_entry.get("rng_seed", 0)), 11)
		t.assert_eq(int(a_entry.get("command_count", -1)), 1)
		t.assert_eq(int(a_entry.get("saved_at_unix", 0)), 100)
		t.assert_eq(String((a_entry.get("meta", {}) as Dictionary).get("label", "")), "A")

		var b_entry: Dictionary = listed[2]
		t.assert_eq(String(b_entry.get("map_id", "")), "map_b")
		t.assert_eq(int(b_entry.get("rng_seed", 0)), 22)
		t.assert_eq(int(b_entry.get("command_count", -1)), 2)
		t.assert_eq(int(b_entry.get("saved_at_unix", 0)), 100)
		t.assert_eq(String((b_entry.get("meta", {}) as Dictionary).get("label", "")), "B")

		# Returned meta dicts are deep copies.
		(a_entry.get("meta", {}) as Dictionary)["label"] = "MUTATED"
		var listed_again: Array[Dictionary] = SaveManager.list_replays(listing_dir)
		t.assert_eq(
			String(((listed_again[1] as Dictionary).get("meta", {}) as Dictionary).get("label", "")),
			"A",
			"list_replays should deep-copy meta from each replay"
		)

	var missing_list: Array[Dictionary] = SaveManager.list_replays(TEST_ROOT + "/no_such_replays_dir")
	t.assert_empty(missing_list, "list_replays on a missing directory should return empty")


func _test_delete_replay(t: TestContext) -> void:
	var delete_path: String = TEST_ROOT + "/replay_to_delete.json"
	var empty_cmds: Array[Dictionary] = []
	t.assert_eq(SaveManager.save_replay("demo_skirmish", 7, empty_cmds, delete_path, { "turn": 1 }), OK)
	t.assert_true(FileAccess.file_exists(delete_path))

	t.assert_eq(SaveManager.delete_replay("   "), ERR_INVALID_PARAMETER, "Blank replay path should be invalid")
	t.assert_eq(SaveManager.delete_replay(TEST_MISSING_PATH), OK, "Deleting missing replay should return OK")
	t.assert_eq(SaveManager.delete_replay(delete_path), OK, "delete_replay should succeed")
	t.assert_false(FileAccess.file_exists(delete_path), "Replay file should be removed")
	t.assert_eq(SaveManager.delete_replay(delete_path), OK, "Deleting an already-removed replay should remain OK")


func _write_raw_text(path: String, content: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(path.get_base_dir())
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(content)
		file.close()


func _cleanup_dir_recursive(dir_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if entry != "." and entry != "..":
			var child_path: String = abs_dir.path_join(entry)
			if dir.current_is_dir():
				_cleanup_dir_recursive(child_path)
			else:
				DirAccess.remove_absolute(child_path)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
