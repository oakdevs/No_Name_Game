extends RefCounted
## Headless tests for BattleState objective evaluation, objective-driven victory
## conditions, and turn/phase-scheduled reinforcement spawning, rollback, and replay.

const TEMP_PACK_DIR: String = "user://test_core_objectives_pack"


func run_tests(t: TestContext) -> void:
	_remove_dir_recursive(TEMP_PACK_DIR)
	_write_temp_pack()

	t.run_case("objective_summary_defaults_and_null_safety", func() -> void:
		_test_summary_defaults_and_null_safety(t)
	)
	t.run_case("objective_summary_rout_progress_label_and_completion", func() -> void:
		_test_rout_summary_and_completion(t)
	)
	t.run_case("objective_defeat_boss_victory_and_alive_guard", func() -> void:
		_test_defeat_boss_victory_and_alive_guard(t)
	)
	t.run_case("objective_defeat_boss_missing_boss_and_empty_id_fallback", func() -> void:
		_test_defeat_boss_edge_cases(t)
	)
	t.run_case("objective_survive_turns_victory_after_required_turns", func() -> void:
		_test_survive_turns_victory(t)
	)
	t.run_case("objective_seize_player_victory_and_enemy_non_victory", func() -> void:
		_test_seize_victory_and_enemy_occupation(t)
	)
	t.run_case("objective_seize_allied_unit_can_secure_tile", func() -> void:
		_test_seize_ally_victory(t)
	)
	t.run_case("objective_rout_zero_enemies_completes_at_setup", func() -> void:
		_test_rout_zero_enemies(t)
	)
	t.run_case("reinforcements_spawn_once_at_matching_turn_and_phase", func() -> void:
		_test_reinforcements_spawn_and_once(t)
	)
	t.run_case("reinforcements_snapshot_restore_and_backward_compat", func() -> void:
		_test_reinforcements_snapshot_restore(t)
	)
	t.run_case("reinforcements_rollback_undoes_spawn_and_retriggers", func() -> void:
		_test_reinforcements_rollback(t)
	)
	t.run_case("reinforcements_deterministic_replay_across_states", func() -> void:
		_test_reinforcements_deterministic_replay(t)
	)
	t.run_case("reinforcements_skip_invalid_and_duplicate_place_nearest_free", func() -> void:
		_test_reinforcements_edge_placement_and_scheduler(t)
	)
	t.run_case("reinforcements_new_units_can_act_once_current_phase", func() -> void:
		_test_reinforcements_current_phase_actions(t)
	)
	t.run_case("reinforcements_failed_spawn_stays_retriggerable", func() -> void:
		_test_reinforcements_retry_after_blocked_spawn(t)
	)
	t.run_case("reinforcements_spawn_even_when_faction_wiped_before_wave", func() -> void:
		_test_reinforcements_protected_when_faction_wiped(t)
	)
	t.run_case("all_loaded_maps_return_valid_objective_summary_shape", func() -> void:
		_test_all_maps_summary_shape(t)
	)

	_remove_dir_recursive(TEMP_PACK_DIR)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([TEMP_PACK_DIR])
	t.assert_empty(errors, "Base + test objective pack should load cleanly")
	return reg


func _write_temp_pack() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP_PACK_DIR + "/maps")
	_write_json(TEMP_PACK_DIR + "/manifest.json", {
		"id": "test_core_objectives_pack",
		"name": "Core Objectives Test Pack",
		"version": "0.1.0",
		"load_order": 99,
		"dependencies": ["base"],
		"script_hooks": {
			"turn_schedulers": {},
			"combat_presenters": {},
			"ai_profiles": {},
		},
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_rout.json", {
		"id": "test_obj_rout",
		"name": "Objective Rout Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
		],
		"objective": { "type": "rout", "label": "Clear the field" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_rout_auto.json", {
		"id": "test_obj_rout_auto",
		"name": "Objective Rout Auto Label Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
		],
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_boss.json", {
		"id": "test_obj_boss",
		"name": "Objective Boss Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{
				"unit_id": "boss_1",
				"character_id": "brigand_1",
				"faction": "enemy",
				"x": 2,
				"y": 1,
				"display_name": "Warlord Bor",
			},
			{
				"unit_id": "grunt_1",
				"character_id": "brigand_1",
				"faction": "enemy",
				"x": 4,
				"y": 3,
			},
		],
		"objective": { "type": "defeat_boss", "boss_id": "boss_1", "label": "" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_survive.json", {
		"id": "test_obj_survive",
		"name": "Objective Survive Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 3 },
		],
		"objective": { "type": "survive_turns", "turns": 2, "label": "" },
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_seize.json", {
		"id": "test_obj_seize",
		"name": "Objective Seize Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 2 },
		],
		"objective": {
			"type": "seize",
			"tile_x": 2,
			"tile_y": 1,
			"label": "Take the bridge",
		},
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_seize_ally.json", {
		"id": "test_obj_seize_ally",
		"name": "Objective Seize Ally Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy", "ally"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "a_1", "character_id": "rowan", "faction": "ally", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 3 },
		],
		"objective": {
			"type": "seize",
			"tile_x": 2,
			"tile_y": 1,
			"label": "Allied seizure test",
		},
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_obj_rout_no_enemies.json", {
		"id": "test_obj_rout_no_enemies",
		"name": "Objective Rout No Enemies Test",
		"width": 3,
		"height": 3,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		],
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_reinf_retry.json", {
		"id": "test_reinf_retry",
		"name": "Reinforcement Retry Test",
		"width": 2,
		"height": 2,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 0, "y": 1 },
			{ "unit_id": "e_2", "character_id": "brigand_1", "faction": "enemy", "x": 1, "y": 0 },
			{ "unit_id": "e_3", "character_id": "brigand_1", "faction": "enemy", "x": 1, "y": 1 },
		],
		"objective": { "type": "rout", "label": "Retry spawns" },
		"reinforcements": [
			{
				"turn": 1,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "retry_rein_1",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 1,
						"y": 1,
					},
				],
			},
		],
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_reinf_main.json", {
		"id": "test_reinf_main",
		"name": "Reinforcement Main Test",
		"width": 6,
		"height": 5,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 4 },
		],
		"objective": { "type": "rout", "label": "Hold the line" },
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_enemy_1",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 4,
						"y": 4,
					},
					{
						"unit_id": "rein_enemy_2",
						"character_id": "cavalier_1",
						"faction": "enemy",
						"x": 4,
						"y": 3,
					},
				],
			},
			{
				"turn": 2,
				"phase": "",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_ambush",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 3,
						"y": 4,
					},
				],
			},
			{
				"turn": 3,
				"phase": "player",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_reloc",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 1,
						"y": 1,
					},
				],
			},
		],
	})

	_write_json(TEMP_PACK_DIR + "/maps/test_reinf_phase.json", {
		"id": "test_reinf_phase",
		"name": "Reinforcement Phase Action Test",
		"width": 6,
		"height": 5,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 4 },
		],
		"objective": { "type": "rout", "label": "" },
		"reinforcements": [
			{
				"turn": 1,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "phase_rein_1",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 4,
						"y": 3,
					},
				],
			},
		],
	})


