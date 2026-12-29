extends RefCounted
## End-to-end tests for BattleCommand serialization, BattleState snapshot rollback,
## deterministic RNG replay, AiController turn loops, terrain healing, and suspend saves.


func run_tests(t: TestContext) -> void:
	t.run_case("command_serialize_deserialize_json_roundtrip", func() -> void: _test_command_serialization(t))
	t.run_case("move_attack_and_rollback_restores_exact_state_and_rng", func() -> void: _test_move_attack_rollback(t))
	t.run_case("player_to_enemy_ai_turn_loop_and_fort_heal", func() -> void: _test_full_turn_loop_and_ai(t))
	t.run_case("ai_ranged_preference_and_low_hp_self_heal", func() -> void: _test_ai_ranged_and_heal(t))
	t.run_case("ai_paths_around_river_to_bridge", func() -> void: _test_ai_river_bridge_routing(t))
	t.run_case("ai_paths_around_wall_to_opening", func() -> void: _test_ai_wall_opening_routing(t))
	t.run_case("ai_guard_profile_holds_post", func() -> void: _test_ai_guard_holds_post(t))
	t.run_case("ai_guard_last_unit_releases_and_approaches", func() -> void: _test_ai_guard_last_unit_releases(t))
	t.run_case("ai_seize_routes_allied_unit_onto_tile", func() -> void: _test_ai_seize_routes_allied_unit(t))
	t.run_case("suspend_save_snapshot_roundtrip_into_fresh_state", func() -> void: _test_suspend_save_roundtrip(t))
	t.run_case("battle_victory_detection_and_command_lockout", func() -> void: _test_battle_victory(t))
	t.run_case("turn_2_enemy_danger_zone_and_threat_tiles_preserve_full_range", func() -> void:
		_test_turn_2_danger_zone_and_threat_tiles(t)
	)
	t.run_case("turn_1_formation_swap_swaps_and_rolls_back_and_rejects_later", func() -> void:
		_test_turn_1_formation_swap(t)
	)
	t.run_case("phase_start_status_ticks_emit_poison_and_regen_and_expire", func() -> void:
		_test_phase_start_status_ticks(t)
	)
	t.run_case("healer_ai_heals_injured_ally", func() -> void: _test_healer_ai(t))
	t.run_case("used_rollback_stays_true_and_roundtrips_snapshot", func() -> void:
		_test_used_rollback_tracking(t)
	)
	t.run_case("campaign_roster_apply_export_and_permadeath_guard", func() -> void:
		_test_campaign_roster_helpers(t)
	)
	t.run_case("in_battle_support_bond_growth_snapshot_and_rollback", func() -> void:
		_test_support_bond_growth_and_rollback(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load cleanly")
	return reg


func _create_state(t: TestContext, rng_seed: int = 1337) -> BattleState:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", rng_seed)
	return state


func _extract_strikes(events: Array[Dictionary]) -> Array[Dictionary]:
	var strikes: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "combat_strike":
			strikes.append(ev)
	return strikes


func _test_command_serialization(t: TestContext) -> void:
	var path: Array[Vector2i] = [Vector2i(5, 7), Vector2i(5, 6), Vector2i(5, 5)]
	var commands: Array[BattleCommand] = [
		BattleCommand.move("player_1", path),
		BattleCommand.attack("player_1", "enemy_1"),
		BattleCommand.equip_weapon("player_1", 0),
		BattleCommand.unequip_gear("player_1", "accessory"),
		BattleCommand.equip_gear("player_1", "accessory", 2),
		BattleCommand.use_item("player_1", 1, "player_1"),
		BattleCommand.trade("player_1", "player_3", 0, 1),
		BattleCommand.assist("player_1", "shove", "player_2"),
		BattleCommand.wait("player_1"),
		BattleCommand.end_phase(),
	]

	for cmd: BattleCommand in commands:
		var raw: Dictionary = cmd.serialize()
		var json_text: String = JSON.stringify(raw)
		var parsed: Variant = JSON.parse_string(json_text)
		t.assert_true(parsed is Dictionary, "Serialized command must be valid JSON object")
		var restored: BattleCommand = BattleCommand.deserialize(parsed as Dictionary)
		t.assert_eq(restored.type, cmd.type)
		t.assert_eq(restored.actor_id, cmd.actor_id)
		if cmd.type == "move":
			var restored_path: Array[Vector2i] = restored.payload["path"] as Array[Vector2i]
			t.assert_eq(restored_path.size(), 3)
			t.assert_eq(restored_path[0], Vector2i(5, 7))
			t.assert_eq(restored_path[1], Vector2i(5, 6))
			t.assert_eq(restored_path[2], Vector2i(5, 5))
		elif cmd.type == "trade":
			t.assert_eq(int(restored.payload["give_index"]), 0)
			t.assert_eq(int(restored.payload["take_index"]), 1)
			t.assert_eq(String(restored.payload["partner_id"]), "player_3")
		elif cmd.type == "assist":
			t.assert_eq(String(restored.payload["assist_id"]), "shove")
			t.assert_eq(String(restored.payload["target_id"]), "player_2")


func _test_move_attack_rollback(t: TestContext) -> void:
	var state: BattleState = _create_state(t, 2026)
	var rowan: UnitInstance = state.get_unit("player_1")
	var brigand: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(rowan)
	t.assert_not_null(brigand)

	# Snapshot initial state before move & attack
	var orig_pos: Vector2i = rowan.pos
	var orig_rowan_hp: int = rowan.hp
	var orig_brigand_hp: int = brigand.hp
	var orig_rowan_uses: int = rowan.get_equipped_weapon().uses
	var orig_brigand_uses: int = brigand.get_equipped_weapon().uses
	var orig_rng: Dictionary = state.rng.serialize()
	var orig_turn: int = state.get_turn_number()

	# Invalid command before valid ones must NOT push undo snapshot
	var invalid_res: Dictionary = state.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_false(bool(invalid_res["ok"]), "Out-of-range attack should fail validation")
	t.assert_false(state.can_rollback(), "Failed command must not push undo snapshot")

	# Execute Move to (9, 7) adjacent to enemy_1 at (9, 6), then Attack
	var path: Array[Vector2i] = state.find_move_path("player_1", Vector2i(9, 7))
	t.assert_true(path.size() >= 2)
	var move_res1: Dictionary = state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res1["ok"]))
	t.assert_eq(rowan.pos, Vector2i(9, 7))
	t.assert_true(rowan.has_moved)
	t.assert_false(rowan.has_acted)

	var atk_res1: Dictionary = state.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_true(bool(atk_res1["ok"]))
	t.assert_true(rowan.has_acted)
	var strikes1: Array[Dictionary] = _extract_strikes(atk_res1["events"] as Array[Dictionary])
	t.assert_gt(strikes1.size(), 0, "Combat should emit at least one strike")

	var post_rowan_hp1: int = rowan.hp
	var post_brigand_hp1: int = brigand.hp
	var post_rowan_uses1: int = rowan.get_equipped_weapon().uses
	var post_rng1: Dictionary = state.rng.serialize()
	t.assert_ne(post_rng1, orig_rng, "Combat must advance BattleRng state")

	# Roll back 2 commands (attack + move)
	t.assert_true(state.can_rollback())
	var rb_res: Dictionary = state.rollback(2)
	t.assert_true(bool(rb_res["ok"]))
	var rb_events: Array[Dictionary] = rb_res["events"] as Array[Dictionary]
	t.assert_eq(String(rb_events[0].get("type", "")), "state_rolled_back")
	t.assert_eq(int(rb_events[0].get("steps", 0)), 2)

	# Re-fetch units after snapshot restore
	rowan = state.get_unit("player_1")
	brigand = state.get_unit("enemy_1")
	t.assert_eq(rowan.pos, orig_pos, "Rollback must restore exact unit position")
	t.assert_eq(rowan.hp, orig_rowan_hp, "Rollback must restore exact attacker HP")
	t.assert_eq(brigand.hp, orig_brigand_hp, "Rollback must restore exact defender HP")
	t.assert_eq(rowan.get_equipped_weapon().uses, orig_rowan_uses, "Rollback must restore weapon durability")
	t.assert_eq(brigand.get_equipped_weapon().uses, orig_brigand_uses)
	t.assert_false(rowan.has_moved, "Rollback must clear has_moved")
	t.assert_false(rowan.has_acted, "Rollback must clear has_acted")
	t.assert_eq(state.get_turn_number(), orig_turn)
	t.assert_eq(state.rng.serialize(), orig_rng, "Rollback must restore exact BattleRng seed & state")

	# Re-executing the exact same move + attack must yield identical RNG rolls and outcomes
	var move_res2: Dictionary = state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res2["ok"]))
	var atk_res2: Dictionary = state.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_true(bool(atk_res2["ok"]))

	var strikes2: Array[Dictionary] = _extract_strikes(atk_res2["events"] as Array[Dictionary])
	t.assert_eq(strikes2.size(), strikes1.size(), "Replayed combat must have identical strike count")
	for i: int in range(strikes1.size()):
		t.assert_eq(int(strikes2[i]["hit_roll"]), int(strikes1[i]["hit_roll"]), "Hit roll must match identically")
		t.assert_eq(int(strikes2[i]["crit_roll"]), int(strikes1[i]["crit_roll"]), "Crit roll must match identically")
		t.assert_eq(int(strikes2[i]["damage"]), int(strikes1[i]["damage"]), "Damage must match identically")
		t.assert_eq(int(strikes2[i]["target_hp_after"]), int(strikes1[i]["target_hp_after"]))

	t.assert_eq(rowan.hp, post_rowan_hp1)
	t.assert_eq(brigand.hp, post_brigand_hp1)
	t.assert_eq(rowan.get_equipped_weapon().uses, post_rowan_uses1)
	t.assert_eq(state.rng.serialize(), post_rng1)


