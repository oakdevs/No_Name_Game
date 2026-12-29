extends RefCounted
## Headless tests for difficulty presets (enemy stat multipliers), fog of war
## visibility/exploration/attack filtering, and objective target tile queries.

const TEMP_PACK_DIR: String = "user://test_core_difficulty_fog_pack"
const TEMP_SAVE_PATH: String = "user://test_core_fog_suspend.json"
const DIFFICULTY_KEYS: Array[String] = [
	"hp", "str", "mag", "dex", "spd", "lck", "def", "res",
]


func run_tests(t: TestContext) -> void:
	_cleanup_file(TEMP_SAVE_PATH)
	_remove_dir_recursive(TEMP_PACK_DIR)
	_write_temp_pack()

	t.run_case("difficulty_presets_scale_enemy_stats_and_hp", func() -> void:
		_test_difficulty_scaling(t)
	)
	t.run_case("difficulty_unknown_fallback_and_setup_preserves_id", func() -> void:
		_test_difficulty_fallback_and_persistence(t)
	)
	t.run_case("difficulty_forecast_changes_and_player_ally_unchanged", func() -> void:
		_test_difficulty_forecast_and_factions(t)
	)
	t.run_case("difficulty_applies_to_reinforcements", func() -> void:
		_test_difficulty_reinforcements(t)
	)
	t.run_case("difficulty_snapshot_rollback_and_unit_serialization", func() -> void:
		_test_difficulty_snapshot_and_unit_serialization(t)
	)
	t.run_case("fog_disabled_returns_full_grid_and_empty_explored", func() -> void:
		_test_fog_disabled(t)
	)
	t.run_case("fog_enabled_visibility_radius_alliances_and_sorted", func() -> void:
		_test_fog_visibility_and_explored(t)
	)
	t.run_case("fog_filters_hidden_attack_targets_until_revealed", func() -> void:
		_test_fog_attack_targeting(t)
	)
	t.run_case("fog_danger_zone_excludes_hidden_enemies_and_includes_visible", func() -> void:
		_test_fog_danger_zone_culling(t)
	)
	t.run_case("fog_explored_snapshot_rollback_and_save_manager_roundtrip", func() -> void:
		_test_fog_snapshot_and_rollback(t)
	)
	t.run_case("objective_target_tile_seize_and_nonseize", func() -> void:
		_test_objective_target_tile(t)
	)
	t.run_case("fog_dynamic_sight_radius_class_and_elevation", func() -> void:
		_test_dynamic_sight_radius(t)
	)
	t.run_case("fog_torch_reveals_ticks_expires_and_rolls_back", func() -> void:
		_test_fog_torch(t)
	)
	t.run_case("upcoming_reinforcements_sorted_shrinks_and_rolls_back", func() -> void:
		_test_upcoming_reinforcements(t)
	)

	_cleanup_file(TEMP_SAVE_PATH)
	_remove_dir_recursive(TEMP_PACK_DIR)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([TEMP_PACK_DIR])
	t.assert_empty(errors, "Base + temp difficulty/fog pack should load cleanly")
	var ruleset: RulesetDef = reg.get_ruleset()
	t.assert_not_null(ruleset)
	t.assert_eq(ruleset.fog_sight_default, 1, "Temp pack should override fog_sight_default to 1")
	return reg


func _write_temp_pack() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP_PACK_DIR + "/maps")
	_write_json(TEMP_PACK_DIR + "/manifest.json", {
		"id": "test_core_difficulty_fog_pack",
		"name": "Core Difficulty & Fog Test Pack",
		"version": "0.1.0",
		"load_order": 99,
		"dependencies": ["base"],
		"script_hooks": {
			"turn_schedulers": {},
			"combat_presenters": {},
			"ai_profiles": {},
		},
	})
	_write_json(TEMP_PACK_DIR + "/ruleset.json", {
		"fog_sight_default": 1,
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_diff_standard.json", {
		"id": "test_diff_standard",
		"name": "Difficulty Standard Test",
		"width": 6,
		"height": 5,
		"default_terrain": "plains",
		"factions": ["player", "enemy", "ally"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "a_ally", "character_id": "rowan", "faction": "ally", "x": 0, "y": 1 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 1 },
			{ "unit_id": "e_brig_2", "character_id": "archer_1", "faction": "enemy", "x": 4, "y": 3 },
		],
		"objective": { "type": "rout", "label": "Difficulty test" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_diff_reinf.json", {
		"id": "test_diff_reinf",
		"name": "Difficulty Reinforcement Test",
		"width": 6,
		"height": 5,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 4 },
		],
		"objective": { "type": "rout", "label": "Reinforcement difficulty" },
		"reinforcements": [
			{
				"turn": 1,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_brig",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 4,
						"y": 4,
					},
				],
			},
		],
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_fog_ambush.json", {
		"id": "test_fog_ambush",
		"name": "Fog Ambush Test",
		"width": 8,
		"height": 7,
		"default_terrain": "plains",
		"fog_of_war": true,
		"factions": ["player", "ally", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_archer", "character_id": "lyra", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "p_scout", "character_id": "rowan", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "a_ally", "character_id": "rowan", "faction": "ally", "x": 0, "y": 5 },
			{ "unit_id": "e_visible", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 1 },
			{ "unit_id": "e_hidden", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
		],
		"objective": { "type": "rout", "label": "Fog ambush" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_seize_target.json", {
		"id": "test_obj_seize_target",
		"name": "Objective Target Tile Test",
		"width": 6,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		"objective": { "type": "seize", "tile_x": 3, "tile_y": 1, "label": "Seize test" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_fog_sight_dynamic.json", {
		"id": "test_fog_sight_dynamic",
		"name": "Dynamic Fog Sight Test",
		"width": 10,
		"height": 7,
		"default_terrain": "plains",
		"fog_of_war": true,
		"factions": ["player", "enemy"],
		"tiles": [
			{ "x": 3, "y": 2, "terrain": "plains", "elevation": 0.5 },
			{ "x": 4, "y": 2, "terrain": "plains", "elevation": 0.4 },
		],
		"spawns": [
			{ "unit_id": "p_van", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "p_cav", "character_id": "cavalier_1", "faction": "player", "x": 7, "y": 2 },
			{ "unit_id": "p_high", "character_id": "rowan", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "p_low", "character_id": "rowan", "faction": "player", "x": 4, "y": 2 },
			{ "unit_id": "e_far", "character_id": "archer_1", "faction": "enemy", "x": 9, "y": 6 },
		],
		"objective": { "type": "rout", "label": "Dynamic sight" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_reinf_upcoming.json", {
		"id": "test_reinf_upcoming",
		"name": "Upcoming Reinforcements Test",
		"width": 8,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		"objective": { "type": "rout", "label": "Upcoming waves" },
		"reinforcements": [
			{
				"turn": 3,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "rein_t3_a", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 3 },
					{ "unit_id": "rein_t3_b", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 4 },
				],
			},
			{
				"turn": 1,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "rein_t1", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 5 },
				],
			},
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "rein_t2_a", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 4 },
					{ "unit_id": "rein_t2_b", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5 },
				],
			},
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "rein_t2_c", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 3 },
				],
			},
		],
	})