func _test_summary_defaults_and_null_safety(t: TestContext) -> void:
	var empty_state: BattleState = BattleState.new()
	var summary: Dictionary = empty_state.get_objective_summary()
	t.assert_eq(summary.size(), 4, "Objective summary must contain exactly 4 keys")
	t.assert_eq(String(summary.get("type", "")), "rout")
	t.assert_true(String(summary.get("label", "")) != "", "Default label must be non-empty")
	t.assert_false(bool(summary.get("completed", true)))
	t.assert_eq(String(summary.get("progress", "")), "Enemies remaining: 0")

	var reg: DataRegistry = _load_registry(t)
	var missing_map_state: BattleState = BattleState.new()
	missing_map_state.setup(reg, "does_not_exist_map", 77)
	var missing_summary: Dictionary = missing_map_state.get_objective_summary()
	t.assert_eq(missing_summary.size(), 4)
	t.assert_eq(String(missing_summary.get("type", "")), "rout")
	t.assert_false(bool(missing_summary.get("completed", true)))


func _test_rout_summary_and_completion(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_obj_rout", 101)
	var summary: Dictionary = state.get_objective_summary()
	t.assert_eq(String(summary.get("type", "")), "rout")
	t.assert_eq(String(summary.get("label", "")), "Clear the field", "Custom label must be preserved")
	t.assert_false(bool(summary.get("completed", true)))
	t.assert_eq(String(summary.get("progress", "")), "Enemies remaining: 1")

	var auto_state: BattleState = BattleState.new()
	auto_state.setup(reg, "test_obj_rout_auto", 102)
	var auto_summary: Dictionary = auto_state.get_objective_summary()
	t.assert_eq(String(auto_summary.get("type", "")), "rout", "Default objective type is rout")
	t.assert_true(String(auto_summary.get("label", "")) != "", "Empty label must auto-generate")
	t.assert_eq(String(auto_summary.get("progress", "")), "Enemies remaining: 1")

	# Defeat all hostiles via state mutation + command check -> rout victory.
	state.get_unit("e_1").hp = 0
	state.get_unit("e_1").alive = false
	var res: Dictionary = state.execute(BattleCommand.wait("p_1"))
	t.assert_true(bool(res.get("ok", false)))
	t.assert_true(state.battle_over, "Rout victory must trigger when no living hostiles remain")
	t.assert_eq(state.winner_faction, "player")
	t.assert_eq(_count_event_type(res["events"] as Array[Dictionary], "battle_ended"), 1)
	var done_summary: Dictionary = state.get_objective_summary()
	t.assert_true(bool(done_summary.get("completed", false)))
	t.assert_eq(String(done_summary.get("progress", "")), "Enemies remaining: 0")


func _test_defeat_boss_victory_and_alive_guard(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)

	# Boss alive, all other enemies dead: must NOT win yet.
	var state_boss_alive: BattleState = BattleState.new()
	state_boss_alive.setup(reg, "test_obj_boss", 201)
	var summary: Dictionary = state_boss_alive.get_objective_summary()
	t.assert_eq(String(summary.get("type", "")), "defeat_boss")
	t.assert_true(String(summary.get("label", "")) != "", "Empty boss label must auto-generate")
	t.assert_false(bool(summary.get("completed", true)))
	t.assert_eq(String(summary.get("progress", "")), "Defeat Warlord Bor")

	var grunt: UnitInstance = state_boss_alive.get_unit("grunt_1")
	grunt.hp = 0
	grunt.alive = false
	var not_yet: Dictionary = state_boss_alive.execute(BattleCommand.wait("p_1"))
	t.assert_true(bool(not_yet.get("ok", false)))
	t.assert_false(state_boss_alive.battle_over, "Boss still alive must prevent defeat_boss victory")
	t.assert_eq(
		_count_event_type(not_yet["events"] as Array[Dictionary], "battle_ended"),
		0
	)
	var still_alive_summary: Dictionary = state_boss_alive.get_objective_summary()
	t.assert_false(bool(still_alive_summary.get("completed", true)))
	t.assert_eq(String(still_alive_summary.get("progress", "")), "Defeat Warlord Bor")

	# Boss dead while another enemy is still alive: victory triggers immediately.
	var state_boss_dead: BattleState = BattleState.new()
	state_boss_dead.setup(reg, "test_obj_boss", 202)
	var boss: UnitInstance = state_boss_dead.get_unit("boss_1")
	boss.hp = 0
	boss.alive = false
	var res: Dictionary = state_boss_dead.execute(BattleCommand.wait("p_1"))
	t.assert_true(bool(res.get("ok", false)))
	t.assert_true(state_boss_dead.battle_over, "Defeating the boss must end the battle")
	t.assert_eq(state_boss_dead.winner_faction, "player")
	t.assert_eq(_count_event_type(res["events"] as Array[Dictionary], "battle_ended"), 1)
	t.assert_true(state_boss_dead.get_unit("grunt_1").alive, "Other enemies may remain alive on boss defeat")
	var done_summary: Dictionary = state_boss_dead.get_objective_summary()
	t.assert_true(bool(done_summary.get("completed", false)))
	t.assert_eq(String(done_summary.get("progress", "")), "Boss defeated")

	# Defeat still applies for defeat_boss maps when player dies.
	var state_defeat: BattleState = BattleState.new()
	state_defeat.setup(reg, "test_obj_boss", 203)
	var player: UnitInstance = state_defeat.get_unit("p_1")
	player.hp = 0
	player.alive = false
	var defeat_res: Dictionary = state_defeat.execute(BattleCommand.end_phase())
	t.assert_true(bool(defeat_res.get("ok", false)))
	t.assert_true(state_defeat.battle_over)
	t.assert_eq(state_defeat.winner_faction, "enemy")


func _test_defeat_boss_edge_cases(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)

	# Missing boss unit: not defeated, progress shows the boss id.
	var missing_boss_map: MapDef = MapDef.from_dict({
		"id": "test_obj_boss_missing",
		"name": "Missing Boss Test",
		"width": 4,
		"height": 3,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 0 },
		],
		"objective": { "type": "defeat_boss", "boss_id": "ghost_boss", "label": "" },
	})
	reg._maps[missing_boss_map.id] = missing_boss_map
	var missing_state: BattleState = BattleState.new()
	missing_state.setup(reg, missing_boss_map.id, 204)
	var missing_summary: Dictionary = missing_state.get_objective_summary()
	t.assert_eq(String(missing_summary.get("type", "")), "defeat_boss")
	t.assert_false(bool(missing_summary.get("completed", true)))
	t.assert_eq(String(missing_summary.get("progress", "")), "Defeat ghost_boss")
	# Kill the only non-boss unit: missing boss unit still means not defeated.
	missing_state.get_unit("e_1").hp = 0
	missing_state.get_unit("e_1").alive = false
	var missing_res: Dictionary = missing_state.execute(BattleCommand.wait("p_1"))
	t.assert_true(bool(missing_res.get("ok", false)))
	t.assert_false(missing_state.battle_over, "Missing boss unit must not count as defeated")

	# Empty boss_id falls back to rout.
	var empty_boss_map: MapDef = MapDef.from_dict({
		"id": "test_obj_boss_empty_id",
		"name": "Empty Boss Id Test",
		"width": 4,
		"height": 3,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 0 },
		],
		"objective": { "type": "defeat_boss", "boss_id": "", "label": "Clear anyway" },
	})
	reg._maps[empty_boss_map.id] = empty_boss_map
	var fallback_state: BattleState = BattleState.new()
	fallback_state.setup(reg, empty_boss_map.id, 205)
	var fallback_summary: Dictionary = fallback_state.get_objective_summary()
	t.assert_eq(String(fallback_summary.get("type", "")), "rout", "Empty boss_id must fall back to rout")
	t.assert_eq(String(fallback_summary.get("label", "")), "Clear anyway")
	t.assert_eq(String(fallback_summary.get("progress", "")), "Enemies remaining: 1")
	t.assert_false(bool(fallback_summary.get("completed", true)))