func _test_full_turn_loop_and_ai(t: TestContext) -> void:
	var state: BattleState = _create_state(t, 777)
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(state.get_current_faction(), "player")

	# Danger zone query for enemy faction should be non-empty
	var danger: Array[Vector2i] = state.get_danger_zone("enemy")
	t.assert_gt(danger.size(), 0, "Enemy danger zone should contain threatened tiles")

	# Damage knight_boss (enemy_4) standing on the fort at (9, 2) to verify phase-start terrain heal
	var boss: UnitInstance = state.get_unit("enemy_4")
	t.assert_not_null(boss)
	t.assert_eq(boss.pos, Vector2i(9, 2))
	t.assert_eq(state.grid.get_terrain_id(boss.pos), "fort")
	var boss_max_hp: int = boss.get_max_hp(state.registry)
	boss.hp = boss_max_hp - 10
	var expected_heal: int = maxi(1, roundi(float(boss_max_hp) * 15.0 / 100.0))

	# All player units wait -> automatically advances to Turn 1 Enemy Phase and heals fort occupants
	var last_wait: Dictionary = {}
	for pu: UnitInstance in state.get_faction_units("player", true):
		last_wait = state.execute(BattleCommand.wait(pu.unit_id))
		t.assert_true(bool(last_wait["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 1)

	var transition_events: Array[Dictionary] = last_wait["events"] as Array[Dictionary]
	var found_heal: bool = false
	for ev: Dictionary in transition_events:
		if String(ev.get("type", "")) == "terrain_heal" and String(ev.get("unit_id", "")) == "enemy_4":
			found_heal = true
			t.assert_eq(int(ev.get("amount", 0)), expected_heal)
			t.assert_eq(int(ev.get("hp_after", 0)), boss_max_hp - 10 + expected_heal)
	t.assert_true(found_heal, "Fort terrain heal event should trigger at Enemy Phase start")
	t.assert_eq(boss.hp, boss_max_hp - 10 + expected_heal)

	# Execute deterministic AI turn for every living enemy unit
	var safety: int = 0
	while state.get_current_faction() == "enemy" and not state.battle_over and safety < 20:
		safety += 1
		var next_ai_id: String = ""
		for u: UnitInstance in state.get_faction_units("enemy", true):
			if state.can_unit_act(u.unit_id):
				next_ai_id = u.unit_id
				break
		if next_ai_id == "":
			break

		# Determinism check: calling decide_unit_actions twice yields identical serialized commands
		var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, next_ai_id)
		var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, next_ai_id)
		t.assert_eq(plan_a.size(), plan_b.size(), "AiController must be deterministic")
		for idx: int in range(plan_a.size()):
			t.assert_eq(plan_a[idx].serialize(), plan_b[idx].serialize())

		t.assert_gt(plan_a.size(), 0, "Active AI unit must produce at least one command")
		for cmd: BattleCommand in plan_a:
			var res: Dictionary = state.execute(cmd)
			t.assert_true(bool(res["ok"]), "AI command '%s' for '%s' failed: %s" % [
				cmd.type, next_ai_id, String(res["error"])
			])
			if state.battle_over or state.get_current_faction() != "enemy":
				break

	# Guard boss should remain stationed on fort (9, 2)
	t.assert_eq(boss.pos, Vector2i(9, 2), "Guard AI boss should hold its fort post when no target is in range")

	# Turn loop must cleanly wrap into Turn 2 Player Phase with reset action flags
	t.assert_false(state.battle_over)
	t.assert_eq(state.get_turn_number(), 2, "Should advance to Turn 2 after Enemy Phase finishes")
	t.assert_eq(state.get_current_faction(), "player")
	for pu: UnitInstance in state.get_faction_units("player", true):
		t.assert_false(pu.has_acted, "Living player units must reset has_acted on Turn 2")
		t.assert_false(pu.has_moved, "Living player units must reset has_moved on Turn 2")


func _test_ai_ranged_and_heal(t: TestContext) -> void:
	# 1. Low-HP AI with vulnerary and no enemies in attack range chooses use_item
	var state: BattleState = _create_state(t, 101)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")

	var cav: UnitInstance = state.get_unit("enemy_2")
	t.assert_not_null(cav)
	cav.pos = Vector2i(14, 3)  # Station on northern road out of player reach
	cav.bag.append(ItemInstance.from_def(state.registry.get_item_def("vulnerary"), "ai_vuln"))
	cav.hp = 5  # <= 40% max HP
	var heal_plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "enemy_2")
	t.assert_eq(heal_plan.size(), 1)
	t.assert_eq(heal_plan[0].type, "use_item", "Low-HP AI with no reachable target should drink vulnerary")
	t.assert_true(bool(state.execute(heal_plan[0])["ok"]))
	t.assert_eq(cav.hp, 17)

	# 2. Ranged archer AI prefers uncountered range-2 shot against a melee player unit
	var state2: BattleState = _create_state(t, 202)
	t.assert_true(bool(state2.execute(BattleCommand.end_phase())["ok"]))
	var archer: UnitInstance = state2.get_unit("enemy_3")
	var rowan: UnitInstance = state2.get_unit("player_1")
	var lyra: UnitInstance = state2.get_unit("player_2")
	# Place archer at (12, 5) plains so both rowan (melee, no counter at range 2) at (10, 5) road
	# and lyra (bow, counters at range 2) at (12, 3) plains are in attack reach with equal terrain bonuses.
	archer.pos = Vector2i(12, 5)
	rowan.pos = Vector2i(10, 5)
	lyra.pos = Vector2i(12, 3)

	var ranged_plan: Array[BattleCommand] = AiController.decide_unit_actions(state2, "enemy_3")
	t.assert_gt(ranged_plan.size(), 0)
	var last_cmd: BattleCommand = ranged_plan[ranged_plan.size() - 1]
	t.assert_eq(last_cmd.type, "attack")
	t.assert_eq(String(last_cmd.payload["target_id"]), "player_1", "Ranged AI should prefer uncountered melee target")


func _make_custom_state(
	reg: DataRegistry,
	map_id: String,
	width: int,
	height: int,
	tiles: Array[Dictionary],
	spawns: Array[Dictionary],
	rng_seed: int = 1337
) -> BattleState:
	var map_def: MapDef = MapDef.from_dict({
		"id": map_id,
		"name": "AI Routing Test Map",
		"width": width,
		"height": height,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": spawns,
	})
	reg._maps[map_id] = map_def
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, rng_seed)
	return state


