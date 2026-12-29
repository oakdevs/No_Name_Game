extends RefCounted
## Headless unit tests for Wave 2 Core Simulation upgrades:
## - Item Weight & Encumbrance (AS and MOV penalties)
## - Unit XP & Deterministic Leveling
## - Destructible & Interactive Terrain Attacks, Collateral Combat Impact, Hazard Burn, AI Avoidance
## - Snapshot Rollback & SaveManager Round-Trip Persistence

const TEST_SAVE_PATH: String = "user://test_wave2_saves/wave2_suspend.json"
const TEST_SAVE_DIR: String = "user://test_wave2_saves"


func run_tests(t: TestContext) -> void:
	_cleanup_dir(TEST_SAVE_DIR)
	t.run_case("weight_and_encumbrance_as_and_mov_penalties", func() -> void:
		_test_weight_and_encumbrance(t)
	)
	t.run_case("unit_xp_level_up_stats_and_serialization", func() -> void:
		_test_unit_xp_and_leveling(t)
	)
	t.run_case("direct_terrain_attacks_wall_forest_and_bridge", func() -> void:
		_test_direct_terrain_attacks(t)
	)
	t.run_case("collateral_fire_combat_ignites_forest", func() -> void:
		_test_collateral_fire_combat(t)
	)
	t.run_case("burning_forest_phase_damage_and_ai_avoidance", func() -> void:
		_test_hazard_damage_and_ai_avoidance(t)
	)
	t.run_case("rollback_and_save_manager_restore_terrain_and_xp", func() -> void:
		_test_rollback_and_save_roundtrip(t)
	)
	_cleanup_dir(TEST_SAVE_DIR)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	return reg


func _make_custom_battle_state(
	reg: DataRegistry,
	map_id: String,
	tiles: Array[Dictionary],
	spawns: Array[Dictionary],
	rng_seed: int = 1337
) -> BattleState:
	var map_def: MapDef = MapDef.from_dict({
		"id": map_id,
		"name": "Wave 2 Test Map",
		"width": 10,
		"height": 10,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": spawns,
	})
	reg._maps[map_id] = map_def
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, rng_seed)
	return state