func _test_survive_turns_victory(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_obj_survive", 301)

	var summary: Dictionary = state.get_objective_summary()
	t.assert_eq(String(summary.get("type", "")), "survive_turns")
	t.assert_eq(String(summary.get("label", "")), "Survive 2 turns")
	t.assert_false(bool(summary.get("completed", true)))
	t.assert_eq(String(summary.get("progress", "")), "Turns survived: 1/2")

	var res1: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res1.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_false(state.battle_over)
	t.assert_eq(_count_event_type(res1["events"] as Array[Dictionary], "battle_ended"), 0)

	var res2: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res2.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 2)
	t.assert_false(state.battle_over, "Must not win on turn == required turns")
	t.assert_eq(_count_event_type(res2["events"] as Array[Dictionary], "battle_ended"), 0)
	t.assert_eq(
		String(state.get_objective_summary().get("progress", "")),
		"Survive the final turn! (2/2)",
		"Final required turn should show a clear survive-final-turn progress string"
	)

	var res3: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res3.get("ok", false)))
	t.assert_eq(state.get_turn_number(), 2)
	t.assert_false(state.battle_over, "Still turn 2 until the final phase wraps")
	t.assert_eq(_count_event_type(res3["events"] as Array[Dictionary], "battle_ended"), 0)
	t.assert_eq(
		String(state.get_objective_summary().get("progress", "")),
		"Survive the final turn! (2/2)"
	)

	var res4: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res4.get("ok", false)))
	t.assert_eq(state.get_turn_number(), 3)
	t.assert_true(state.battle_over, "Victory must trigger once turn number exceeds required turns")
	t.assert_eq(state.winner_faction, "player")
	t.assert_eq(_count_event_type(res4["events"] as Array[Dictionary], "battle_ended"), 1)
	var done_summary: Dictionary = state.get_objective_summary()
	t.assert_true(bool(done_summary.get("completed", false)))
	t.assert_eq(String(done_summary.get("progress", "")), "Turns survived: 2/2")

	var rejected: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_false(bool(rejected.get("ok", true)), "Commands must be rejected after battle ends")