func _test_ai_river_bridge_routing(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tiles: Array[Dictionary] = []
	# Vertical river at x=4 with a single bridge opening at (4, 5).
	for y: int in range(8):
		if y == 5:
			tiles.append({ "x": 4, "y": y, "terrain": "bridge" })
		else:
			tiles.append({ "x": 4, "y": y, "terrain": "water" })
	var state: BattleState = _make_custom_state(
		reg,
		"test_ai_river_bridge",
		10,
		8,
		tiles,
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 1, "y": 3 },
			{ "unit_id": "e_ai", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 3 },
		],
		311
	)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	var unit: UnitInstance = state.get_unit("e_ai")
	t.assert_not_null(unit)
	var ai_profile: String = unit.ai_profile
	t.assert_ne(ai_profile, "guard", "Regression unit should use aggressive approach AI")

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
	t.assert_gt(float(plan_a.size()), 0.0)
	t.assert_eq(plan_a.size(), plan_b.size(), "Path-aware AI decision must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())
	t.assert_eq(plan_a[0].type, "move", "AI should move toward the bridge instead of stalling")
	var path: Array[Vector2i] = plan_a[0].payload["path"] as Array[Vector2i]
	var dest: Vector2i = path[path.size() - 1]
	t.assert_eq(dest, Vector2i(4, 5), "AI should route onto the bridge opening")
	t.assert_true(path.has(Vector2i(4, 5)), "Move path should cross the bridge tile")
	t.assert_ne(state.grid.get_terrain_id(dest), "water")
	var move_res: Dictionary = state.execute(plan_a[0])
	t.assert_true(bool(move_res.get("ok", false)), "Path-aware move must execute cleanly")
	t.assert_eq(unit.pos, Vector2i(4, 5))


func _test_ai_wall_opening_routing(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tiles: Array[Dictionary] = []
	# Impassable wall at x=4, y=1..4 with an opening at (4, 0).
	for y: int in range(1, 5):
		tiles.append({ "x": 4, "y": y, "terrain": "cracked_wall" })
	var state: BattleState = _make_custom_state(
		reg,
		"test_ai_wall_opening",
		8,
		5,
		tiles,
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 1, "y": 4 },
			{ "unit_id": "e_ai", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 4 },
		],
		312
	)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	var unit: UnitInstance = state.get_unit("e_ai")
	t.assert_not_null(unit)

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
	t.assert_gt(float(plan_a.size()), 0.0)
	t.assert_eq(plan_a.size(), plan_b.size())
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())
	t.assert_eq(plan_a[0].type, "move", "AI should route toward the wall opening")
	var path: Array[Vector2i] = plan_a[0].payload["path"] as Array[Vector2i]
	var dest: Vector2i = path[path.size() - 1]
	t.assert_eq(dest, Vector2i(5, 0), "AI should move toward the opening instead of holding at the wall")
	t.assert_ne(state.grid.get_terrain_id(dest), "cracked_wall")
	var move_res: Dictionary = state.execute(plan_a[0])
	t.assert_true(bool(move_res.get("ok", false)))
	t.assert_eq(unit.pos, dest)

	# Next enemy turn the unit should cross through the opening rather than oscillate.
	t.assert_true(bool(state.execute(BattleCommand.wait("e_ai"))["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(state.get_turn_number(), 2)
	var next_plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
	t.assert_gt(float(next_plan.size()), 0.0)
	if next_plan[0].type == "move":
		var next_path: Array[Vector2i] = next_plan[0].payload["path"] as Array[Vector2i]
		var next_dest: Vector2i = next_path[next_path.size() - 1]
		t.assert_ne(next_dest, unit.pos, "AI should not stall on the same tile across turns")
		t.assert_true(
			next_dest.x <= 4,
			"Second turn should route through the wall opening to the west side, got %s" % str(next_dest)
		)


func _test_ai_guard_holds_post(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_state(
		reg,
		"test_ai_guard_post",
		10,
		6,
		[],
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 1, "y": 2 },
			{
				"unit_id": "e_guard",
				"character_id": "brigand_1",
				"faction": "enemy",
				"x": 7,
				"y": 2,
				"ai_profile": "guard",
			},
			{
				"unit_id": "e_partner",
				"character_id": "brigand_1",
				"faction": "enemy",
				"x": 9,
				"y": 5,
			},
		],
		313
	)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	var guard: UnitInstance = state.get_unit("e_guard")
	t.assert_not_null(guard)
	t.assert_eq(guard.ai_profile, "guard")
	var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_guard")
	t.assert_eq(plan.size(), 1)
	t.assert_eq(plan[0].type, "wait", "Guard AI must hold its post when no target is in range")
	t.assert_eq(guard.pos, Vector2i(7, 2), "Guard AI must not move from its post")


func _test_ai_guard_last_unit_releases(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_state(
		reg,
		"test_ai_guard_last",
		10,
		6,
		[],
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 1, "y": 2 },
			{
				"unit_id": "e_guard",
				"character_id": "brigand_1",
				"faction": "enemy",
				"x": 7,
				"y": 2,
				"ai_profile": "guard",
			},
		],
		314
	)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	var guard: UnitInstance = state.get_unit("e_guard")
	t.assert_not_null(guard)
	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_guard")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_guard")
	t.assert_gt(float(plan_a.size()), 0.0)
	t.assert_eq(plan_a.size(), plan_b.size(), "Released guard plan must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())
	t.assert_eq(
		plan_a[0].type,
		"move",
		"Guard that is the last living unit of its faction must approach instead of waiting"
	)
	var start_dist: int = TacticalGrid.manhattan(guard.pos, state.get_unit("p_target").pos)
	var move_res: Dictionary = state.execute(plan_a[0])
	t.assert_true(bool(move_res.get("ok", false)), "Released guard move must succeed")
	var end_dist: int = TacticalGrid.manhattan(guard.pos, state.get_unit("p_target").pos)
	t.assert_lt(float(end_dist), float(start_dist), "Released guard should close distance to hostile")


func _test_ai_seize_routes_allied_unit(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var seize_map: MapDef = MapDef.from_dict({
		"id": "test_ai_seize_ally",
		"name": "AI Seize Ally Test",
		"width": 6,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "ally", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_holder", "character_id": "rowan", "faction": "player", "x": 0, "y": 0 },
			{ "unit_id": "a_runner", "character_id": "rowan", "faction": "ally", "x": 2, "y": 1 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		"objective": { "type": "seize", "tile_x": 3, "tile_y": 1, "label": "Seize the gate" },
	})
	reg._maps[seize_map.id] = seize_map
	var state: BattleState = BattleState.new()
	state.setup(reg, seize_map.id, 315)
	t.assert_eq(state.get_objective_target_tile(), Vector2i(3, 1))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "ally")

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "a_runner")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "a_runner")
	t.assert_gt(float(plan_a.size()), 0.0)
	t.assert_eq(plan_a.size(), plan_b.size(), "Seize routing plan must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())
	t.assert_eq(plan_a[0].type, "move", "Allied AI should move onto reachable seize tile")
	var path: Array[Vector2i] = plan_a[0].payload["path"] as Array[Vector2i]
	t.assert_eq(path[path.size() - 1], Vector2i(3, 1))
	var move_res: Dictionary = state.execute(plan_a[0])
	t.assert_true(bool(move_res.get("ok", false)), "Seize move should execute")
	t.assert_eq(state.get_unit("a_runner").pos, Vector2i(3, 1))
	t.assert_true(state.battle_over, "Allied unit stepping onto seize tile must win")
	t.assert_eq(state.winner_faction, "player")
	var summary: Dictionary = state.get_objective_summary()
	t.assert_true(bool(summary.get("completed", false)))
	t.assert_eq(String(summary.get("progress", "")), "Tile secured")


func _test_suspend_save_roundtrip(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 9001)

	# Execute a sequence of commands to create non-trivial mid-battle state
	t.assert_true(bool(state.execute(BattleCommand.equip_weapon("player_1", 0))["ok"]))
	var path: Array[Vector2i] = state.find_move_path("player_1", Vector2i(9, 7))
	t.assert_true(bool(state.execute(BattleCommand.move("player_1", path))["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.attack("player_1", "enemy_1"))["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))

	# Serialize through JSON to verify complete JSON-safety for suspend saves
	var snap: Dictionary = state.serialize_snapshot()
	var json_str: String = JSON.stringify(snap)
	var parsed: Variant = JSON.parse_string(json_str)
	t.assert_true(parsed is Dictionary, "Snapshot must serialize to valid JSON")

	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(parsed as Dictionary)

	t.assert_eq(restored.map_id, state.map_id)
	t.assert_eq(restored.grid.width, state.grid.width)
	t.assert_eq(restored.grid.height, state.grid.height)
	t.assert_eq(restored.get_turn_number(), state.get_turn_number())
	t.assert_eq(restored.get_current_faction(), state.get_current_faction())
	t.assert_eq(restored.unit_order, state.unit_order)
	t.assert_eq(restored.command_log.size(), state.command_log.size())
	t.assert_eq(restored.rng.serialize(), state.rng.serialize())

	for uid: String in state.unit_order:
		var orig_u: UnitInstance = state.get_unit(uid)
		var copy_u: UnitInstance = restored.get_unit(uid)
		t.assert_not_null(copy_u)
		t.assert_eq(copy_u.pos, orig_u.pos)
		t.assert_eq(copy_u.hp, orig_u.hp)
		t.assert_eq(copy_u.alive, orig_u.alive)
		t.assert_eq(copy_u.has_acted, orig_u.has_acted)
		t.assert_eq(copy_u.has_moved, orig_u.has_moved)
		t.assert_eq(copy_u.job_xp, orig_u.job_xp)
		t.assert_eq(copy_u.get_equipped_weapon().item_id, orig_u.get_equipped_weapon().item_id)
		t.assert_eq(copy_u.get_equipped_weapon().uses, orig_u.get_equipped_weapon().uses)

	# Future RNG draws on original and restored must remain identical
	for _i: int in range(5):
		t.assert_eq(restored.rng.roll_100(), state.rng.roll_100())


func _test_battle_victory(t: TestContext) -> void:
	var state: BattleState = _create_state(t, 555)
	# Leave only enemy_1 alive at 1 HP adjacent to player_1
	for eu: UnitInstance in state.get_faction_units("enemy", true):
		if eu.unit_id != "enemy_1":
			eu.hp = 0
			eu.alive = false

	var rowan: UnitInstance = state.get_unit("player_1")
	var brigand: UnitInstance = state.get_unit("enemy_1")
	brigand.pos = Vector2i(9, 10)
	brigand.hp = 1

	# Ensure guaranteed hit by checking forecast and executing attack
	var fc: CombatForecast = state.get_combat_forecast("player_1", "enemy_1")
	t.assert_true(fc.attacker_can_attack)
	t.assert_eq(fc.attacker_hit, 100, "Rowan sword vs brigand axe on road should have 100% hit")

	var res: Dictionary = state.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_true(bool(res["ok"]))
	t.assert_true(state.battle_over, "Defeating final enemy should end battle")
	t.assert_eq(state.winner_faction, "player")

	var events: Array[Dictionary] = res["events"] as Array[Dictionary]
	var found_end: bool = false
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == "battle_ended":
			found_end = true
			t.assert_eq(String(ev.get("winner_faction", "")), "player")
	t.assert_true(found_end, "Expected battle_ended event")

	# Subsequent commands must be rejected once battle_over is true
	var post_res: Dictionary = state.execute(BattleCommand.wait("player_2"))
	t.assert_false(bool(post_res["ok"]), "Commands must be rejected after battle ends")


func _find_event_by_type(events: Array[Dictionary], event_type: String) -> Dictionary:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			return ev
	return {}


func _test_turn_1_formation_swap(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	var maren: UnitInstance = state.get_unit("player_3")
	t.assert_not_null(rowan)
	t.assert_not_null(maren)
	if rowan == null or maren == null:
		return
	var rowan_pos: Vector2i = rowan.pos
	var maren_pos: Vector2i = maren.pos
	t.assert_true(state.can_swap_formation(), "Swap should be available on Turn 1 Player Phase")
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(state.get_current_faction(), "player")

	var swap_res: Dictionary = state.execute(BattleCommand.swap_positions("player_1", "player_3"))
	t.assert_true(bool(swap_res["ok"]), "Turn-1 swap should succeed: %s" % String(swap_res["error"]))
	t.assert_eq(rowan.pos, maren_pos, "Actor should move to partner tile")
	t.assert_eq(maren.pos, rowan_pos, "Partner should move to actor tile")
	t.assert_false(rowan.has_moved, "Swap must not mark actor as moved")
	t.assert_false(rowan.has_acted, "Swap must not mark actor as acted")
	t.assert_false(maren.has_moved, "Swap must not mark partner as moved")
	t.assert_false(maren.has_acted, "Swap must not mark partner as acted")
	t.assert_true(state.can_unit_act("player_1"), "Actor should remain able to act after swap")

	var swap_events: Array[Dictionary] = swap_res["events"] as Array[Dictionary]
	var swap_ev: Dictionary = _find_event_by_type(swap_events, "units_swapped")
	t.assert_eq(String(swap_ev.get("unit_a", "")), "player_1")
	t.assert_eq(String(swap_ev.get("unit_b", "")), "player_3")
	t.assert_eq(swap_ev.get("pos_a", Vector2i(-1, -1)), maren_pos)
	t.assert_eq(swap_ev.get("pos_b", Vector2i(-1, -1)), rowan_pos)

	# Rollback restores exact positions and leaves both units unused.
	var rb_res: Dictionary = state.rollback(1)
	t.assert_true(bool(rb_res["ok"]))
	rowan = state.get_unit("player_1")
	maren = state.get_unit("player_3")
	t.assert_eq(rowan.pos, rowan_pos, "Rollback must restore actor position")
	t.assert_eq(maren.pos, maren_pos, "Rollback must restore partner position")
	t.assert_false(rowan.has_moved)
	t.assert_false(rowan.has_acted)

	# Reject once either participant has moved.
	var move_state: BattleState = _create_state(t)
	var move_path: Array[Vector2i] = move_state.find_move_path("player_1", Vector2i(9, 10))
	t.assert_true(move_path.size() >= 2)
	t.assert_true(bool(move_state.execute(BattleCommand.move("player_1", move_path))["ok"]))
	var depth_before: int = move_state.get_undo_depth()
	var rejected_actor: Dictionary = move_state.execute(
		BattleCommand.swap_positions("player_1", "player_3")
	)
	t.assert_false(bool(rejected_actor["ok"]), "Swap must reject an actor that already moved")
	var rejected_partner: Dictionary = move_state.execute(
		BattleCommand.swap_positions("player_3", "player_1")
	)
	t.assert_false(bool(rejected_partner["ok"]), "Swap must reject a partner that already moved")
	t.assert_eq(move_state.get_undo_depth(), depth_before, "Rejected swaps must not push undo snapshots")

	# Reject once either participant has acted.
	var acted_state: BattleState = _create_state(t)
	t.assert_true(bool(acted_state.execute(BattleCommand.wait("player_2"))["ok"]))
	var acted_depth: int = acted_state.get_undo_depth()
	var rejected_acted: Dictionary = acted_state.execute(
		BattleCommand.swap_positions("player_3", "player_2")
	)
	t.assert_false(bool(rejected_acted["ok"]), "Swap must reject a partner that already acted")
	t.assert_eq(acted_state.get_undo_depth(), acted_depth)

	# Reject on Turn 2 even when both units are unused.
	var turn2_state: BattleState = _create_state(t)
	t.assert_true(bool(turn2_state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_true(bool(turn2_state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(turn2_state.get_turn_number(), 2)
	t.assert_eq(turn2_state.get_current_faction(), "player")
	t.assert_false(turn2_state.can_swap_formation(), "Swap must be disabled after Turn 1")
	var turn2_depth: int = turn2_state.get_undo_depth()
	var turn2_res: Dictionary = turn2_state.execute(
		BattleCommand.swap_positions("player_1", "player_3")
	)
	t.assert_false(bool(turn2_res["ok"]), "Swap must be rejected on Turn 2")
	t.assert_eq(turn2_state.get_undo_depth(), turn2_depth)
	t.assert_eq(turn2_state.get_unit("player_1").pos, Vector2i(9, 11))
	t.assert_eq(turn2_state.get_unit("player_3").pos, Vector2i(10, 12))


func _test_phase_start_status_ticks(t: TestContext) -> void:
	var state: BattleState = _create_state(t, 606)
	var rowan: UnitInstance = state.get_unit("player_1")
	var lyra: UnitInstance = state.get_unit("player_2")
	t.assert_not_null(rowan)
	t.assert_not_null(lyra)
	if rowan == null or lyra == null:
		return
	rowan.hp = 20
	lyra.hp = 10
	rowan.add_status("poison", 1, 4)
	lyra.add_status("regen", 2, 5)
	t.assert_true(rowan.has_status("poison"))
	t.assert_true(lyra.has_status("regen"))

	# End Turn 1 player phase, then end Turn 1 enemy phase -> Turn 2 player phase start.
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	var end_enemy_res: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_enemy_res["ok"]))
	t.assert_eq(state.get_turn_number(), 2)
	t.assert_eq(state.get_current_faction(), "player")

	var first_ticks: Array[Dictionary] = []
	for ev: Dictionary in (end_enemy_res["events"] as Array[Dictionary]):
		if String(ev.get("type", "")) == "status_tick":
			first_ticks.append(ev)
	t.assert_eq(first_ticks.size(), 2, "Expected poison and regen phase-start ticks")

	var poison_tick: Dictionary = {}
	var regen_tick: Dictionary = {}
	for tick: Dictionary in first_ticks:
		if String(tick.get("unit_id", "")) == "player_1" and String(tick.get("status_id", "")) == "poison":
			poison_tick = tick
		elif String(tick.get("unit_id", "")) == "player_2" and String(tick.get("status_id", "")) == "regen":
			regen_tick = tick
	t.assert_false(poison_tick.is_empty(), "Poison tick event must be emitted")
	t.assert_eq(int(poison_tick.get("hp_before", -1)), 20)
	t.assert_eq(int(poison_tick.get("hp_after", -1)), 16)
	t.assert_eq(int(poison_tick.get("delta", 0)), -4)
	t.assert_eq(int(poison_tick.get("turns_remaining", -1)), 0)
	t.assert_true(bool(poison_tick.get("expired", false)), "1-turn poison must expire")
	t.assert_false(regen_tick.is_empty(), "Regen tick event must be emitted")
	t.assert_eq(int(regen_tick.get("hp_before", -1)), 10)
	t.assert_eq(int(regen_tick.get("hp_after", -1)), 15)
	t.assert_eq(int(regen_tick.get("delta", 0)), 5)
	t.assert_eq(int(regen_tick.get("turns_remaining", -1)), 1)
	t.assert_false(bool(regen_tick.get("expired", true)), "2-turn regen should have 1 turn remaining")
	t.assert_eq(rowan.hp, 16)
	t.assert_false(rowan.has_status("poison"), "Expired poison must be removed")
	t.assert_eq(lyra.hp, 15)
	t.assert_true(lyra.has_status("regen"))

	# Next round: Turn 3 player phase start expires the remaining regen.
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	var end_enemy_res2: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_enemy_res2["ok"]))
	t.assert_eq(state.get_turn_number(), 3)
	var second_ticks: Array[Dictionary] = []
	for ev2: Dictionary in (end_enemy_res2["events"] as Array[Dictionary]):
		if String(ev2.get("type", "")) == "status_tick":
			second_ticks.append(ev2)
	t.assert_eq(second_ticks.size(), 1, "Only remaining regen should tick on Turn 3")
	t.assert_eq(String(second_ticks[0].get("unit_id", "")), "player_2")
	t.assert_eq(String(second_ticks[0].get("status_id", "")), "regen")
	t.assert_eq(int(second_ticks[0].get("delta", 0)), 5)
	t.assert_eq(int(second_ticks[0].get("turns_remaining", -1)), 0)
	t.assert_true(bool(second_ticks[0].get("expired", false)))
	t.assert_eq(lyra.hp, 20)
	t.assert_false(lyra.has_status("regen"), "Expired regen must be removed")


func _test_healer_ai(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_state(
		reg,
		"test_healer_ai",
		14,
		6,
		[],
		[
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 0, "y": 2 },
			{ "unit_id": "e_ally", "character_id": "brigand_1", "faction": "enemy", "x": 8, "y": 2 },
			{ "unit_id": "e_healer", "character_id": "maren", "faction": "enemy", "x": 11, "y": 2 },
		],
		515
	)
	var healer: UnitInstance = state.get_unit("e_healer")
	var ally: UnitInstance = state.get_unit("e_ally")
	t.assert_not_null(healer)
	t.assert_not_null(ally)
	if healer == null or ally == null:
		return
	ally.hp = 8
	t.assert_eq(state.find_usable_staff_bag_index(healer), 1,
		"Maren's heal_staff should resolve at bag index 1")
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_healer")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_healer")
	t.assert_gt(float(plan_a.size()), 0.0, "Healer AI must produce a command plan")
	t.assert_eq(plan_a.size(), plan_b.size(), "Healer AI must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())

	var last_cmd: BattleCommand = plan_a[plan_a.size() - 1]
	t.assert_eq(last_cmd.type, "heal", "Healer AI should emit a heal command")
	t.assert_eq(last_cmd.actor_id, "e_healer")
	t.assert_eq(String(last_cmd.payload.get("target_id", "")), "e_ally")
	t.assert_eq(int(last_cmd.payload.get("bag_index", -1)), 1)

	var ally_hp_before: int = ally.hp
	var uses_before: int = healer.bag[1].uses
	var last_events: Array[Dictionary] = []
	for cmd: BattleCommand in plan_a:
		var res: Dictionary = state.execute(cmd)
		t.assert_true(
			bool(res["ok"]),
			"Healer AI command %s failed: %s" % [cmd.type, String(res["error"])]
		)
		last_events = res.get("events", []) as Array[Dictionary]

	var staff_def: ItemDef = reg.get_item_def("heal_staff")
	var mag: int = healer.get_stat("mag", reg)
	var heal_amt: int = staff_def.get_heal_amount(mag)
	t.assert_eq(ally.hp, mini(ally.get_max_hp(reg), ally_hp_before + heal_amt))
	t.assert_eq(healer.bag[1].uses, uses_before - 1)
	t.assert_true(healer.has_acted)
	t.assert_eq(TacticalGrid.manhattan(healer.pos, ally.pos), 1,
		"Healer should end on a tile within staff range of the ally")
	var heal_ev: Dictionary = _find_event_by_type(last_events, "unit_healed")
	t.assert_eq(String(heal_ev.get("unit_id", "")), "e_healer")
	t.assert_eq(String(heal_ev.get("target_id", "")), "e_ally")
	t.assert_eq(int(heal_ev.get("amount", -1)), ally.hp - ally_hp_before)


func _test_used_rollback_tracking(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1201)
	t.assert_false(state.used_rollback, "Fresh battle should start with used_rollback false")

	var path: Array[Vector2i] = state.find_move_path("player_1", Vector2i(9, 10))
	t.assert_true(path.size() >= 2)
	t.assert_true(bool(state.execute(BattleCommand.move("player_1", path))["ok"]))
	t.assert_true(bool(state.execute(BattleCommand.wait("player_1"))["ok"]))
	t.assert_false(state.used_rollback, "Executing commands without rollback keeps used_rollback false")

	t.assert_true(bool(state.rollback(1)["ok"]))
	t.assert_true(state.used_rollback, "Rollback must flag used_rollback even after restoring prior snapshot")
	t.assert_true(bool(state.rollback(1)["ok"]))
	t.assert_true(
		state.used_rollback,
		"Rolling back to a pre-rollback snapshot must not clear used_rollback"
	)

	var snap: Dictionary = state.serialize_snapshot()
	t.assert_true(bool(snap.get("used_rollback", false)), "Snapshot must persist used_rollback")
	var parsed: Variant = JSON.parse_string(JSON.stringify(snap))
	t.assert_true(parsed is Dictionary)
	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(parsed as Dictionary)
	t.assert_true(restored.used_rollback, "restore_snapshot must round-trip used_rollback true")

	var legacy: Dictionary = snap.duplicate(true)
	legacy.erase("used_rollback")
	var legacy_state: BattleState = BattleState.new()
	legacy_state.registry = reg
	legacy_state.restore_snapshot(legacy)
	t.assert_false(legacy_state.used_rollback, "Legacy snapshot missing used_rollback defaults to false")

	restored.setup(reg, "demo_skirmish", 1201)
	t.assert_false(restored.used_rollback, "setup() must reset used_rollback to false")


func _find_player_snapshot(snapshots: Array[Dictionary], unit_id: String) -> Dictionary:
	for snap: Dictionary in snapshots:
		if String(snap.get("unit_id", "")) == unit_id:
			return snap
	return {}


func _test_campaign_roster_helpers(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1202)

	var roster: Dictionary = {
		"rowan": {
			"level": 4,
			"xp": 37,
			"active_class_id": "cavalier",
			"job_xp": { "vanguard": 100, "cavalier": 25 },
			"mastered_classes": ["vanguard"],
			"level_bonus_stats": { "hp": 6, "str": 2 },
			"equipment": { "weapon": "iron_lance", "accessory": "iron_ring" },
			"bag": ["vulnerary", "steel_sword", "definitely_not_an_item"],
			"alive": true,
		},
		"lyra": {
			"level": 3,
			"xp": 55,
			"active_class_id": "not_a_real_class",
			"job_xp": { "archer": 40 },
			"mastered_classes": [],
			"level_bonus_stats": { "dex": 2 },
			"equipment": { "weapon": "iron_bow", "accessory": "invalid_accessory" },
			"bag": ["vulnerary"],
			"alive": true,
		},
	}

	var applied: Array[String] = state.apply_campaign_roster(roster, false)
	t.assert_eq(applied.size(), 2, "Only player units present in roster_map should be applied")
	t.assert_true(applied.has("player_1"))
	t.assert_true(applied.has("player_2"))

	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_eq(rowan.level, 4)
	t.assert_eq(rowan.xp, 37)
	t.assert_eq(rowan.active_class_id, "cavalier", "Valid passable roster class should apply")
	t.assert_eq(int(rowan.job_xp.get("vanguard", -1)), 100)
	t.assert_eq(int(rowan.job_xp.get("cavalier", -1)), 25)
	t.assert_true(rowan.mastered_classes.has("vanguard"))
	t.assert_eq(int(rowan.level_bonus_stats.get("hp", 0)), 6)
	t.assert_eq(int(rowan.level_bonus_stats.get("str", 0)), 2)
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_lance")
	t.assert_eq(rowan.get_equipped("accessory").item_id, "iron_ring")
	t.assert_eq(rowan.bag.size(), 2, "Invalid roster bag item ID should be skipped")
	t.assert_eq(rowan.bag[0].item_id, "vulnerary")
	t.assert_eq(rowan.bag[1].item_id, "steel_sword")
	t.assert_eq(rowan.hp, rowan.get_max_hp(reg), "Roster import must heal to new max HP")

	var lyra: UnitInstance = state.get_unit("player_2")
	t.assert_eq(lyra.level, 3)
	t.assert_eq(lyra.xp, 55)
	t.assert_eq(lyra.active_class_id, "archer", "Invalid roster class must be ignored")
	t.assert_eq(lyra.get_equipped_weapon().item_id, "iron_bow")
	t.assert_eq(
		lyra.get_equipped("accessory").item_id,
		"speed_charm",
		"Invalid roster equipment ID must not overwrite existing gear"
	)
	t.assert_eq(lyra.bag.size(), 1)
	t.assert_eq(lyra.hp, lyra.get_max_hp(reg))

	# Impassable class tile restriction: cavalry cannot stand on water.
	var water_state: BattleState = _make_custom_state(
		reg,
		"test_roster_class_passability",
		6,
		4,
		[{ "x": 1, "y": 1, "terrain": "water" }],
		[
			{ "unit_id": "p_water_rowan", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		1203
	)
	var water_applied: Array[String] = water_state.apply_campaign_roster({
		"rowan": {
			"level": 2,
			"active_class_id": "cavalier",
			"alive": true,
		},
	}, false)
	t.assert_eq(water_applied.size(), 1)
	t.assert_eq(String(water_applied[0]), "p_water_rowan")
	var water_unit: UnitInstance = water_state.get_unit("p_water_rowan")
	t.assert_eq(water_unit.active_class_id, "vanguard", "Impassable class on spawn tile must be rejected")
	t.assert_eq(water_unit.level, 2, "Other roster fields should still apply when class rejected")

	# Export includes every player unit, living and defeated, but never enemies.
	var expected_player_count: int = state.get_faction_units("player", false).size()
	state.get_unit("player_2").hp = 0
	state.get_unit("player_2").alive = false
	var snapshots: Array[Dictionary] = state.export_player_unit_snapshots()
	t.assert_eq(snapshots.size(), expected_player_count, "Export must include living and defeated players")
	var rowan_snap: Dictionary = _find_player_snapshot(snapshots, "player_1")
	var lyra_snap: Dictionary = _find_player_snapshot(snapshots, "player_2")
	t.assert_false(rowan_snap.is_empty(), "Living player snapshot must be exported")
	t.assert_false(lyra_snap.is_empty(), "Defeated player snapshot must be exported")
	t.assert_eq(int(rowan_snap.get("level", 0)), 4)
	t.assert_eq(String(rowan_snap.get("active_class_id", "")), "cavalier")
	t.assert_false(bool(lyra_snap.get("alive", true)), "Defeated status must round-trip in export")
	for snap: Dictionary in snapshots:
		t.assert_eq(String(snap.get("faction", "")), "player", "Export must exclude enemy units")

	# Permadeath removes fallen roster entries only when another player remains alive.
	var permadeath_state: BattleState = _make_custom_state(
		reg,
		"test_campaign_permadeath",
		6,
		4,
		[],
		[
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "p_2", "character_id": "lyra", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "p_3", "character_id": "maren", "faction": "player", "x": 2, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		1204
	)
	var pd_applied: Array[String] = permadeath_state.apply_campaign_roster({
		"rowan": { "fallen": true },
		"lyra": { "alive": false },
		"maren": { "alive": true, "level": 5 },
	}, true)
	t.assert_eq(pd_applied.size(), 1)
	t.assert_eq(String(pd_applied[0]), "p_3")
	t.assert_null(permadeath_state.get_unit("p_1"), "Fallen rowan should be removed in permadeath")
	t.assert_null(permadeath_state.get_unit("p_2"), "Fallen lyra should be removed in permadeath")
	t.assert_not_null(permadeath_state.get_unit("p_3"), "Surviving maren must remain")
	t.assert_eq(permadeath_state.get_unit("p_3").level, 5)

	# Guard: never wipe the last living player unit, even if roster marks it fallen.
	var last_unit_state: BattleState = _make_custom_state(
		reg,
		"test_campaign_permadeath_guard",
		6,
		4,
		[],
		[
			{ "unit_id": "p_only", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		1205
	)
	var guard_applied: Array[String] = last_unit_state.apply_campaign_roster({
		"rowan": { "fallen": true, "level": 2 },
	}, true)
	t.assert_not_null(
		last_unit_state.get_unit("p_only"),
		"Permadeath must not remove the last living player unit"
	)
	t.assert_eq(guard_applied.size(), 1)
	t.assert_eq(String(guard_applied[0]), "p_only")
	t.assert_true(last_unit_state.get_unit("p_only").alive)

	# Non-permadeath keeps fallen roster units available for the next battle.
	var casual_state: BattleState = _make_custom_state(
		reg,
		"test_campaign_casual_revive",
		6,
		4,
		[],
		[
			{ "unit_id": "p_casual", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		1206
	)
	casual_state.apply_campaign_roster({
		"rowan": { "fallen": true, "level": 3 },
	}, false)
	t.assert_not_null(casual_state.get_unit("p_casual"))
	t.assert_true(casual_state.get_unit("p_casual").alive, "Casual mode should restore fallen roster units")
	t.assert_eq(casual_state.get_unit("p_casual").hp, casual_state.get_unit("p_casual").get_max_hp(reg))


func _test_turn_2_danger_zone_and_threat_tiles(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_custom_state(
		reg,
		"test_turn2_danger_zone",
		14,
		7,
		[],
		[
			{ "unit_id": "p_hero", "character_id": "rowan", "faction": "player", "x": 1, "y": 3 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 6, "y": 3 },
		],
		414
	)
	t.assert_eq(state.get_turn_number(), 1)
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")

	var enemy: UnitInstance = state.get_unit("e_brig")
	t.assert_not_null(enemy)
	var move_path: Array[Vector2i] = state.find_move_path("e_brig", Vector2i(7, 3))
	t.assert_eq(move_path.size(), 2)
	var move_res: Dictionary = state.execute(BattleCommand.move("e_brig", move_path))
	t.assert_true(bool(move_res["ok"]))
	t.assert_true(enemy.has_moved)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))

	t.assert_eq(state.get_turn_number(), 2)
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_true(enemy.has_moved, "Enemy that moved last phase keeps has_moved during Turn 2 Player Phase")

	var acted_reach: Dictionary = state.get_reachable_tiles("e_brig")
	t.assert_eq(acted_reach.size(), 1, "Default get_reachable_tiles must preserve acted unit behavior")
	var full_reach: Dictionary = state.get_reachable_tiles("e_brig", true)
	t.assert_gt(float(full_reach.size()), 1.0, "ignore_moved_state must restore full movement reach")

	var expected_move_tiles: Array[Vector2i] = []
	for key: Variant in full_reach.keys():
		expected_move_tiles.append(key as Vector2i)
	expected_move_tiles.sort_custom(BattleState._compare_pos)

	var threat: Dictionary = state.get_unit_threat_tiles("e_brig")
	var move_tiles: Array[Vector2i] = threat["move_tiles"]
	var attack_tiles: Array[Vector2i] = threat["attack_tiles"]
	t.assert_eq(move_tiles, expected_move_tiles, "Threat move tiles should match full sorted reachable tiles")
	t.assert_true(move_tiles.has(enemy.pos))
	t.assert_gt(float(attack_tiles.size()), 0.0, "Threat attack tiles should be non-empty")

	var move_set: Dictionary = {}
	for pos: Vector2i in move_tiles:
		move_set[pos] = true
	for i: int in range(attack_tiles.size()):
		t.assert_false(move_set.has(attack_tiles[i]), "Threat attack_tiles must exclude move_tiles")
		if i > 0:
			var prev: Vector2i = attack_tiles[i - 1]
			var curr: Vector2i = attack_tiles[i]
			t.assert_true(
				prev.y < curr.y or (prev.y == curr.y and prev.x < curr.x),
				"Threat attack_tiles must be sorted (y, x)"
			)

	var weapon_inst: ItemInstance = enemy.get_equipped_weapon()
	t.assert_not_null(weapon_inst)
	var weapon_def: ItemDef = reg.get_item_def(weapon_inst.item_id)
	var expected_all_attack: Array[Vector2i] = Pathfinder.get_attackable_tiles_from_positions(
		state.grid,
		move_tiles,
		weapon_def.min_range,
		weapon_def.max_range
	)
	var expected_attack_tiles: Array[Vector2i] = []
	for pos: Vector2i in expected_all_attack:
		if not move_set.has(pos):
			expected_attack_tiles.append(pos)
	t.assert_eq(attack_tiles, expected_attack_tiles)

	var danger: Array[Vector2i] = state.get_danger_zone("enemy")
	var stationary_attack: Array[Vector2i] = state.get_attackable_tiles("e_brig")
	t.assert_gt(
		float(danger.size()),
		float(stationary_attack.size()),
		"Turn 2 danger zone must reflect full move+attack range, not stationary range"
	)
	t.assert_eq(danger, expected_all_attack, "Single enemy danger zone should match full threat range")


func _filter_events_by_type(events: Array[Dictionary], event_type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			out.append(ev)
	return out


func _make_bond_attack_state(
	reg: DataRegistry,
	map_id: String
) -> BattleState:
	return _make_custom_state(
		reg,
		map_id,
		8,
		6,
		[],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_lyra", "character_id": "lyra", "faction": "player", "x": 2, "y": 3 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 2 },
		],
		811
	)


func _test_support_bond_growth_and_rollback(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var key_rl: String = CampaignManager.make_bond_key("rowan", "lyra")

	# 1. Adjacent attack grants +5 bond points, including rank-ups at 20/50/80.
	var cases: Array[Dictionary] = [
		{ "pre": 0, "expected": 5, "rank": "", "ranked_up": false },
		{ "pre": 15, "expected": 20, "rank": "C", "ranked_up": true },
		{ "pre": 45, "expected": 50, "rank": "B", "ranked_up": true },
		{ "pre": 75, "expected": 80, "rank": "A", "ranked_up": true },
		{ "pre": 20, "expected": 25, "rank": "C", "ranked_up": false },
	]
	for idx: int in range(cases.size()):
		var c: Dictionary = cases[idx]
		var state: BattleState = _make_bond_attack_state(reg, "test_bond_attack_%d" % idx)
		if int(c["pre"]) > 0:
			state.set_support_bonds({ key_rl: int(c["pre"]) })
		var res: Dictionary = state.execute(BattleCommand.attack("p_rowan", "e_brig"))
		t.assert_true(bool(res.get("ok", false)), "Attack should execute: %s" % String(res.get("error", "")))
		var bonds: Dictionary = state.get_support_bonds()
		t.assert_eq(int(bonds.get(key_rl, -1)), int(c["expected"]))
		var bond_evs: Array[Dictionary] = _filter_events_by_type(
			res.get("events", []) as Array[Dictionary], "bond_gained"
		)
		t.assert_eq(bond_evs.size(), 1, "Adjacent attack should emit one bond_gained event")
		if bond_evs.size() == 1:
			var ev: Dictionary = bond_evs[0]
			t.assert_eq(String(ev.get("char_a", "")), "rowan")
			t.assert_eq(String(ev.get("char_b", "")), "lyra")
			t.assert_eq(String(ev.get("unit_a", "")), "p_rowan")
			t.assert_eq(String(ev.get("unit_b", "")), "p_lyra")
			t.assert_eq(int(ev.get("points", -1)), int(c["expected"]))
			t.assert_eq(String(ev.get("rank", "X")), String(c["rank"]))
			t.assert_eq(bool(ev.get("ranked_up", false)), bool(c["ranked_up"]))
		var rb: Dictionary = state.rollback(1)
		t.assert_true(bool(rb.get("ok", false)))
		var reverted: Dictionary = state.get_support_bonds()
		if int(c["pre"]) > 0:
			t.assert_eq(int(reverted.get(key_rl, -1)), int(c["pre"]), "Rollback must restore prior bond points")
		else:
			t.assert_true(reverted.is_empty(), "Rollback must clear newly earned bond points")

	# Non-adjacent ally grants no bond growth.
	var far_state: BattleState = _make_custom_state(
		reg,
		"test_bond_attack_far",
		8,
		6,
		[],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "p_lyra", "character_id": "lyra", "faction": "player", "x": 6, "y": 5 },
			{ "unit_id": "e_brig", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 2 },
		],
		812
	)
	var far_res: Dictionary = far_state.execute(BattleCommand.attack("p_rowan", "e_brig"))
	t.assert_true(bool(far_res.get("ok", false)))
	t.assert_empty(
		_filter_events_by_type(far_res.get("events", []) as Array[Dictionary], "bond_gained"),
		"Non-adjacent ally must not gain bond points"
	)
	t.assert_true(far_state.get_support_bonds().is_empty())

	# 2. Staff heal grants +8 bond points between healer and target.
	var key_mr: String = CampaignManager.make_bond_key("maren", "rowan")
	var heal_state: BattleState = _make_custom_state(
		reg,
		"test_bond_heal",
		8,
		6,
		[],
		[
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "p_maren", "character_id": "maren", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		813
	)
	heal_state.get_unit("p_rowan").hp = 5
	var heal_res: Dictionary = heal_state.execute(BattleCommand.heal("p_maren", "p_rowan"))
	t.assert_true(bool(heal_res.get("ok", false)), "Heal should execute: %s" % String(heal_res.get("error", "")))
	t.assert_eq(int(heal_state.get_support_bonds().get(key_mr, -1)), 8)
	var heal_bond_evs: Array[Dictionary] = _filter_events_by_type(
		heal_res.get("events", []) as Array[Dictionary], "bond_gained"
	)
	t.assert_eq(heal_bond_evs.size(), 1)
	if heal_bond_evs.size() == 1:
		t.assert_eq(String(heal_bond_evs[0].get("char_a", "")), "maren")
		t.assert_eq(String(heal_bond_evs[0].get("char_b", "")), "rowan")
		t.assert_eq(int(heal_bond_evs[0].get("points", -1)), 8)
		t.assert_eq(bool(heal_bond_evs[0].get("ranked_up", true)), false)
	var heal_rb: Dictionary = heal_state.rollback(1)
	t.assert_true(bool(heal_rb.get("ok", false)))
	t.assert_true(heal_state.get_support_bonds().is_empty(), "Rollback must revert staff heal bond gain")

	# 3. Shove grants +8; rally grants +6 to every affected ally.
	var key_rly: String = CampaignManager.make_bond_key("rowan", "lyra")
	var key_rm: String = CampaignManager.make_bond_key("rowan", "maren")
	var shove_state: BattleState = _make_custom_state(
		reg,
		"test_bond_shove",
		8,
		6,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_ally1", "character_id": "lyra", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		814
	)
	var shove_res: Dictionary = shove_state.execute(
		BattleCommand.assist("p_vanguard", "shove", "p_ally1")
	)
	t.assert_true(bool(shove_res.get("ok", false)), "Shove should execute: %s" % String(shove_res.get("error", "")))
	t.assert_eq(int(shove_state.get_support_bonds().get(key_rly, -1)), 8)
	var shove_evs: Array[Dictionary] = _filter_events_by_type(
		shove_res.get("events", []) as Array[Dictionary], "bond_gained"
	)
	t.assert_eq(shove_evs.size(), 1, "Shove should emit one bond_gained event")
	var shove_rb: Dictionary = shove_state.rollback(1)
	t.assert_true(bool(shove_rb.get("ok", false)))
	t.assert_true(shove_state.get_support_bonds().is_empty(), "Rollback must revert shove bond gain")

	var rally_state: BattleState = _make_custom_state(
		reg,
		"test_bond_rally",
		8,
		6,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_ally1", "character_id": "lyra", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "p_ally2", "character_id": "maren", "faction": "player", "x": 2, "y": 3 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		815
	)
	var rally_res: Dictionary = rally_state.execute(
		BattleCommand.assist("p_vanguard", "rally", "p_ally1")
	)
	t.assert_true(bool(rally_res.get("ok", false)), "Rally should execute: %s" % String(rally_res.get("error", "")))
	var rally_bonds: Dictionary = rally_state.get_support_bonds()
	t.assert_eq(int(rally_bonds.get(key_rly, -1)), 6)
	t.assert_eq(int(rally_bonds.get(key_rm, -1)), 6)
	var rally_evs: Array[Dictionary] = _filter_events_by_type(
		rally_res.get("events", []) as Array[Dictionary], "bond_gained"
	)
	t.assert_eq(rally_evs.size(), 2, "Rally should grant bond growth to each affected ally")
	var rally_rb: Dictionary = rally_state.rollback(1)
	t.assert_true(bool(rally_rb.get("ok", false)))
	t.assert_true(rally_state.get_support_bonds().is_empty(), "Rollback must revert rally bond gains")

	# 4. Reposition and dance also grant +8 bond points.
	var key_cr: String = CampaignManager.make_bond_key("cavalier_1", "rowan")
	var repo_state: BattleState = _make_custom_state(
		reg,
		"test_bond_reposition",
		8,
		6,
		[],
		[
			{ "unit_id": "p_cav", "character_id": "cavalier_1", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "p_ally", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		816
	)
	var repo_res: Dictionary = repo_state.execute(
		BattleCommand.assist("p_cav", "reposition", "p_ally")
	)
	t.assert_true(bool(repo_res.get("ok", false)), "Reposition should execute: %s" % String(repo_res.get("error", "")))
	t.assert_eq(int(repo_state.get_support_bonds().get(key_cr, -1)), 8)
	var repo_rb: Dictionary = repo_state.rollback(1)
	t.assert_true(bool(repo_rb.get("ok", false)))
	t.assert_true(repo_state.get_support_bonds().is_empty())

	if reg.get_class_def("dancer") == null:
		reg._classes["dancer"] = ClassDef.from_dict({
			"id": "dancer",
			"name": "Dancer",
			"movement_type": "infantry",
			"weapon_categories": ["sword"],
			"tags": ["infantry"],
			"base_stats": {
				"hp": 18, "str": 4, "mag": 4, "dex": 7, "spd": 9,
				"lck": 6, "def": 3, "res": 4, "mov": 6, "con": 5,
			},
			"mastery_xp": 100,
		})
	var dance_state: BattleState = _make_custom_state(
		reg,
		"test_bond_dance",
		8,
		6,
		[],
		[
			{
				"unit_id": "p_dancer", "character_id": "rowan", "faction": "player",
				"x": 1, "y": 1, "class_id": "dancer",
			},
			{ "unit_id": "p_ally", "character_id": "lyra", "faction": "player", "x": 2, "y": 1 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		817
	)
	var dance_ally: UnitInstance = dance_state.get_unit("p_ally")
	dance_ally.has_acted = true
	dance_ally.has_moved = true
	var dance_res: Dictionary = dance_state.execute(
		BattleCommand.assist("p_dancer", "dance", "p_ally")
	)
	t.assert_true(bool(dance_res.get("ok", false)), "Dance should execute: %s" % String(dance_res.get("error", "")))
	t.assert_eq(int(dance_state.get_support_bonds().get(key_rly, -1)), 8)
	var dance_rb: Dictionary = dance_state.rollback(1)
	t.assert_true(bool(dance_rb.get("ok", false)))
	t.assert_true(dance_state.get_support_bonds().is_empty())
	t.assert_true(dance_state.get_unit("p_ally").has_acted, "Rollback must restore danced ally action state")

	# 5. Snapshot serialization roundtrip, legacy fallback, and set/get validation.
	var snap_state: BattleState = _make_bond_attack_state(reg, "test_bond_snapshot")
	snap_state.set_support_bonds({ key_rl: 50, key_mr: 80 })
	var snap: Dictionary = snap_state.serialize_snapshot()
	t.assert_true(snap.has("support_bonds"), "Snapshot must persist support_bonds")
	var parsed: Variant = JSON.parse_string(JSON.stringify(snap))
	t.assert_true(parsed is Dictionary, "Snapshot with support_bonds must be JSON-safe")
	var restored: BattleState = BattleState.new()
	restored.registry = reg
	restored.restore_snapshot(parsed as Dictionary)
	t.assert_eq(restored.get_support_bonds(), snap_state.get_support_bonds())

	var legacy_snap: Dictionary = snap.duplicate(true)
	legacy_snap.erase("support_bonds")
	var legacy_state: BattleState = BattleState.new()
	legacy_state.registry = reg
	legacy_state.restore_snapshot(legacy_snap)
	t.assert_true(legacy_state.get_support_bonds().is_empty(), "Legacy snapshot without support_bonds defaults to {}")

	restored.set_support_bonds({
		"lyra|rowan": 150,
		"rowan|lyra": 40,
		"bad_key": 30,
		"rowan|rowan": 10,
		"lyra|maren": -5,
		"maren|rowan": 0,
		CampaignManager.make_bond_key("cavalier_1", "rowan"): "30",
	})
	var validated: Dictionary = restored.get_support_bonds()
	t.assert_eq(int(validated.get(key_rl, -1)), 100, "Support bond points must clamp to 100")
	t.assert_eq(int(validated.get(key_cr, -1)), 30, "String integer bond points should be accepted")
	t.assert_false(validated.has("bad_key"))
	t.assert_false(validated.has("lyra|maren"))
	t.assert_false(validated.has(key_rm))
	t.assert_eq(validated.size(), 2)
	validated[key_rl] = 1
	t.assert_eq(int(restored.get_support_bonds().get(key_rl, 0)), 100, "get_support_bonds must return a clean copy")