func _test_weight_and_encumbrance(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_weight_map",
		[],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 2, "y": 5 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 5 },
		]
	)

	var rowan: UnitInstance = state.get_unit("p_rowan")
	var brigand: UnitInstance = state.get_unit("e_brig")
	t.assert_not_null(rowan)
	t.assert_not_null(brigand)

	# Baseline Rowan: CON 8, carry_cap = 4 + 8*2 = 20, base MOV = 5.
	# Equipped: iron_sword(5) + iron_ring(2) = 7 <= 8.
	# Bag: steel_sword(8) + vulnerary(1) = 9. Effective load = 7 + 4.5 = 11.5 <= 20.
	t.assert_eq(rowan.get_equipped_weight(reg), 7)
	t.assert_eq(rowan.get_bag_weight(reg), 9)
	t.assert_eq(rowan.get_total_weight(reg), 16)
	t.assert_eq(rowan.get_effective_load(reg), 11.5)
	t.assert_eq(rowan.get_carry_capacity(reg), 20)
	t.assert_false(rowan.is_encumbered(reg))
	t.assert_eq(rowan.get_weight_speed_penalty(reg), 0)
	t.assert_eq(rowan.get_effective_mov(reg), 5)

	var fc_base: CombatForecast = state.get_combat_forecast("p_rowan", "e_brig")
	t.assert_eq(fc_base.attacker_as, 8, "Unpenalized Rowan AS should be 8")
	t.assert_eq(fc_base.defender_as, 6, "Unpenalized Brigand AS should be 6")
	var fc_dict: Dictionary = fc_base.to_dict()
	t.assert_eq(int(fc_dict["attacker_as"]), 8)
	t.assert_eq(int(fc_dict["defender_as"]), 6)

	# Swap Rowan to steel_sword (wt 8) while keeping iron_ring (wt 2):
	# Equipped weight = 10 > CON 8 -> equip_over = 2, carry_over = 0 -> AS drops 8 -> 6!
	var swap_res: Dictionary = state.execute(BattleCommand.equip_weapon("p_rowan", 0))
	t.assert_true(bool(swap_res["ok"]))
	t.assert_eq(rowan.get_equipped_weight(reg), 10)
	t.assert_eq(rowan.get_weight_speed_penalty(reg), 2)
	var fc_heavy_equip: CombatForecast = state.get_combat_forecast("p_rowan", "e_brig")
	t.assert_eq(fc_heavy_equip.attacker_as, 6, "Equipped weapon+accessory > CON must penalize AS")

	# Overload Rowan's bag with heavy hand_axes (wt 10 each) to exceed carry_capacity (20):
	# Currently equipped = 10, bag = iron_sword(5) + vulnerary(1) = 6.
	# Adding 2x hand_axe (+20 bag weight -> bag = 26 -> load = 10 + 13 = 23 > 20 -> carry_over = 3).
	var hand_axe_def: ItemDef = reg.get_item_def("hand_axe")
	rowan.bag.append(ItemInstance.from_def(hand_axe_def, "heavy_1"))
	rowan.bag.append(ItemInstance.from_def(hand_axe_def, "heavy_2"))
	t.assert_eq(rowan.get_bag_weight(reg), 26)
	t.assert_eq(rowan.get_effective_load(reg), 23.0)
	t.assert_true(rowan.is_encumbered(reg), "Load 23.0 > capacity 20 must set is_encumbered")
	t.assert_eq(rowan.get_weight_speed_penalty(reg), 5, "equip_over(2) + carry_over(3) == 5")
	t.assert_eq(rowan.get_effective_mov(reg), 4, "Encumbrance reduces MOV from 5 to 4")

	var fc_encumbered: CombatForecast = state.get_combat_forecast("p_rowan", "e_brig")
	t.assert_eq(fc_encumbered.attacker_as, 3, "AS should be 8 - 5 = 3 when encumbered")

	# Verify pathfinding & BattleState.get_reachable_tiles respect effective MOV = 4
	var reachable: Dictionary = state.get_reachable_tiles("p_rowan")
	t.assert_true(reachable.has(Vector2i(2, 1)), "Distance 4 tile should be reachable with effective MOV 4")
	t.assert_false(reachable.has(Vector2i(2, 0)), "Distance 5 tile must NOT be reachable when encumbered to MOV 4")
	var over_path: Array[Vector2i] = [
		Vector2i(2, 5), Vector2i(2, 4), Vector2i(2, 3), Vector2i(2, 2), Vector2i(2, 1), Vector2i(2, 0)
	]
	var move_val: Dictionary = state.validate_command(BattleCommand.move("p_rowan", over_path))
	t.assert_false(bool(move_val["ok"]), "Move beyond encumbered MOV must be rejected")