func _test_seize_victory_and_enemy_occupation(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var seize_tile: Vector2i = Vector2i(2, 1)

	# Enemy standing on the seize tile must not win.
	var enemy_state: BattleState = BattleState.new()
	enemy_state.setup(reg, "test_obj_seize", 401)
	var enemy_summary: Dictionary = enemy_state.get_objective_summary()
	t.assert_eq(String(enemy_summary.get("type", "")), "seize")
	t.assert_eq(String(enemy_summary.get("label", "")), "Take the bridge")
	t.assert_false(bool(enemy_summary.get("completed", true)))
	t.assert_eq(String(enemy_summary.get("progress", "")), "Seize (2, 1)")

	enemy_state.get_unit("e_1").pos = seize_tile
	var enemy_wait: Dictionary = enemy_state.execute(BattleCommand.wait("p_1"))
	t.assert_true(bool(enemy_wait.get("ok", false)))
	t.assert_false(enemy_state.battle_over, "Enemy occupation of seize tile must not win")
	t.assert_eq(_count_event_type(enemy_wait["events"] as Array[Dictionary], "battle_ended"), 0)
	var enemy_done_summary: Dictionary = enemy_state.get_objective_summary()
	t.assert_false(bool(enemy_done_summary.get("completed", true)))
	t.assert_eq(String(enemy_done_summary.get("progress", "")), "Seize (2, 1)")

	# Player stepping onto the tile triggers immediate victory.
	var player_state: BattleState = BattleState.new()
	player_state.setup(reg, "test_obj_seize", 402)
	var path: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	var move_res: Dictionary = player_state.execute(BattleCommand.move("p_1", path))
	t.assert_true(bool(move_res.get("ok", false)), "Move onto seize tile should succeed")
	t.assert_eq(player_state.get_unit("p_1").pos, seize_tile)
	t.assert_true(player_state.battle_over, "Player standing on seize tile must win")
	t.assert_eq(player_state.winner_faction, "player")
	t.assert_eq(_count_event_type(move_res["events"] as Array[Dictionary], "battle_ended"), 1)
	var player_summary: Dictionary = player_state.get_objective_summary()
	t.assert_true(bool(player_summary.get("completed", false)))
	t.assert_eq(String(player_summary.get("progress", "")), "Tile secured")


func _test_seize_ally_victory(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_obj_seize_ally", 403)
	t.assert_false(state.battle_over)
	var initial_summary: Dictionary = state.get_objective_summary()
	t.assert_eq(String(initial_summary.get("type", "")), "seize")
	t.assert_false(bool(initial_summary.get("completed", true)))
	t.assert_eq(String(initial_summary.get("progress", "")), "Seize (2, 1)")

	# Player -> enemy -> ally phase (turn stays 1).
	var end_player: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_player.get("ok", false)))
	var end_enemy: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_enemy.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "ally")
	t.assert_false(state.battle_over)

	var path: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	var move_res: Dictionary = state.execute(BattleCommand.move("a_1", path))
	t.assert_true(bool(move_res.get("ok", false)), "Ally move onto seize tile should succeed")
	t.assert_eq(state.get_unit("a_1").pos, Vector2i(2, 1))
	t.assert_true(state.battle_over, "Allied unit standing on seize tile must complete objective")
	t.assert_eq(state.winner_faction, "player")
	t.assert_eq(_count_event_type(move_res["events"] as Array[Dictionary], "battle_ended"), 1)
	var done_summary: Dictionary = state.get_objective_summary()
	t.assert_true(bool(done_summary.get("completed", false)))
	t.assert_eq(String(done_summary.get("progress", "")), "Tile secured")