func _new_state(reg: DataRegistry, map_id: String, difficulty: String, seed_val: int) -> BattleState:
	var state: BattleState = BattleState.new()
	state.difficulty_id = difficulty
	state.setup(reg, map_id, seed_val)
	return state


func _test_difficulty_scaling(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var normal: BattleState = _new_state(reg, "test_diff_standard", "normal", 101)
	var story: BattleState = _new_state(reg, "test_diff_standard", "story", 101)
	var trial: BattleState = _new_state(reg, "test_diff_standard", "trial", 101)

	t.assert_eq(normal.difficulty_id, "normal")
	t.assert_eq(story.difficulty_id, "story")
	t.assert_eq(trial.difficulty_id, "trial")

	var n_enemy: UnitInstance = normal.get_unit("e_brig")
	var s_enemy: UnitInstance = story.get_unit("e_brig")
	var t_enemy: UnitInstance = trial.get_unit("e_brig")
	var n_archer: UnitInstance = normal.get_unit("e_brig_2")
	var t_archer: UnitInstance = trial.get_unit("e_brig_2")
	t.assert_not_null(n_enemy)
	t.assert_not_null(s_enemy)
	t.assert_not_null(t_enemy)
	t.assert_not_null(n_archer)
	t.assert_not_null(t_archer)

	t.assert_true(absf(n_enemy.difficulty_stat_mult - 1.0) < 0.0001)
	t.assert_true(absf(s_enemy.difficulty_stat_mult - 0.85) < 0.0001)
	t.assert_true(absf(t_enemy.difficulty_stat_mult - 1.15) < 0.0001)
	t.assert_true(absf(t_archer.difficulty_stat_mult - 1.15) < 0.0001)

	var n_stats: Dictionary = n_enemy.get_effective_stats(reg)
	var s_stats: Dictionary = s_enemy.get_effective_stats(reg)
	var t_stats: Dictionary = t_enemy.get_effective_stats(reg)
	for key: String in DIFFICULTY_KEYS:
		t.assert_eq(
			int(s_stats[key]),
			maxi(0, roundi(float(int(n_stats[key])) * 0.85)),
			"Story scaling must apply roundi to %s" % key
		)
		t.assert_eq(
			int(t_stats[key]),
			maxi(0, roundi(float(int(n_stats[key])) * 1.15)),
			"Trial scaling must apply roundi to %s" % key
		)
	t.assert_eq(int(s_stats["mov"]), int(n_stats["mov"]), "mov must not be scaled by difficulty")
	t.assert_eq(int(t_stats["mov"]), int(n_stats["mov"]), "mov must not be scaled by difficulty")
	t.assert_eq(int(s_stats["con"]), int(n_stats["con"]), "con must not be scaled by difficulty")
	t.assert_eq(int(t_stats["con"]), int(n_stats["con"]), "con must not be scaled by difficulty")

	t.assert_eq(s_enemy.hp, s_enemy.get_max_hp(reg), "Story enemy HP must refill to scaled max")
	t.assert_eq(t_enemy.hp, t_enemy.get_max_hp(reg), "Trial enemy HP must refill to scaled max")
	t.assert_eq(n_enemy.hp, n_enemy.get_max_hp(reg))
	t.assert_eq(s_enemy.get_max_hp(reg), int(s_stats["hp"]))
	t.assert_eq(t_enemy.get_max_hp(reg), int(t_stats["hp"]))
	t.assert_gt(float(t_enemy.get_max_hp(reg)), float(s_enemy.get_max_hp(reg)))


func _test_difficulty_fallback_and_persistence(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var normal: BattleState = _new_state(reg, "test_diff_standard", "normal", 102)
	var unknown: BattleState = _new_state(reg, "test_diff_standard", "bogus_difficulty", 102)
	var n_enemy: UnitInstance = normal.get_unit("e_brig")
	var u_enemy: UnitInstance = unknown.get_unit("e_brig")
	t.assert_eq(unknown.difficulty_id, "normal", "Unknown difficulty ID must fall back to normal")
	t.assert_true(absf(u_enemy.difficulty_stat_mult - 1.0) < 0.0001)
	t.assert_eq(u_enemy.get_effective_stats(reg), n_enemy.get_effective_stats(reg))
	t.assert_eq(u_enemy.hp, n_enemy.hp)

	# setup() must not reset an explicitly set difficulty_id.
	var persistent: BattleState = BattleState.new()
	persistent.difficulty_id = "trial"
	persistent.setup(reg, "test_diff_standard", 103)
	t.assert_eq(persistent.difficulty_id, "trial")
	t.assert_true(absf(persistent.get_unit("e_brig").difficulty_stat_mult - 1.15) < 0.0001)
	persistent.setup(reg, "test_diff_standard", 103)
	t.assert_eq(persistent.difficulty_id, "trial", "setup() must not reset difficulty_id")
	t.assert_true(absf(persistent.get_unit("e_brig").difficulty_stat_mult - 1.15) < 0.0001)


func _test_difficulty_forecast_and_factions(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var normal: BattleState = _new_state(reg, "test_diff_standard", "normal", 104)
	var story: BattleState = _new_state(reg, "test_diff_standard", "story", 104)
	var trial: BattleState = _new_state(reg, "test_diff_standard", "trial", 104)

	for unit_id: String in ["p_hero", "a_ally"]:
		var n_unit: UnitInstance = normal.get_unit(unit_id)
		var s_unit: UnitInstance = story.get_unit(unit_id)
		var t_unit: UnitInstance = trial.get_unit(unit_id)
		t.assert_not_null(n_unit)
		t.assert_not_null(s_unit)
		t.assert_not_null(t_unit)
		t.assert_eq(s_unit.difficulty_stat_mult, 1.0, "Player/ally difficulty mult must remain 1.0")
		t.assert_eq(t_unit.difficulty_stat_mult, 1.0, "Player/ally difficulty mult must remain 1.0")
		t.assert_eq(s_unit.get_effective_stats(reg), n_unit.get_effective_stats(reg))
		t.assert_eq(t_unit.get_effective_stats(reg), n_unit.get_effective_stats(reg))
		t.assert_eq(s_unit.hp, n_unit.hp)
		t.assert_eq(t_unit.hp, n_unit.hp)

	var fc_normal: CombatForecast = normal.get_combat_forecast("p_hero", "e_brig")
	var fc_story: CombatForecast = story.get_combat_forecast("p_hero", "e_brig")
	var fc_trial: CombatForecast = trial.get_combat_forecast("p_hero", "e_brig")
	t.assert_eq(fc_story.defender_hp_before, story.get_unit("e_brig").hp)
	t.assert_eq(fc_trial.defender_hp_before, trial.get_unit("e_brig").hp)
	t.assert_gt(
		float(fc_story.attacker_damage),
		float(fc_trial.attacker_damage),
		"Lower story enemy Def should yield higher attacker damage than trial"
	)
	t.assert_eq(fc_normal.attacker_hit, fc_story.attacker_hit, "Hit should not change from stat scaling alone")


func _test_difficulty_reinforcements(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var normal: BattleState = _new_state(reg, "test_diff_reinf", "normal", 105)
	var story: BattleState = _new_state(reg, "test_diff_reinf", "story", 105)
	var trial: BattleState = _new_state(reg, "test_diff_reinf", "trial", 105)

	for state: BattleState in [normal, story, trial]:
		var res: Dictionary = state.execute(BattleCommand.end_phase())
		t.assert_true(bool(res.get("ok", false)))
		t.assert_eq(state.get_current_faction(), "enemy")

	var n_rein: UnitInstance = normal.get_unit("rein_brig")
	var s_rein: UnitInstance = story.get_unit("rein_brig")
	var t_rein: UnitInstance = trial.get_unit("rein_brig")
	t.assert_not_null(n_rein)
	t.assert_not_null(s_rein)
	t.assert_not_null(t_rein)
	t.assert_true(absf(n_rein.difficulty_stat_mult - 1.0) < 0.0001)
	t.assert_true(absf(s_rein.difficulty_stat_mult - 0.85) < 0.0001)
	t.assert_true(absf(t_rein.difficulty_stat_mult - 1.15) < 0.0001)
	t.assert_eq(s_rein.hp, s_rein.get_max_hp(reg), "Story reinforcement HP must match scaled max HP")
	t.assert_eq(t_rein.hp, t_rein.get_max_hp(reg), "Trial reinforcement HP must match scaled max HP")
	var base_hp: int = int(n_rein.get_effective_stats(reg)["hp"])
	t.assert_eq(s_rein.get_max_hp(reg), maxi(1, roundi(float(base_hp) * 0.85)))
	t.assert_eq(t_rein.get_max_hp(reg), maxi(1, roundi(float(base_hp) * 1.15)))
	t.assert_gt(float(t_rein.get_max_hp(reg)), float(n_rein.get_max_hp(reg)))

	for state2: BattleState in [normal, story, trial]:
		var player: UnitInstance = state2.get_unit("p_hero")
		t.assert_eq(player.difficulty_stat_mult, 1.0, "Player mult must remain 1.0 after reinforcements")
		t.assert_eq(player.hp, 26, "Player HP should be unchanged across difficulties")


func _test_difficulty_snapshot_and_unit_serialization(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_diff_standard", "trial", 106)
	var enemy: UnitInstance = state.get_unit("e_brig")
	var enemy_stats: Dictionary = enemy.get_effective_stats(reg)
	var enemy_hp: int = enemy.hp

	var snap: Dictionary = state.serialize_snapshot()
	t.assert_eq(String(snap.get("difficulty_id", "")), "trial")
	var json_text: String = JSON.stringify(snap)
	var parsed: Variant = JSON.parse_string(json_text)
	t.assert_true(parsed is Dictionary)
	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(parsed as Dictionary)
	t.assert_eq(restored.difficulty_id, "trial")
	var restored_enemy: UnitInstance = restored.get_unit("e_brig")
	t.assert_true(absf(restored_enemy.difficulty_stat_mult - 1.15) < 0.0001)
	t.assert_eq(restored_enemy.hp, enemy_hp)
	t.assert_eq(restored_enemy.get_effective_stats(reg), enemy_stats)
	t.assert_eq(restored_enemy.get_max_hp(reg), enemy.get_max_hp(reg))

	# Rollback preserves difficulty and scaled unit stats.
	var equip_res: Dictionary = state.execute(BattleCommand.equip_weapon("p_hero", 0))
	t.assert_true(bool(equip_res.get("ok", false)))
	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	t.assert_eq(state.difficulty_id, "trial")
	var rolled_enemy: UnitInstance = state.get_unit("e_brig")
	t.assert_true(absf(rolled_enemy.difficulty_stat_mult - 1.15) < 0.0001)
	t.assert_eq(rolled_enemy.hp, enemy_hp)
	t.assert_eq(rolled_enemy.get_effective_stats(reg), enemy_stats)

	# Unit serialization includes multiplier, backward-compatible default, clamp >= 0.1.
	var unit: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "u_test",
		"character_id": "brigand_1",
		"faction": "enemy",
		"x": 0,
		"y": 0,
	}, reg)
	unit.difficulty_stat_mult = 1.15
	var raw: Dictionary = unit.serialize()
	t.assert_true(raw.has("difficulty_stat_mult"))
	t.assert_true(absf(float(raw["difficulty_stat_mult"]) - 1.15) < 0.0001)
	var unit_round: UnitInstance = UnitInstance.deserialize(raw)
	t.assert_true(absf(unit_round.difficulty_stat_mult - 1.15) < 0.0001)
	var legacy_raw: Dictionary = raw.duplicate(true)
	legacy_raw.erase("difficulty_stat_mult")
	var legacy_unit: UnitInstance = UnitInstance.deserialize(legacy_raw)
	t.assert_true(absf(legacy_unit.difficulty_stat_mult - 1.0) < 0.0001)
	var clamped_raw: Dictionary = raw.duplicate(true)
	clamped_raw["difficulty_stat_mult"] = 0.001
	var clamped_unit: UnitInstance = UnitInstance.deserialize(clamped_raw)
	t.assert_true(clamped_unit.difficulty_stat_mult >= 0.1 - 0.0001, "Multiplier must clamp >= 0.1")
	var default_spawn_unit: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "u_spawn",
		"character_id": "rowan",
		"faction": "player",
		"x": 0,
		"y": 0,
	}, reg)
	t.assert_true(absf(default_spawn_unit.difficulty_stat_mult - 1.0) < 0.0001)


func _test_fog_disabled(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_diff_standard", "normal", 107)
	t.assert_false(state.is_fog_enabled(), "Maps without fog_of_war should have fog disabled")
	var visible: Array[Vector2i] = state.get_visible_tiles("player")
	t.assert_eq(visible.size(), 6 * 5, "Fog disabled should return all in-bounds tiles")
	t.assert_eq(visible[0], Vector2i(0, 0))
	t.assert_eq(visible[visible.size() - 1], Vector2i(5, 4))
	var expected_index: int = 0
	for y: int in range(5):
		for x: int in range(6):
			t.assert_eq(visible[expected_index], Vector2i(x, y), "Visible tiles must be sorted (y, x)")
			expected_index += 1

	t.assert_true(state.is_tile_visible(Vector2i(4, 3), "player"))
	t.assert_true(state.is_tile_visible(Vector2i(4, 3), "enemy"))
	t.assert_false(state.is_tile_visible(Vector2i(-1, 0), "player"))
	t.assert_false(state.is_tile_visible(Vector2i(6, 0), "player"))
	t.assert_empty(state.get_explored_tiles(), "Fog disabled should return empty explored tiles")
	t.assert_true(state.is_unit_visible_to_player("e_brig"), "Fog disabled shows all living units")
	var res: Dictionary = state.execute(BattleCommand.equip_weapon("p_hero", 0))
	t.assert_true(bool(res.get("ok", false)))
	t.assert_empty(state.get_explored_tiles(), "Fog disabled should keep explored tiles empty after commands")
	var snap: Dictionary = state.serialize_snapshot()
	t.assert_true(snap.get("explored_tiles", null) is Array)
	if snap.get("explored_tiles", null) is Array:
		t.assert_empty(snap.get("explored_tiles") as Array)
	state.get_unit("e_brig").alive = false
	state.get_unit("e_brig").hp = 0
	t.assert_false(state.is_unit_visible_to_player("e_brig"), "Dead units should not be visible")


func _test_fog_visibility_and_explored(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_fog_ambush", "normal", 108)
	t.assert_true(state.is_fog_enabled())
	t.assert_eq(reg.get_ruleset().fog_sight_default, 1)

	var visible_player: Array[Vector2i] = state.get_visible_tiles("player")
	t.assert_true(visible_player.has(Vector2i(1, 1)), "Own unit tile must be visible")
	t.assert_true(visible_player.has(Vector2i(2, 2)), "Tile within player sight should be visible")
	t.assert_true(visible_player.has(Vector2i(0, 4)), "Allied unit sight should contribute to player visibility")
	t.assert_false(visible_player.has(Vector2i(3, 1)), "Tile outside radius 1 should be hidden")
	t.assert_false(visible_player.has(Vector2i(4, 3)), "Distant tile should be hidden")
	t.assert_true(_is_sorted_unique(visible_player), "Visible tiles must be sorted and deduped")

	var visible_ally: Array[Vector2i] = state.get_visible_tiles("ally")
	t.assert_eq(visible_ally, visible_player, "Player and ally alliances share vision")
	var visible_enemy: Array[Vector2i] = state.get_visible_tiles("enemy")
	t.assert_true(visible_enemy.has(Vector2i(2, 1)))
	t.assert_true(visible_enemy.has(Vector2i(3, 1)))
	t.assert_false(visible_enemy.has(Vector2i(0, 5)), "Enemy sight should not include far ally tile")
	t.assert_true(_is_sorted_unique(visible_enemy))

	t.assert_true(state.is_tile_visible(Vector2i(1, 0), "player"))
	t.assert_false(state.is_tile_visible(Vector2i(3, 1), "player"))
	t.assert_true(state.is_tile_visible(Vector2i(3, 1), "enemy"), "Enemy sees its own occupied tile")
	t.assert_false(state.is_tile_visible(Vector2i(-1, 0), "player"))
	t.assert_false(state.is_tile_visible(Vector2i(8, 0), "player"))

	var explored: Array[Vector2i] = state.get_explored_tiles()
	t.assert_eq(explored, visible_player, "Initial explored tiles should equal initial player visibility")
	t.assert_false(explored.has(Vector2i(3, 1)))

	t.assert_true(state.is_unit_visible_to_player("p_archer"))
	t.assert_true(state.is_unit_visible_to_player("p_scout"))
	t.assert_true(state.is_unit_visible_to_player("a_ally"), "Allied units always visible to player")
	t.assert_true(state.is_unit_visible_to_player("e_visible"))
	t.assert_false(state.is_unit_visible_to_player("e_hidden"), "Hostile outside sight is hidden")
	t.assert_false(state.is_unit_visible_to_player("missing_unit"))


func _test_fog_attack_targeting(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_fog_ambush", "normal", 109)
	var ids_before: Array[String] = state.get_attackable_enemy_ids("p_archer")
	t.assert_false(ids_before.has("e_hidden"), "Hidden hostile must be filtered from attackable enemies")
	var val_before: Dictionary = state.validate_command(BattleCommand.attack("p_archer", "e_hidden"))
	t.assert_false(bool(val_before.get("ok", true)), "Hidden target attack must be rejected")
	t.assert_eq(
		String(val_before.get("error", "")),
		"Target is hidden by fog of war.",
		"Hidden target attack should report clear fog error"
	)

	var initial_explored: Array[Vector2i] = state.get_explored_tiles()
	var path: Array[Vector2i] = state.find_move_path("p_scout", Vector2i(3, 2))
	t.assert_true(path.size() >= 2, "Scout should be able to move next to hidden enemy")
	var move_res: Dictionary = state.execute(BattleCommand.move("p_scout", path))
	t.assert_true(bool(move_res.get("ok", false)))
	t.assert_true(state.is_tile_visible(Vector2i(3, 1), "player"), "Scout should reveal adjacent tile")
	t.assert_true(state.is_unit_visible_to_player("e_hidden"))
	var ids_after: Array[String] = state.get_attackable_enemy_ids("p_archer")
	t.assert_true(ids_after.has("e_hidden"), "Revealed hostile should be attackable")
	var val_after: Dictionary = state.validate_command(BattleCommand.attack("p_archer", "e_hidden"))
	t.assert_true(
		bool(val_after.get("ok", false)),
		"Revealed hostile should be a valid target: %s" % String(val_after.get("error", ""))
	)
	var explored_after: Array[Vector2i] = state.get_explored_tiles()
	t.assert_true(explored_after.has(Vector2i(3, 1)), "Newly visible tile must be added to explored")
	t.assert_true(explored_after.has(Vector2i(1, 3)), "Previously explored tiles must persist")
	t.assert_false(state.is_tile_visible(Vector2i(1, 3), "player"), "Old explored tile is no longer visible")
	for pos: Vector2i in initial_explored:
		t.assert_true(explored_after.has(pos), "Explored union must retain %s" % str(pos))

	state.get_unit("e_visible").alive = false
	state.get_unit("e_visible").hp = 0
	t.assert_false(state.is_unit_visible_to_player("e_visible"), "Dead units are not visible")


func _test_fog_danger_zone_culling(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "dusk_marsh", "normal", 112)
	t.assert_true(state.is_fog_enabled())
	var boss: UnitInstance = state.get_unit("marsh_boss")
	t.assert_not_null(boss)
	t.assert_false(state.is_unit_visible_to_player("marsh_boss"))

	var initial_danger: Array[Vector2i] = state.get_danger_zone("enemy")
	t.assert_empty(initial_danger, "Danger zone must not leak hidden enemies in fog of war")
	var hidden_threat: Dictionary = state.get_unit_threat_tiles("marsh_boss")
	var hidden_attack: Array[Vector2i] = hidden_threat["attack_tiles"]
	t.assert_gt(float(hidden_attack.size()), 0.0)
	for pos: Vector2i in hidden_attack:
		t.assert_false(initial_danger.has(pos))

	var scout: UnitInstance = state.get_unit("marsh_brigand_2")
	t.assert_not_null(scout)
	t.assert_false(state.is_unit_visible_to_player("marsh_brigand_2"))
	scout.pos = Vector2i(4, 10)
	t.assert_true(state.is_unit_visible_to_player("marsh_brigand_2"), "Adjacent enemy should be revealed")
	t.assert_false(state.is_unit_visible_to_player("marsh_boss"))

	var danger_after: Array[Vector2i] = state.get_danger_zone("enemy")
	t.assert_gt(float(danger_after.size()), 0.0, "Visible enemy should contribute threat tiles")
	var visible_threat: Dictionary = state.get_unit_threat_tiles("marsh_brigand_2")
	var visible_move: Array[Vector2i] = visible_threat["move_tiles"]
	var visible_attack: Array[Vector2i] = visible_threat["attack_tiles"]
	t.assert_gt(float(visible_attack.size()), 0.0)
	for pos: Vector2i in visible_attack:
		t.assert_true(danger_after.has(pos), "Visible enemy threat tile %s must be included" % str(pos))

	var weapon_inst: ItemInstance = scout.get_equipped_weapon()
	t.assert_not_null(weapon_inst)
	var weapon_def: ItemDef = reg.get_item_def(weapon_inst.item_id)
	var expected_visible: Array[Vector2i] = Pathfinder.get_attackable_tiles_from_positions(
		state.grid,
		visible_move,
		weapon_def.min_range,
		weapon_def.max_range
	)
	t.assert_eq(danger_after, expected_visible, "Fog danger zone should include only visible enemy threat")

	t.assert_false(danger_after.has(boss.pos), "Hidden enemy position must remain excluded")
	var hidden_only_found: bool = false
	for pos: Vector2i in hidden_attack:
		if not danger_after.has(pos):
			hidden_only_found = true
			break
	t.assert_true(hidden_only_found, "Tiles threatened only by hidden enemies must stay excluded")


func _test_fog_snapshot_and_rollback(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_fog_ambush", "normal", 110)
	var initial_explored: Array[Vector2i] = state.get_explored_tiles()
	var snap: Dictionary = state.serialize_snapshot()
	t.assert_true(snap.has("explored_tiles"), "Snapshot must include explored_tiles key")
	var raw_explored: Variant = snap.get("explored_tiles", null)
	t.assert_true(raw_explored is Array)
	if raw_explored is Array:
		var arr: Array = raw_explored as Array
		t.assert_eq(arr.size(), initial_explored.size())
		for entry: Variant in arr:
			t.assert_true(entry is Dictionary, "Serialized explored tiles should be {x,y} dictionaries")
			if entry is Dictionary:
				var ed: Dictionary = entry as Dictionary
				t.assert_true(ed.has("x") and ed.has("y"))

	# SaveManager JSON roundtrip preserves explored tiles.
	var save_err: Error = SaveManager.save_suspend(snap, { "test": "fog" }, TEMP_SAVE_PATH)
	t.assert_eq(save_err, OK)
	var loaded: Dictionary = SaveManager.load_suspend(TEMP_SAVE_PATH)
	t.assert_true(bool(loaded.get("ok", false)), "Suspend save with explored tiles should load")
	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(loaded.get("snapshot", {}) as Dictionary)
	t.assert_eq(restored.get_explored_tiles(), initial_explored, "SaveManager roundtrip must preserve explored tiles")
	t.assert_eq(restored.is_fog_enabled(), true)

	# Restore accepts Vector2i elements as well as dictionaries.
	var vec_snap: Dictionary = state.serialize_snapshot()
	var vec_list: Array[Vector2i] = []
	for pos: Vector2i in initial_explored:
		vec_list.append(pos)
	vec_snap["explored_tiles"] = vec_list
	var vec_restored: BattleState = BattleState.new()
	vec_restored.registry = reg
	vec_restored.restore_snapshot(vec_snap)
	t.assert_eq(vec_restored.get_explored_tiles(), initial_explored, "Restore should accept Vector2i explored entries")

	# Backward compatibility: missing explored_tiles defaults to [].
	var legacy_snap: Dictionary = state.serialize_snapshot()
	legacy_snap.erase("explored_tiles")
	var legacy_restored: BattleState = BattleState.new()
	legacy_restored.registry = reg
	legacy_restored.restore_snapshot(legacy_snap)
	t.assert_empty(legacy_restored.get_explored_tiles(), "Missing explored_tiles must restore as empty")

	# Rollback restores explored union exactly.
	var path: Array[Vector2i] = state.find_move_path("p_scout", Vector2i(3, 2))
	t.assert_true(path.size() >= 2)
	t.assert_true(bool(state.execute(BattleCommand.move("p_scout", path))["ok"]))
	t.assert_true(state.get_explored_tiles().has(Vector2i(3, 1)))
	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	var rolled_explored: Array[Vector2i] = state.get_explored_tiles()
	t.assert_eq(rolled_explored, initial_explored, "Rollback must restore exact explored tiles")
	t.assert_false(rolled_explored.has(Vector2i(3, 1)), "Rollback must clear newly revealed tiles")

	# Re-executing the move updates explored again.
	t.assert_true(bool(state.execute(BattleCommand.move("p_scout", path))["ok"]))
	t.assert_true(state.get_explored_tiles().has(Vector2i(3, 1)))


func _test_objective_target_tile(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var seize_state: BattleState = _new_state(reg, "test_obj_seize_target", "normal", 111)
	t.assert_eq(seize_state.get_objective_target_tile(), Vector2i(3, 1))
	var rout_state: BattleState = _new_state(reg, "test_diff_standard", "normal", 111)
	t.assert_eq(rout_state.get_objective_target_tile(), Vector2i(-1, -1))

	var bad_seize_map: MapDef = MapDef.from_dict({
		"id": "test_bad_seize_target",
		"name": "Out Of Bounds Seize",
		"width": 4,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 3 },
		],
		"objective": { "type": "seize", "tile_x": 9, "tile_y": 9, "label": "Invalid tile" },
	})
	reg._maps[bad_seize_map.id] = bad_seize_map
	var bad_state: BattleState = BattleState.new()
	bad_state.setup(reg, bad_seize_map.id, 111)
	t.assert_eq(
		bad_state.get_objective_target_tile(),
		Vector2i(-1, -1),
		"Out-of-bounds seize tile must return (-1, -1)"
	)


func _test_dynamic_sight_radius(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_fog_sight_dynamic", "normal", 113)

	t.assert_eq(state.get_unit_sight_radius("p_van"), 1, "Base fog sight on flat ground should be 1")
	t.assert_eq(state.get_unit_sight_radius("p_cav"), 2, "Cavalier sight_bonus +1 should raise radius to 2")
	t.assert_eq(state.get_unit_sight_radius("p_high"), 2, "Elevation >= 0.5 should add +1 sight")
	t.assert_eq(state.get_unit_sight_radius("p_low"), 1, "Elevation below threshold should not add sight")
	t.assert_eq(state.get_unit_sight_radius("missing_unit"), 1, "Unknown units should return base sight")

	t.assert_true(state.is_tile_visible(Vector2i(9, 2), "player"), "Cavalier sight should reveal 2 tiles away")
	t.assert_false(state.is_tile_visible(Vector2i(9, 1), "player"), "Tile outside all current sight should remain hidden")

	# High-ground unit at (3, 2) sees (5, 2) at distance 2.
	t.assert_true(state.is_tile_visible(Vector2i(5, 2), "player"), "High-ground unit should see 2 tiles away")
	var visible: Array[Vector2i] = state.get_visible_tiles("player")
	t.assert_true(visible.has(Vector2i(9, 2)), "Visible tiles should include cavalier extended sight")
	t.assert_true(_is_sorted_unique(visible), "Dynamic visible tiles should stay sorted and unique")


func _test_fog_torch(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_fog_ambush", "normal", 114)
	var archer: UnitInstance = state.get_unit("p_archer")
	var scout: UnitInstance = state.get_unit("p_scout")
	t.assert_not_null(archer)
	t.assert_not_null(scout)
	if archer == null or scout == null:
		return

	t.assert_eq(state.get_unit_sight_radius("p_archer"), 1)
	t.assert_false(state.is_unit_visible_to_player("e_hidden"), "Distant enemy should start hidden")

	var torch_def: ItemDef = reg.get_item_def("torch")
	t.assert_not_null(torch_def)
	archer.bag.append(ItemInstance.from_def(torch_def, "test_fog_torch"))
	var torch_idx: int = archer.bag.size() - 1

	var use_res: Dictionary = state.execute(BattleCommand.use_item("p_archer", torch_idx, "p_archer"))
	t.assert_true(bool(use_res.get("ok", false)), "Torch use should succeed: %s" % String(use_res.get("error", "")))
	archer = state.get_unit("p_archer")
	t.assert_true(archer.has_status("torch"), "Torch use should apply torch status")
	t.assert_eq(archer.get_status_potency("torch", 3), 3, "Torch potency should be 3")
	t.assert_eq(archer.get_status_potency("poison", 4), 0, "Missing status potency should be 0")
	scout.add_status("regen", 1, 0)
	t.assert_eq(scout.get_status_potency("regen", 5), 5, "Zero potency should fall back to default")
	t.assert_eq(state.get_unit_sight_radius("p_archer"), 4, "Torch should add +3 sight")
	t.assert_true(state.is_tile_visible(Vector2i(4, 1), "player"), "Torch should reveal tiles 3 away")
	t.assert_true(state.is_tile_visible(Vector2i(5, 1), "player"), "Torch should reveal tiles 4 away")
	t.assert_false(state.is_tile_visible(Vector2i(6, 1), "player"), "Torch sight must still be bounded")
	t.assert_true(state.is_unit_visible_to_player("e_hidden"), "Torch light should reveal distant enemy")

	var events: Array[Dictionary] = use_res.get("events", []) as Array[Dictionary]
	var applied_found: bool = false
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "status_applied" and String(ev.get("status_id", "")) == "torch":
			applied_found = true
			t.assert_eq(String(ev.get("unit_id", "")), "p_archer")
			t.assert_eq(int(ev.get("turns", 0)), 3)
			t.assert_eq(int(ev.get("potency", 0)), 3)
	t.assert_true(applied_found, "Torch use should emit status_applied")

	# Rollback restores the consumed torch use and removes the status.
	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	archer = state.get_unit("p_archer")
	t.assert_false(archer.has_status("torch"), "Rollback should remove torch status")
	t.assert_eq(state.get_unit_sight_radius("p_archer"), 1, "Rollback should restore base sight")
	t.assert_false(state.is_unit_visible_to_player("e_hidden"), "Rollback should re-hide distant enemy")
	var restored_torch_uses: int = -1
	for item: ItemInstance in archer.bag:
		if item.item_id == "torch":
			restored_torch_uses = item.uses
	t.assert_eq(restored_torch_uses, 3, "Rollback should restore torch uses")

	# Use again, then tick down the status manually until expiry.
	var use_again: Dictionary = state.execute(BattleCommand.use_item("p_archer", torch_idx, "p_archer"))
	t.assert_true(bool(use_again.get("ok", false)))
	archer = state.get_unit("p_archer")
	var hp_before: int = archer.hp
	var stats_before: Dictionary = archer.get_effective_stats(reg)
	var tick1: Array[Dictionary] = archer.tick_statuses(reg)
	t.assert_eq(tick1.size(), 1)
	t.assert_eq(String(tick1[0].get("id", "")), "torch")
	t.assert_eq(int(tick1[0].get("delta", 0)), 0, "Torch tick must not alter HP")
	t.assert_eq(int(tick1[0].get("turns_remaining", 0)), 2)
	t.assert_true(archer.has_status("torch"))
	t.assert_eq(state.get_unit_sight_radius("p_archer"), 4, "Torch sight persists with 2 turns remaining")
	var tick2: Array[Dictionary] = archer.tick_statuses(reg)
	t.assert_eq(int(tick2[0].get("turns_remaining", 0)), 1)
	var tick3: Array[Dictionary] = archer.tick_statuses(reg)
	t.assert_eq(int(tick3[0].get("turns_remaining", 0)), 0)
	t.assert_true(bool(tick3[0].get("expired", false)), "Torch should expire after 3 ticks")
	t.assert_false(archer.has_status("torch"), "Expired torch status should be removed")
	t.assert_eq(archer.hp, hp_before, "Torch ticks must not alter HP")
	t.assert_eq(archer.get_effective_stats(reg), stats_before, "Torch must not alter combat stats")
	t.assert_eq(state.get_unit_sight_radius("p_archer"), 1, "Sight should return to base after expiry")
	t.assert_false(state.is_unit_visible_to_player("e_hidden"), "Expired torch should no longer reveal enemy")


func _test_upcoming_reinforcements(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _new_state(reg, "test_reinf_upcoming", "normal", 115)

	var initial: Array[Dictionary] = state.get_upcoming_reinforcements()
	t.assert_eq(initial.size(), 4, "All untriggered reinforcement entries should be listed")
	if initial.size() == 4:
		t.assert_eq(int(initial[0].get("turn", 0)), 1)
		t.assert_eq(int(initial[0].get("count", 0)), 1)
		t.assert_eq(String(initial[0].get("phase", "")), "enemy")
		t.assert_eq(String(initial[0].get("faction", "")), "enemy")
		t.assert_eq(int(initial[1].get("turn", 0)), 2)
		t.assert_eq(int(initial[1].get("count", 0)), 2)
		t.assert_eq(int(initial[2].get("turn", 0)), 2)
		t.assert_eq(int(initial[2].get("count", 0)), 1, "Equal-turn entries must preserve original index order")
		t.assert_eq(int(initial[3].get("turn", 0)), 3)
		t.assert_eq(int(initial[3].get("count", 0)), 2)
		t.assert_eq(initial[0].keys().size(), 4, "Upcoming entry should contain only summary keys")

	# Trigger turn 1 enemy wave.
	var end_p1: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_p1.get("ok", false)))
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_not_null(state.get_unit("rein_t1"))
	var after_turn1: Array[Dictionary] = state.get_upcoming_reinforcements()
	t.assert_eq(after_turn1.size(), 3, "Triggered wave should be removed from upcoming list")
	if after_turn1.size() == 3:
		t.assert_eq(int(after_turn1[0].get("turn", 0)), 2)
		t.assert_eq(int(after_turn1[0].get("count", 0)), 2)
		t.assert_eq(int(after_turn1[1].get("turn", 0)), 2)
		t.assert_eq(int(after_turn1[1].get("count", 0)), 1)
		t.assert_eq(int(after_turn1[2].get("turn", 0)), 3)

	# Rollback restores both the wave list and removes the spawned unit.
	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	t.assert_null(state.get_unit("rein_t1"), "Rollback should remove spawned reinforcement unit")
	var restored: Array[Dictionary] = state.get_upcoming_reinforcements()
	t.assert_eq(restored, initial, "Rollback should restore untriggered reinforcement list")
	t.assert_eq(state.get_current_faction(), "player")

	# Re-trigger through turn 2 waves.
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_turn_number(), 2)
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_not_null(state.get_unit("rein_t2_a"))
	t.assert_not_null(state.get_unit("rein_t2_b"))
	t.assert_not_null(state.get_unit("rein_t2_c"))
	var after_turn2: Array[Dictionary] = state.get_upcoming_reinforcements()
	t.assert_eq(after_turn2.size(), 1, "Turn 2 waves should leave only turn 3 wave")
	if after_turn2.size() == 1:
		t.assert_eq(int(after_turn2[0].get("turn", 0)), 3)
		t.assert_eq(int(after_turn2[0].get("count", 0)), 2)

	# Trigger turn 3 wave -> list empties.
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_turn_number(), 3)
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_not_null(state.get_unit("rein_t3_a"))
	t.assert_not_null(state.get_unit("rein_t3_b"))
	t.assert_empty(state.get_upcoming_reinforcements(), "All triggered waves should leave empty list")


func _is_sorted_unique(tiles: Array[Vector2i]) -> bool:
	var seen: Dictionary = {}
	for i: int in range(tiles.size()):
		var pos: Vector2i = tiles[i]
		if seen.has(pos):
			return false
		seen[pos] = true
		if i > 0:
			var prev: Vector2i = tiles[i - 1]
			if prev.y > pos.y:
				return false
			if prev.y == pos.y and prev.x >= pos.x:
				return false
	return true


func _write_json(path: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		var abs_path: String = ProjectSettings.globalize_path(user_path)
		DirAccess.remove_absolute(abs_path)


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full: String = dir_path + "/" + entry
			if dir.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(dir_path)