func _test_unit_xp_and_leveling(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var rowan_a: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p_rowan",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)
	var rowan_b: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p_rowan",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)

	var stats_before: Dictionary = rowan_a.get_effective_stats(reg)
	var max_hp_before: int = rowan_a.get_max_hp(reg)

	# Non-positive XP does nothing
	var zero_res: Dictionary = rowan_a.award_xp(0, reg, null)
	t.assert_false(bool(zero_res["leveled_up"]))
	t.assert_eq(rowan_a.level, 1)
	t.assert_eq(rowan_a.xp, 0)

	# Award 60 XP (no level up yet)
	var partial_res: Dictionary = rowan_a.award_xp(60, reg, null)
	t.assert_eq(int(partial_res["gained"]), 60)
	t.assert_eq(int(partial_res["xp_before"]), 0)
	t.assert_eq(int(partial_res["xp_after"]), 60)
	t.assert_false(bool(partial_res["leveled_up"]))
	t.assert_eq(rowan_a.level, 1)

	# Award 65 more XP -> crosses 100 -> Level 2 with 25 XP remaining!
	var lvl_res_a: Dictionary = rowan_a.award_xp(65, reg, null)
	t.assert_true(bool(lvl_res_a["leveled_up"]), "Crossing 100 XP must trigger level up")
	t.assert_eq(int(lvl_res_a["level_before"]), 1)
	t.assert_eq(int(lvl_res_a["level_after"]), 2)
	t.assert_eq(int(lvl_res_a["xp_after"]), 25)
	t.assert_eq(rowan_a.level, 2)
	t.assert_eq(rowan_a.xp, 25)

	var gains_a: Dictionary = lvl_res_a["stat_gains"] as Dictionary
	var gain_count: int = 0
	for k: Variant in gains_a.keys():
		gain_count += int(gains_a[k])
	t.assert_gte(float(gain_count), 2.0, "Level-up must guarantee at least 2 stat gains")

	# Verify deterministic fallback (rng == null) reproduces identical gains for rowan_b
	rowan_b.award_xp(125, reg, null)
	t.assert_eq(rowan_b.level, rowan_a.level)
	t.assert_eq(rowan_b.xp, rowan_a.xp)
	t.assert_eq(rowan_b.level_bonus_stats, rowan_a.level_bonus_stats, "Null-RNG leveling must be deterministic")

	# Verify level_bonus_stats are applied in get_effective_stats() and HP increases if hp gained
	var stats_after: Dictionary = rowan_a.get_effective_stats(reg)
	for k: Variant in gains_a.keys():
		var sk: String = String(k)
		t.assert_eq(
			int(stats_after[sk]),
			int(stats_before[sk]) + int(gains_a[k]),
			"Effective stat '%s' must include level_bonus_stats" % sk
		)
	var hp_gain: int = int(gains_a.get("hp", 0))
	t.assert_eq(rowan_a.get_max_hp(reg), max_hp_before + hp_gain)
	t.assert_eq(rowan_a.hp, max_hp_before + hp_gain)

	# Verify serialization round-trip preserves level, xp, and level_bonus_stats
	var ser: Dictionary = rowan_a.serialize()
	var restored: UnitInstance = UnitInstance.deserialize(ser)
	t.assert_eq(restored.level, rowan_a.level)
	t.assert_eq(restored.xp, rowan_a.xp)
	t.assert_eq(restored.level_bonus_stats, rowan_a.level_bonus_stats)
	t.assert_eq(restored.get_effective_stats(reg), rowan_a.get_effective_stats(reg))

	# Verify combat resolve emits xp_gained and unit_leveled_up when crossing 100 XP
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_xp_combat_map",
		[],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "e_weak", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 2 },
		],
		777
	)
	var fighter: UnitInstance = state.get_unit("p_rowan")
	var target: UnitInstance = state.get_unit("e_weak")
	fighter.xp = 85
	target.hp = 5 # Guaranteed kill -> 20 + 35 = 55 XP -> 85 + 55 = 140 -> Level 2, 40 XP
	var atk_res: Dictionary = state.execute(BattleCommand.attack("p_rowan", "e_weak"))
	t.assert_true(bool(atk_res["ok"]))
	t.assert_eq(fighter.level, 2)
	t.assert_eq(fighter.xp, 40)

	var found_xp_ev: bool = false
	var found_lvl_ev: bool = false
	for ev: Dictionary in (atk_res["events"] as Array[Dictionary]):
		if String(ev["type"]) == "xp_gained" and String(ev["unit_id"]) == "p_rowan":
			found_xp_ev = true
			t.assert_eq(int(ev["gained"]), 55)
			t.assert_true(bool(ev["leveled_up"]))
		elif String(ev["type"]) == "unit_leveled_up" and String(ev["unit_id"]) == "p_rowan":
			found_lvl_ev = true
			t.assert_eq(int(ev["old_level"]), 1)
			t.assert_eq(int(ev["new_level"]), 2)
	t.assert_true(found_xp_ev, "Combat must emit xp_gained")
	t.assert_true(found_lvl_ev, "Level-up in combat must emit unit_leveled_up")