func _test_rout_zero_enemies(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_obj_rout_no_enemies", 404)
	t.assert_true(state.battle_over, "Default rout with zero living hostiles must win at setup")
	t.assert_eq(state.winner_faction, "player")
	var summary: Dictionary = state.get_objective_summary()
	t.assert_eq(String(summary.get("type", "")), "rout", "Omitted objective defaults to rout")
	t.assert_true(bool(summary.get("completed", false)))
	t.assert_eq(String(summary.get("progress", "")), "Enemies remaining: 0")
	var post_res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_false(bool(post_res.get("ok", true)), "Battle should already be over on an enemy-less rout map")


func _test_reinforcements_spawn_and_once(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_reinf_main", 501)

	t.assert_null(state.get_unit("rein_ambush"))
	t.assert_null(state.get_unit("rein_enemy_1"))
	t.assert_eq(
		(state.serialize_snapshot().get("triggered_reinforcements", []) as Array).size(),
		0,
		"No reinforcement entry should be triggered at setup (turn 1)"
	)

	# Turn 1 player -> enemy: no entry due.
	var res1: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res1.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(_count_event_type(res1["events"] as Array[Dictionary], "reinforcements_arrived"), 0)

	# Enemy turn 1 -> player turn 2: phase "" entry due on turn 2.
	var res2: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res2.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 2)
	var events2: Array[Dictionary] = res2["events"] as Array[Dictionary]
	var rein_ev2: Dictionary = _find_event(events2, "reinforcements_arrived")
	t.assert_false(rein_ev2.is_empty(), "Any-phase turn 2 reinforcement should spawn on turn 2 player phase")
	t.assert_eq(int(rein_ev2.get("turn", 0)), 2)
	t.assert_eq(String(rein_ev2.get("faction", "")), "enemy")
	t.assert_eq(_string_array(rein_ev2.get("unit_ids", [])), ["rein_ambush"])
	var ambush: UnitInstance = state.get_unit("rein_ambush")
	t.assert_not_null(ambush)
	t.assert_eq(ambush.pos, Vector2i(3, 4))
	t.assert_true(state.unit_order.has("rein_ambush"))
	t.assert_null(state.get_unit("rein_enemy_1"), "Phase-filtered entry must not trigger on player phase")
	var triggered_after2: Array = state.serialize_snapshot().get("triggered_reinforcements", []) as Array
	t.assert_eq(triggered_after2.size(), 1)
	t.assert_true(triggered_after2.has(1), "Entry index 1 (empty phase) should be marked triggered")

	# Player turn 2 -> enemy turn 2: phase "enemy" entry due; previously triggered entry not repeated.
	var res3: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res3.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 2)
	var rein_ev3: Dictionary = _find_event(res3["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(rein_ev3.is_empty(), "Enemy phase turn 2 reinforcement should spawn")
	t.assert_eq(int(rein_ev3.get("turn", 0)), 2)
	t.assert_eq(String(rein_ev3.get("faction", "")), "enemy")
	t.assert_eq(
		_string_array(rein_ev3.get("unit_ids", [])),
		["rein_enemy_1", "rein_enemy_2"],
		"Reinforcement unit_ids must preserve spawn order"
	)
	t.assert_eq(_count_event_type(res3["events"] as Array[Dictionary], "reinforcements_arrived"), 1)
	t.assert_not_null(state.get_unit("rein_enemy_1"))
	t.assert_not_null(state.get_unit("rein_enemy_2"))
	t.assert_eq(state.get_unit("rein_enemy_1").pos, Vector2i(4, 4))
	t.assert_eq(state.get_unit("rein_enemy_2").pos, Vector2i(4, 3))
	t.assert_eq(state.unit_order.size(), 5)
	var triggered_after3: Array = state.serialize_snapshot().get("triggered_reinforcements", []) as Array
	t.assert_eq(triggered_after3.size(), 2)
	t.assert_true(triggered_after3.has(0) and triggered_after3.has(1))
	var all_ids: Array = triggered_after3.duplicate()
	t.assert_eq(all_ids.size(), 2, "Entry must be tracked at most once")

	# Enemy turn 2 -> player turn 3: occupied preferred tile relocates to nearest free tile.
	var res4: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res4.get("ok", false)))
	t.assert_eq(state.get_turn_number(), 3)
	var rein_ev4: Dictionary = _find_event(res4["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(rein_ev4.is_empty(), "Turn 3 player reinforcement should spawn")
	t.assert_eq(_string_array(rein_ev4.get("unit_ids", [])), ["rein_reloc"])
	var reloc: UnitInstance = state.get_unit("rein_reloc")
	t.assert_not_null(reloc)
	t.assert_ne(reloc.pos, Vector2i(1, 1), "Occupied preferred tile must not be used")
	t.assert_true(state.grid.is_in_bounds(reloc.pos), "Relocated reinforcement must be in bounds")
	t.assert_eq(TacticalGrid.manhattan(reloc.pos, Vector2i(1, 1)), 1, "Nearest free tile should be used")
	t.assert_eq(state.get_unit_at(reloc.pos), reloc, "Relocated tile must not collide with another unit")

	# Player turn 3 -> enemy turn 3: all entries already triggered, no repeats.
	var res5: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res5.get("ok", false)))
	t.assert_eq(_count_event_type(res5["events"] as Array[Dictionary], "reinforcements_arrived"), 0)
	t.assert_eq(state.get_unit("rein_ambush").unit_id, "rein_ambush")
	t.assert_eq(state.unit_order.size(), 6)