func _test_direct_terrain_attacks(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_terrain_attack_map",
		[
			# Vertical wall at x=3 blocking (4,2) except via cracked_wall at (3,2)
			{ "x": 3, "y": 0, "terrain": "water" },
			{ "x": 3, "y": 1, "terrain": "water" },
			{ "x": 3, "y": 2, "terrain": "cracked_wall" },
			{ "x": 3, "y": 3, "terrain": "water" },
			{ "x": 3, "y": 4, "terrain": "water" },
			{ "x": 3, "y": 5, "terrain": "water" },
			{ "x": 3, "y": 6, "terrain": "water" },
			{ "x": 3, "y": 7, "terrain": "water" },
			{ "x": 3, "y": 8, "terrain": "water" },
			{ "x": 3, "y": 9, "terrain": "water" },
			# Forest near Maren at (1, 6)
			{ "x": 2, "y": 6, "terrain": "forest" },
			# Empty bridge at (6, 2) and occupied bridge at (6, 5)
			{ "x": 6, "y": 2, "terrain": "bridge" },
			{ "x": 6, "y": 5, "terrain": "bridge" },
		],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_maren", "character_id": "maren", "faction": "player", "x": 1, "y": 6 },
			{ "unit_id": "p_breaker", "character_id": "rowan", "faction": "player", "x": 5, "y": 2 },
			{ "unit_id": "p_guard_atk", "character_id": "rowan", "faction": "player", "x": 5, "y": 5 },
			{ "unit_id": "e_standing", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 5 },
		]
	)

	# Give p_breaker and p_guard_atk armorslayer (siege tag: 1.5x vs bridge/cracked_wall, +3 terrain_damage_bonus)
	# Rowan STR 8 + armorslayer 7 + bonus 3 = 18 * 1.5 = 27 >= bridge HP(20) & cracked_wall HP(15)
	var slayer_def: ItemDef = reg.get_item_def("armorslayer")
	state.get_unit("p_rowan").equipment["weapon"] = ItemInstance.from_def(slayer_def, "slayer_1")
	state.get_unit("p_breaker").equipment["weapon"] = ItemInstance.from_def(slayer_def, "slayer_2")
	state.get_unit("p_guard_atk").equipment["weapon"] = ItemInstance.from_def(slayer_def, "slayer_3")

	# 1. Before breaking cracked_wall at (3,2), Rowan cannot reach (4,2)
	t.assert_false(state.get_reachable_tiles("p_rowan").has(Vector2i(4, 2)), "Cracked wall blocks infantry")
	var targetable_rowan: Array[Vector2i] = state.get_attackable_terrain_tiles("p_rowan")
	t.assert_true(targetable_rowan.has(Vector2i(3, 2)), "Adjacent cracked_wall should be targetable")

	var wall_prev: Dictionary = state.get_terrain_attack_preview("p_rowan", Vector2i(3, 2))
	t.assert_true(bool(wall_prev["ok"]))
	t.assert_true(bool(wall_prev["will_transform"]))
	t.assert_eq(String(wall_prev["to_terrain_id"]), "rubble")

	# Verify BattleCommand.attack_terrain serialize/deserialize round-trip
	var wall_cmd: BattleCommand = BattleCommand.attack_terrain("p_rowan", Vector2i(3, 2))
	var wall_cmd_rt: BattleCommand = BattleCommand.deserialize(wall_cmd.serialize())
	t.assert_eq(wall_cmd_rt.type, "attack_terrain")
	t.assert_eq(wall_cmd_rt.payload["target_pos"], Vector2i(3, 2))

	var wall_res: Dictionary = state.execute(wall_cmd_rt)
	t.assert_true(bool(wall_res["ok"]), "Breaking cracked_wall should succeed: %s" % String(wall_res["error"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(3, 2)), "rubble", "Cracked wall should become rubble")
	t.assert_eq(state.get_unit("p_rowan").xp, CombatResolver.TERRAIN_ATTACK_UNIT_XP)
	t.assert_eq(int(state.get_unit("p_rowan").job_xp["vanguard"]), CombatResolver.TERRAIN_ATTACK_JOB_XP)
	t.assert_eq(state.get_unit("p_rowan").get_equipped_weapon().uses, 17, "Terrain attack consumes 1 durability")

	# After breaking cracked_wall, infantry can now path through (3,2) to (4,2)!
	state.get_unit("p_rowan").has_moved = false
	t.assert_true(state.get_reachable_tiles("p_rowan").has(Vector2i(4, 2)), "Rubble should unlock infantry pathing")

	# 2. Maren ignites forest at (2,6) -> burning_forest instantly with fire_tome
	var fire_prev: Dictionary = state.get_terrain_attack_preview("p_maren", Vector2i(2, 6))
	t.assert_true(bool(fire_prev["ok"]))
	t.assert_true(bool(fire_prev["instant_trigger"]), "Fire tome vs forest must be instant_trigger")
	t.assert_eq(String(fire_prev["to_terrain_id"]), "burning_forest")

	var fire_res: Dictionary = state.execute(BattleCommand.attack_terrain("p_maren", Vector2i(2, 6)))
	t.assert_true(bool(fire_res["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(2, 6)), "burning_forest")

	# 3. Collapse empty bridge at (6,2) -> water
	var bridge_res: Dictionary = state.execute(BattleCommand.attack_terrain("p_breaker", Vector2i(6, 2)))
	t.assert_true(bool(bridge_res["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(6, 2)), "water")
	t.assert_eq(state.grid.get_move_cost(Vector2i(6, 2), "infantry"), -1, "Collapsed bridge water blocks infantry")

	# 4. Block collapsing occupied bridge at (6,5) under infantry enemy
	var occ_val: Dictionary = state.validate_command(BattleCommand.attack_terrain("p_guard_atk", Vector2i(6, 5)))
	t.assert_false(bool(occ_val["ok"]), "Collapsing bridge under occupying infantry must be rejected")
	t.assert_eq(String(occ_val["error"]), "Cannot collapse terrain under occupying unit.")
	var guard_tiles: Array[Vector2i] = state.get_attackable_terrain_tiles("p_guard_atk")
	t.assert_false(guard_tiles.has(Vector2i(6, 5)), "Blocked occupied bridge must not appear in attackable terrain tiles")


func _test_collateral_fire_combat(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_collateral_fire_map",
		[
			{ "x": 4, "y": 4, "terrain": "forest" },
		],
		[
			{ "unit_id": "p_maren", "character_id": "maren", "faction": "player", "x": 2, "y": 4 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
		],
		42
	)

	t.assert_eq(state.grid.get_terrain_id(Vector2i(4, 4)), "forest")
	var atk_res: Dictionary = state.execute(BattleCommand.attack("p_maren", "e_brig"))
	t.assert_true(bool(atk_res["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(4, 4)), "burning_forest", "Fire tome combat hit should ignite defender's forest")

	var found_impact: bool = false
	for ev: Dictionary in (atk_res["events"] as Array[Dictionary]):
		if String(ev["type"]) == "terrain_changed" and String(ev.get("reason", "")) == "combat_impact":
			found_impact = true
			t.assert_eq(ev["pos"], Vector2i(4, 4))
			t.assert_eq(String(ev["from_terrain"]), "forest")
			t.assert_eq(String(ev["to_terrain"]), "burning_forest")
			t.assert_eq(String(ev["weapon_id"]), "fire_tome")
	t.assert_true(found_impact, "Collateral fire hit must emit terrain_changed with reason combat_impact")


func _test_hazard_damage_and_ai_avoidance(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_hazard_map",
		[
			{ "x": 4, "y": 4, "terrain": "burning_forest" },
			{ "x": 3, "y": 7, "terrain": "burning_forest" },
		],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_burn", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
			{ "unit_id": "e_low", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 7 },
		]
	)

	var e_burn: UnitInstance = state.get_unit("e_burn")
	var e_low: UnitInstance = state.get_unit("e_low")
	var hp_before: int = e_burn.hp
	e_low.hp = 2 # Must clamp to >= 1 HP on burn damage!

	# End player phase -> Enemy phase starts -> burning_forest deals -15% max HP damage!
	var end_res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_res["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")

	# Brigand max HP = 26 -> 15% of 26 = 3.9 -> roundi = 4
	t.assert_eq(e_burn.hp, hp_before - 4, "Burning forest should deal 15% max HP damage")
	t.assert_eq(e_low.hp, 1, "Hazard terrain damage must clamp unit HP >= 1")
	t.assert_true(e_low.alive, "Hazard terrain damage must not kill unit")

	var dmg_events: Array[Dictionary] = []
	for ev: Dictionary in (end_res["events"] as Array[Dictionary]):
		if String(ev["type"]) == "terrain_damage":
			dmg_events.append(ev)
	t.assert_eq(dmg_events.size(), 2, "Both units on burning_forest should emit terrain_damage")

	# AI avoidance test: enemy approaches player along a narrow corridor where the closest tile is burning_forest
	# but an adjacent safe plains tile is available.
	var ai_state: BattleState = _make_custom_battle_state(
		reg,
		"test_ai_hazard_map",
		[
			# Burning forest directly in front of enemy at max move range (5, 4)
			{ "x": 5, "y": 4, "terrain": "burning_forest" },
			{ "x": 4, "y": 4, "terrain": "burning_forest" },
			{ "x": 3, "y": 4, "terrain": "burning_forest" },
		],
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 0, "y": 4 },
			{ "unit_id": "e_ai", "character_id": "brigand_1", "faction": "enemy", "x": 8, "y": 4 },
		]
	)
	t.assert_true(bool(ai_state.execute(BattleCommand.end_phase())["ok"]))
	var plan: Array[BattleCommand] = AiController.decide_unit_actions(ai_state, "e_ai")
	t.assert_gt(float(plan.size()), 0.0)
	if plan[0].type == "move":
		var move_path: Array[Vector2i] = plan[0].payload["path"] as Array[Vector2i]
		var dest: Vector2i = move_path[move_path.size() - 1]
		t.assert_ne(
			ai_state.grid.get_terrain_id(dest),
			"burning_forest",
			"AI should avoid ending its approach on burning_forest hazard terrain"
		)


func _test_rollback_and_save_roundtrip(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_battle_state(
		reg,
		"test_rollback_wave2_map",
		[
			{ "x": 3, "y": 2, "terrain": "cracked_wall" },
			{ "x": 4, "y": 6, "terrain": "forest" },
		],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_maren", "character_id": "maren", "faction": "player", "x": 3, "y": 6 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 8, "y": 8 },
		],
		9001
	)

	var rowan: UnitInstance = state.get_unit("p_rowan")
	var maren: UnitInstance = state.get_unit("p_maren")
	rowan.xp = 95 # Attacking cracked_wall (+10 XP) will level Rowan up to Level 2!
	var orig_rowan_stats: Dictionary = rowan.get_effective_stats(reg)

	# 1. Rowan hits cracked_wall with iron_sword (STR 8 + might 5 = 13 dmg -> HP 15 -> 2, damaged but not destroyed!)
	var r1: Dictionary = state.execute(BattleCommand.attack_terrain("p_rowan", Vector2i(3, 2)))
	t.assert_true(bool(r1["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(3, 2)), "cracked_wall")
	t.assert_eq(state.grid.get_tile_hp(Vector2i(3, 2)), 2, "Wall should have 2 HP remaining")
	t.assert_eq(rowan.level, 2, "Rowan should have leveled up to Level 2")
	t.assert_eq(rowan.xp, 5)

	# 2. Maren ignites forest at (4,6) -> burning_forest
	var r2: Dictionary = state.execute(BattleCommand.attack_terrain("p_maren", Vector2i(4, 6)))
	t.assert_true(bool(r2["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(4, 6)), "burning_forest")
	t.assert_eq(maren.xp, 10)

	# 3. SaveManager suspend snapshot round-trip preserves damaged wall HP, burning forest, and Rowan's level/XP/bonuses!
	var save_err: Error = SaveManager.save_suspend(state.serialize_snapshot(), { "turn": 1 }, TEST_SAVE_PATH)
	t.assert_eq(save_err, OK)
	var loaded: Dictionary = SaveManager.load_suspend(TEST_SAVE_PATH)
	t.assert_true(bool(loaded["ok"]))

	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(loaded["snapshot"] as Dictionary)

	t.assert_eq(restored.grid.get_terrain_id(Vector2i(3, 2)), "cracked_wall")
	t.assert_eq(restored.grid.get_tile_hp(Vector2i(3, 2)), 2, "Restored grid must preserve partial tile HP")
	t.assert_eq(restored.grid.get_terrain_id(Vector2i(4, 6)), "burning_forest", "Restored grid must preserve burning_forest")
	var restored_rowan: UnitInstance = restored.get_unit("p_rowan")
	t.assert_eq(restored_rowan.level, 2)
	t.assert_eq(restored_rowan.xp, 5)
	t.assert_eq(restored_rowan.level_bonus_stats, rowan.level_bonus_stats)
	t.assert_eq(restored_rowan.get_effective_stats(reg), rowan.get_effective_stats(reg))

	# 4. Rollback 1 step -> forest restored, wall still damaged, Rowan still Level 2
	var rb1: Dictionary = state.rollback(1)
	t.assert_true(bool(rb1["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(4, 6)), "forest", "Rollback 1 must restore forest")
	t.assert_eq(state.grid.get_tile_hp(Vector2i(3, 2)), 2, "Wall damage still present after 1-step rollback")
	t.assert_eq(state.get_unit("p_maren").xp, 0)

	# 5. Rollback 1 more step -> wall HP restored to 15, Rowan back to Level 1 / 95 XP / original stats!
	var rb2: Dictionary = state.rollback(1)
	t.assert_true(bool(rb2["ok"]))
	t.assert_eq(state.grid.get_terrain_id(Vector2i(3, 2)), "cracked_wall")
	t.assert_eq(state.grid.get_tile_hp(Vector2i(3, 2)), 15, "Rollback 2 must restore full wall HP")
	var rb_rowan: UnitInstance = state.get_unit("p_rowan")
	t.assert_eq(rb_rowan.level, 1)
	t.assert_eq(rb_rowan.xp, 95)
	t.assert_empty(rb_rowan.level_bonus_stats)
	t.assert_eq(rb_rowan.get_effective_stats(reg), orig_rowan_stats)


func _cleanup_dir(dir_path: String) -> void:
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
			var child: String = abs_dir.path_join(entry)
			if dir.current_is_dir():
				_cleanup_dir(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