func _test_reinforcements_snapshot_restore(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_reinf_main", 601)
	# Advance to turn 3 player phase to trigger all three entries.
	for _i: int in range(4):
		var res: Dictionary = state.execute(BattleCommand.end_phase())
		t.assert_true(bool(res.get("ok", false)))

	t.assert_not_null(state.get_unit("rein_ambush"))
	t.assert_not_null(state.get_unit("rein_enemy_1"))
	t.assert_not_null(state.get_unit("rein_enemy_2"))
	t.assert_not_null(state.get_unit("rein_reloc"))

	var snap: Dictionary = state.serialize_snapshot()
	var triggered_raw: Variant = snap.get("triggered_reinforcements", null)
	t.assert_true(triggered_raw is Array, "Snapshot must include triggered_reinforcements array")
	if triggered_raw is Array:
		var triggered_arr: Array = triggered_raw as Array
		t.assert_eq(triggered_arr.size(), 3)
		for idx: Variant in triggered_arr:
			t.assert_true(typeof(idx) == TYPE_INT, "triggered_reinforcements entries must be ints")

	var json_text: String = JSON.stringify(snap)
	var parsed: Variant = JSON.parse_string(json_text)
	t.assert_true(parsed is Dictionary)

	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(parsed as Dictionary)
	t.assert_eq(restored.unit_order, state.unit_order)
	t.assert_eq(
		JSON.stringify(restored.serialize_snapshot()),
		json_text,
		"Snapshot roundtrip via JSON must preserve units and triggered reinforcements"
	)
	# Advancing phases after restore must not re-trigger entries.
	var advance_res: Dictionary = restored.execute(BattleCommand.end_phase())
	t.assert_true(bool(advance_res.get("ok", false)))
	t.assert_eq(_count_event_type(advance_res["events"] as Array[Dictionary], "reinforcements_arrived"), 0)
	t.assert_eq(restored.get_unit("rein_ambush").unit_id, "rein_ambush")

	# Backward compatibility: snapshot missing triggered_reinforcements defaults to [].
	var legacy_snap: Dictionary = state.serialize_snapshot()
	legacy_snap.erase("triggered_reinforcements")
	var legacy_restored: BattleState = BattleState.new()
	legacy_restored.registry = reg
	legacy_restored.restore_snapshot(legacy_snap)
	var legacy_triggered: Variant = legacy_restored.serialize_snapshot().get("triggered_reinforcements", null)
	t.assert_true(legacy_triggered is Array)
	if legacy_triggered is Array:
		t.assert_empty(legacy_triggered as Array, "Missing snapshot key must restore as empty array")


func _test_reinforcements_rollback(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_reinf_main", 701)

	var res1: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res1.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	var res2: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res2.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_not_null(state.get_unit("rein_ambush"))
	t.assert_eq(
		(state.serialize_snapshot().get("triggered_reinforcements", []) as Array).size(),
		1
	)

	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_null(state.get_unit("rein_ambush"), "Rollback must remove spawned reinforcement units")
	t.assert_eq(
		(state.serialize_snapshot().get("triggered_reinforcements", []) as Array).size(),
		0,
		"Rollback must clear triggered reinforcement indices"
	)

	var replay_res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(replay_res.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 2)
	var rein_ev: Dictionary = _find_event(replay_res["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(rein_ev.is_empty(), "Reinforcement must trigger again after rollback")
	t.assert_eq(_string_array(rein_ev.get("unit_ids", [])), ["rein_ambush"])
	t.assert_not_null(state.get_unit("rein_ambush"))


func _test_reinforcements_deterministic_replay(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state_a: BattleState = BattleState.new()
	var state_b: BattleState = BattleState.new()
	state_a.setup(reg, "test_reinf_main", 801)
	state_b.setup(reg, "test_reinf_main", 801)

	t.assert_eq(
		JSON.stringify(state_a.serialize_snapshot()),
		JSON.stringify(state_b.serialize_snapshot()),
		"Same seed/setup must produce identical initial snapshots"
	)

	for step: int in range(4):
		var res_a: Dictionary = state_a.execute(BattleCommand.end_phase())
		var res_b: Dictionary = state_b.execute(BattleCommand.end_phase())
		t.assert_true(bool(res_a.get("ok", false)))
		t.assert_true(bool(res_b.get("ok", false)))
		t.assert_eq(
			JSON.stringify(res_a["events"]),
			JSON.stringify(res_b["events"]),
			"Reinforcement event stream must be deterministic at step %d" % (step + 1)
		)
		t.assert_eq(
			JSON.stringify(state_a.serialize_snapshot()),
			JSON.stringify(state_b.serialize_snapshot()),
			"Snapshots must match after step %d" % (step + 1)
		)


func _test_reinforcements_edge_placement_and_scheduler(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var edge_map: MapDef = MapDef.from_dict({
		"id": "test_reinf_edge",
		"name": "Reinforcement Edge Test",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 2 },
		],
		"objective": { "type": "rout", "label": "" },
		"reinforcements": [
			{
				"turn": 1,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "p_1",
						"character_id": "rowan",
						"faction": "player",
						"x": 0,
						"y": 0,
					},
					{
						"unit_id": "",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 0,
						"y": 0,
					},
					{
						"unit_id": "ood",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 99,
						"y": 99,
					},
					{
						"unit_id": "occup",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 1,
						"y": 1,
					},
				],
			},
		],
	})
	reg._maps[edge_map.id] = edge_map

	var state: BattleState = BattleState.new()
	state.setup(reg, edge_map.id, 901)
	t.assert_eq(state.get_unit("p_1").pos, Vector2i(1, 1), "Duplicate spawn must not overwrite existing unit")

	var res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res.get("ok", false)))
	var rein_ev: Dictionary = _find_event(res["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(rein_ev.is_empty())
	t.assert_eq(_string_array(rein_ev.get("unit_ids", [])), ["ood", "occup"])
	t.assert_eq(String(rein_ev.get("faction", "")), "enemy")
	t.assert_eq(int(rein_ev.get("turn", 0)), 1)
	t.assert_eq(state.get_unit("p_1").pos, Vector2i(1, 1))

	var oob_unit: UnitInstance = state.get_unit("ood")
	var occupied_unit: UnitInstance = state.get_unit("occup")
	t.assert_not_null(oob_unit)
	t.assert_not_null(occupied_unit)
	t.assert_true(state.grid.is_in_bounds(oob_unit.pos))
	t.assert_true(state.grid.is_in_bounds(occupied_unit.pos))
	t.assert_ne(occupied_unit.pos, Vector2i(1, 1))
	t.assert_ne(occupied_unit.pos, Vector2i(2, 2))
	t.assert_ne(oob_unit.pos, occupied_unit.pos)
	t.assert_eq(state.get_unit_at(occupied_unit.pos), occupied_unit)
	t.assert_eq(state.get_unit_at(oob_unit.pos), oob_unit)

	# Newly spawned enemies can act in the current enemy phase, and scheduler
	# waits for all of them before advancing and never lets one act twice.
	t.assert_true(state.can_unit_act("e_1"))
	t.assert_true(state.can_unit_act("ood"))
	t.assert_true(state.can_unit_act("occup"))
	var wait_e1: Dictionary = state.execute(BattleCommand.wait("e_1"))
	t.assert_true(bool(wait_e1.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	var wait_ood: Dictionary = state.execute(BattleCommand.wait("ood"))
	t.assert_true(bool(wait_ood.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy", "Scheduler must still wait for occup")
	var wait_occup: Dictionary = state.execute(BattleCommand.wait("occup"))
	t.assert_true(bool(wait_occup.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player", "Phase advances after all spawned enemies act")
	t.assert_eq(state.get_turn_number(), 2)
	var repeat_wait: Dictionary = state.execute(BattleCommand.wait("occup"))
	t.assert_false(bool(repeat_wait.get("ok", true)), "A reinforcement must not act twice in one phase")


func _test_reinforcements_current_phase_actions(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_reinf_phase", 951)

	var res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(res.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)
	var rein_ev: Dictionary = _find_event(res["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(rein_ev.is_empty())
	t.assert_eq(_string_array(rein_ev.get("unit_ids", [])), ["phase_rein_1"])
	var spawned: UnitInstance = state.get_unit("phase_rein_1")
	t.assert_not_null(spawned)
	t.assert_true(spawned.alive)
	t.assert_true(state.can_unit_act("phase_rein_1"), "Spawned enemy must be able to act in current enemy phase")

	var first_wait: Dictionary = state.execute(BattleCommand.wait("phase_rein_1"))
	t.assert_true(bool(first_wait.get("ok", false)))
	t.assert_false(state.can_unit_act("phase_rein_1"), "Spawned enemy must not act twice")
	var second_wait: Dictionary = state.execute(BattleCommand.wait("phase_rein_1"))
	t.assert_false(bool(second_wait.get("ok", true)))


func _test_reinforcements_retry_after_blocked_spawn(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_reinf_retry", 952)
	t.assert_null(state.get_unit("retry_rein_1"))

	# Enemy phase turn 1: all 2x2 tiles are occupied, so the spawn fails.
	var first_attempt: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(first_attempt.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(
		_count_event_type(first_attempt["events"] as Array[Dictionary], "reinforcements_arrived"),
		0,
		"Empty spawn attempt must not emit reinforcements_arrived"
	)
	t.assert_null(state.get_unit("retry_rein_1"), "Blocked spawn must not create a unit")
	var after_fail_snap: Dictionary = state.serialize_snapshot()
	var triggered_after_fail: Variant = after_fail_snap.get("triggered_reinforcements", null)
	t.assert_true(triggered_after_fail is Array)
	if triggered_after_fail is Array:
		t.assert_empty(
			triggered_after_fail as Array,
			"Entry that spawned zero units must remain untriggered"
		)
	var restored_after_fail: BattleState = BattleState.new()
	restored_after_fail.registry = reg
	restored_after_fail.restore_snapshot(after_fail_snap)
	t.assert_null(restored_after_fail.get_unit("retry_rein_1"))

	# Free the preferred tile, then return to a later matching enemy phase.
	var blocker: UnitInstance = state.get_unit("e_3")
	blocker.hp = 0
	blocker.alive = false
	var enemy_to_player: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(enemy_to_player.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 2)
	var player_to_enemy: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(player_to_enemy.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 2)
	var rein_ev: Dictionary = _find_event(
		player_to_enemy["events"] as Array[Dictionary],
		"reinforcements_arrived"
	)
	t.assert_false(rein_ev.is_empty(), "Untriggered entry should retry and spawn once space is free")
	t.assert_eq(_string_array(rein_ev.get("unit_ids", [])), ["retry_rein_1"])
	t.assert_eq(int(rein_ev.get("turn", 0)), 2)
	var spawned: UnitInstance = state.get_unit("retry_rein_1")
	t.assert_not_null(spawned)
	t.assert_eq(spawned.pos, Vector2i(1, 1))
	var triggered_after_retry: Array = state.serialize_snapshot().get("triggered_reinforcements", []) as Array
	t.assert_eq(triggered_after_retry.size(), 1)
	t.assert_true(triggered_after_retry.has(0))

	# Once successfully spawned, later matching phases must not spawn it again.
	var end_enemy_turn2: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_enemy_turn2.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 3)
	var enemy_turn3: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(enemy_turn3.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 3)
	t.assert_eq(
		_count_event_type(enemy_turn3["events"] as Array[Dictionary], "reinforcements_arrived"),
		0,
		"Successfully triggered entry must not spawn again"
	)
	t.assert_eq(state.get_unit("retry_rein_1").unit_id, "retry_rein_1")


func _test_all_maps_summary_shape(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_ids: PackedStringArray = reg.list_ids("maps")
	t.assert_gt(float(map_ids.size()), 0.0)
	for map_id: String in map_ids:
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def)
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 1337)
		var summary: Dictionary = state.get_objective_summary()
		t.assert_eq(summary.size(), 4, "Map '%s' summary must have exactly 4 keys" % map_id)
		var obj_type: String = String(summary.get("type", ""))
		t.assert_true(
			obj_type == "rout" or obj_type == "defeat_boss" or obj_type == "survive_turns" or obj_type == "seize",
			"Map '%s' summary has unsupported type '%s'" % [map_id, obj_type]
		)
		if map_def != null:
			var expected_type: String = String(map_def.objective.get("type", "rout"))
			if expected_type == "":
				expected_type = "rout"
			t.assert_eq(obj_type, expected_type, "Map '%s' summary type must match MapDef objective" % map_id)
			var expected_label: String = String(map_def.objective.get("label", ""))
			if expected_label != "":
				t.assert_eq(
					String(summary.get("label", "")),
					expected_label,
					"Map '%s' summary must use objective label" % map_id
				)
		t.assert_true(String(summary.get("label", "")) != "", "Map '%s' label must be non-empty" % map_id)
		t.assert_true(String(summary.get("progress", "")) != "", "Map '%s' progress must be non-empty" % map_id)
		var living_hostiles: int = 0
		for unit: UnitInstance in state.get_all_units(true):
			if BattleState.are_factions_hostile(unit.faction, "player"):
				living_hostiles += 1
		var expected_completed: bool = obj_type == "rout" and living_hostiles == 0
		t.assert_eq(
			bool(summary.get("completed", not expected_completed)),
			expected_completed,
			"Map '%s' initial completed flag should match objective state" % map_id
		)


func _test_reinforcements_protected_when_faction_wiped(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errs: Array[String] = reg.load_all()
	t.assert_empty(errs, "All packs should load cleanly for trial_last_stand wave check")
	var state: BattleState = BattleState.new()
	state.setup(reg, "trial_last_stand", 777)

	# Clear all enemies before Turn 1 enemy phase; Turn 1 wave must still spawn!
	for e: UnitInstance in state.get_faction_units("enemy", true):
		e.alive = false
	var r1: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(r1.get("ok", false)))
	t.assert_eq(state.get_current_faction(), "enemy", "Enemy phase must NOT be skipped when Turn 1 wave is due")
	t.assert_eq(_count_event_type(r1["events"] as Array[Dictionary], "reinforcements_arrived"), 1, "Turn 1 enemy wave must spawn even with 0 living enemies")
	t.assert_gt(state.get_faction_units("enemy", true).size(), 0, "Turn 1 reinforcement enemies must be alive")

	# Advance to Turn 2, wipe all enemies again -> Turn 2 wave spawns, then wipe before Turn 3 -> Turn 3 wave (3 units) MUST spawn!
	state.execute(BattleCommand.end_phase()) # enemy -> player T2
	for e: UnitInstance in state.get_faction_units("enemy", true):
		e.alive = false
	var r2: Dictionary = state.execute(BattleCommand.end_phase()) # player T2 -> enemy T2
	t.assert_eq(_count_event_type(r2["events"] as Array[Dictionary], "reinforcements_arrived"), 1, "Turn 2 enemy wave must spawn")

	state.execute(BattleCommand.end_phase()) # enemy T2 -> player T3
	for e: UnitInstance in state.get_faction_units("enemy", true):
		e.alive = false
	var r3: Dictionary = state.execute(BattleCommand.end_phase()) # player T3 -> enemy T3
	t.assert_eq(state.get_current_faction(), "enemy", "Turn 3 enemy phase must NOT be skipped when Wave 3 is due")
	var wave3_ev: Dictionary = _find_event(r3["events"] as Array[Dictionary], "reinforcements_arrived")
	t.assert_false(wave3_ev.is_empty(), "trial_last_stand Wave 3 must arrive even if all earlier enemies were cleared")
	t.assert_eq(_string_array(wave3_ev.get("unit_ids", [])).size(), 3, "Wave 3 must spawn all 3 units")


func _find_event(events: Array[Dictionary], event_type: String) -> Dictionary:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			return ev
	return {}


func _count_event_type(events: Array[Dictionary], event_type: String) -> int:
	var count: int = 0
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			count += 1
	return count


func _string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for entry: Variant in (raw as Array):
			out.append(String(entry))
	return out


func _write_json(path: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()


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
