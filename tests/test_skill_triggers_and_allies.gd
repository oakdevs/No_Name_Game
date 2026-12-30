extends RefCounted
## Headless unit tests for Milestone 2:
## - Declarative on_hit, on_kill, on_turn_start, and on_turn_end skill triggers
## - 3-faction alliance semantics (player + ally vs enemy) across BattleState, CombatResolver, and AiController
## - UnitInstance edge-case hardening (change_class full-bag protection & auto_equip_next_weapon HP clamping)


func run_tests(t: TestContext) -> void:
	t.run_case("on_hit_lifesteal_pct_and_bonus_damage", func() -> void: _test_on_hit_triggers(t))
	t.run_case("on_kill_heal_and_bonus_job_xp", func() -> void: _test_on_kill_triggers(t))
	t.run_case("on_turn_start_and_on_turn_end_phase_triggers", func() -> void: _test_turn_phase_triggers(t))
	t.run_case("three_faction_alliances_passthrough_and_ai", func() -> void: _test_three_faction_allies_and_ai(t))
	t.run_case("three_faction_victory_and_defeat_conditions", func() -> void: _test_three_faction_victory_defeat(t))
	t.run_case("unit_change_class_full_bag_and_hp_clamp", func() -> void: _test_unit_edge_cases(t))
	t.run_case("player_class_change_blocks_boss_and_monster_classes", func() -> void:
		_test_player_class_change_gating(t)
	)
	t.run_case("active_assist_shove_reposition_queries_and_rollback", func() -> void:
		_test_assist_shove_reposition(t)
	)
	t.run_case("active_assist_rally_buffs_adjacent_allies_and_rolls_back", func() -> void:
		_test_assist_rally(t)
	)
	t.run_case("active_assist_dance_refreshes_and_blocks_dancer_loop", func() -> void:
		_test_assist_dance(t)
	)
	t.run_case("active_assist_shove_and_reposition_trigger_seize_victory", func() -> void:
		_test_assist_seize_victory(t)
	)
	t.run_case("ai_dance_assist_refreshes_acted_ally", func() -> void:
		_test_ai_dance_assist(t)
	)
	t.run_case("ai_rally_assist_buffs_unbuffed_adjacent_allies", func() -> void:
		_test_ai_rally_assist(t)
	)
	t.run_case("ai_attack_terrain_breaks_blocking_barricade_and_wall", func() -> void:
		_test_ai_terrain_siege(t)
	)
	t.run_case("ai_guard_antikite_swaps_to_ranged_counter_weapon", func() -> void:
		_test_ai_guard_antikite_swap(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load cleanly")
	return reg


func _make_grid(reg: DataRegistry, tiles: Array[Dictionary] = []) -> TacticalGrid:
	var map_def: MapDef = MapDef.from_dict({
		"id": "m2_test_grid",
		"name": "M2 Test Grid",
		"width": 10,
		"height": 10,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": [],
	})
	var grid: TacticalGrid = TacticalGrid.new()
	grid.setup(map_def, reg)
	return grid


func _spawn(reg: DataRegistry, unit_id: String, char_id: String, faction: String, pos: Vector2i) -> UnitInstance:
	return UnitInstance.create_from_spawn({
		"unit_id": unit_id,
		"character_id": char_id,
		"faction": faction,
		"x": pos.x,
		"y": pos.y,
	}, reg)


func _register_skill_accessory(reg: DataRegistry, skill_data: Dictionary, item_id: String) -> ItemDef:
	var skill_def: SkillDef = SkillDef.from_dict(skill_data)
	reg._skills[skill_def.id] = skill_def
	var item_def: ItemDef = ItemDef.from_dict({
		"id": item_id,
		"name": item_id,
		"item_type": "accessory",
		"max_uses": -1,
		"granted_skills": [skill_def.id],
	})
	reg._items[item_id] = item_def
	return item_def


func _make_terrain_siege_state(
	reg: DataRegistry,
	map_id: String,
	blocker_terrain_id: String
) -> BattleState:
	var tiles: Array[Dictionary] = []
	for x: int in range(6):
		if x == 2:
			tiles.append({ "x": x, "y": 1, "terrain": blocker_terrain_id })
		else:
			tiles.append({ "x": x, "y": 1, "terrain": "plains" })
	var map_def: MapDef = MapDef.from_dict({
		"id": map_id,
		"name": "AI Terrain Siege Test",
		"width": 6,
		"height": 3,
		"default_terrain": "water",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": [
			{ "unit_id": "p_target", "character_id": "rowan", "faction": "player", "x": 5, "y": 1 },
			{ "unit_id": "e_ai", "character_id": "brigand_1", "faction": "enemy", "x": 1, "y": 1 },
		],
	})
	reg._maps[map_id] = map_def
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, 706)
	return state


func _make_assist_state(
	reg: DataRegistry,
	map_id: String,
	width: int,
	height: int,
	tiles: Array[Dictionary],
	spawns: Array[Dictionary],
	objective: Dictionary = {},
	rng_seed: int = 700
) -> BattleState:
	var map_data: Dictionary = {
		"id": map_id,
		"name": map_id,
		"width": width,
		"height": height,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": spawns,
	}
	if not objective.is_empty():
		map_data["objective"] = objective
	var map_def: MapDef = MapDef.from_dict(map_data)
	reg._maps[map_id] = map_def
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, rng_seed)
	return state


func _filter_events(events: Array[Dictionary], event_type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			out.append(ev)
	return out


func _test_on_hit_triggers(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	# 1. Test on_hit heal_hp + damage_out on guaranteed hit (Rowan vs Brigand has 100% hit)
	var siphon_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_siphon_blade",
		"name": "Siphon Blade",
		"trigger": "on_hit",
		"conditions": [
			{ "type": "is_attacker" },
		],
		"effects": [
			{ "stat": "heal_hp", "op": "add", "value": 4 },
			{ "stat": "damage_out", "op": "add", "value": 3 },
		],
	}, "test_siphon_ring")

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))
	rowan.equipment["accessory"] = ItemInstance.from_def(siphon_item, "siphon_1")
	rowan.hp = 14 # Wounded so heal_hp (+4 -> 18) is visible before any counter
	brigand.hp = 26

	var fc: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_eq(fc.attacker_hit, 100, "Rowan vs Brigand should have 100% hit")
	t.assert_eq(fc.attacker_damage, 10, "Base strike damage should be 10")

	var events: Array[Dictionary] = CombatResolver.resolve(rowan, brigand, grid, reg, BattleRng.new(101), [rowan, brigand])
	var skill_evs: Array[Dictionary] = _filter_events(events, "skill_triggered")
	t.assert_eq(skill_evs.size(), 2, "on_hit should emit skill_triggered for heal_hp and damage_out")

	var heal_ev: Dictionary = skill_evs[0]
	t.assert_eq(String(heal_ev["unit_id"]), "p_rowan")
	t.assert_eq(String(heal_ev["skill_id"]), "test_siphon_blade")
	t.assert_eq(String(heal_ev["trigger"]), "on_hit")
	t.assert_eq(String(heal_ev["effect_stat"]), "heal_hp")
	t.assert_eq(int(heal_ev["amount"]), 4)
	t.assert_eq(int(heal_ev["hp_after"]), 18)

	var dmg_ev: Dictionary = skill_evs[1]
	t.assert_eq(String(dmg_ev["unit_id"]), "p_rowan")
	t.assert_eq(String(dmg_ev["skill_id"]), "test_siphon_blade")
	t.assert_eq(String(dmg_ev["trigger"]), "on_hit")
	t.assert_eq(String(dmg_ev["effect_stat"]), "damage_out")
	t.assert_eq(int(dmg_ev["amount"]), 3)
	t.assert_eq(int(dmg_ev["target_hp_after"]), 13, "26 - 10 main - 3 chip == 13")
	t.assert_eq(brigand.hp, 13, "Defender HP should reflect main strike + on_hit bonus damage")

	# 2. Test on_hit heal_pct AND bonus damage_out finishing off defender (triggering defeat!)
	var drain_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_pct_drain",
		"name": "Percent Drain",
		"trigger": "on_hit",
		"conditions": [],
		"effects": [
			{ "stat": "heal_pct", "op": "add", "value": 0.25 },
			{ "stat": "damage_out", "op": "add", "value": 5 },
		],
	}, "test_drain_ring")

	var rowan2: UnitInstance = _spawn(reg, "p_rowan2", "rowan", "player", Vector2i(2, 2))
	var brigand2: UnitInstance = _spawn(reg, "e_brigand2", "brigand_1", "enemy", Vector2i(3, 2))
	rowan2.equipment["accessory"] = ItemInstance.from_def(drain_item, "drain_1")
	var rowan2_max: int = rowan2.get_max_hp(reg) # 26
	var expected_pct_heal: int = maxi(1, roundi(float(rowan2_max) * 0.25)) # round(6.5) = 7
	rowan2.hp = 10
	brigand2.hp = 12 # Main strike deals 10 -> 2 HP left; on_hit damage_out (5) deals 2 applied -> 0 HP defeat!

	var events2: Array[Dictionary] = CombatResolver.resolve(rowan2, brigand2, grid, reg, BattleRng.new(102), [rowan2, brigand2])
	t.assert_false(brigand2.alive, "on_hit bonus damage_out must defeat defender when dropping HP to 0")
	t.assert_eq(brigand2.hp, 0)
	t.assert_eq(rowan2.hp, 10 + expected_pct_heal, "on_hit heal_pct should heal striker by rounded percentage")
	var defeat_evs: Array[Dictionary] = _filter_events(events2, "unit_defeated")
	t.assert_eq(defeat_evs.size(), 1, "unit_defeated must fire when on_hit chip kills target")

	# 3. Verify on_hit does NOT trigger when strike misses
	var miss_curse: SkillDef = SkillDef.from_dict({
		"id": "test_zero_hit",
		"name": "Zero Hit",
		"trigger": "on_forecast",
		"conditions": [],
		"effects": [
			{ "stat": "hit", "op": "override", "value": 0 },
		],
	})
	reg._skills["test_zero_hit"] = miss_curse
	var cursed_ring: ItemDef = ItemDef.from_dict({
		"id": "test_cursed_siphon",
		"name": "Cursed Siphon",
		"item_type": "accessory",
		"max_uses": -1,
		"granted_skills": ["test_siphon_blade", "test_zero_hit"],
	})
	reg._items["test_cursed_siphon"] = cursed_ring

	var rowan3: UnitInstance = _spawn(reg, "p_rowan3", "rowan", "player", Vector2i(2, 2))
	var brigand3: UnitInstance = _spawn(reg, "e_brigand3", "brigand_1", "enemy", Vector2i(3, 2))
	rowan3.equipment["accessory"] = ItemInstance.from_def(cursed_ring, "cursed_1")
	rowan3.hp = 10
	var events3: Array[Dictionary] = CombatResolver.resolve(rowan3, brigand3, grid, reg, BattleRng.new(103), [rowan3, brigand3])
	var miss_skill_evs: Array[Dictionary] = _filter_events(events3, "skill_triggered")
	t.assert_empty(miss_skill_evs, "on_hit must never trigger on a missed strike")
	t.assert_eq(brigand3.hp, 26, "Missed strike must deal no bonus damage")


func _test_on_kill_triggers(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	var reaper_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_reaper_boon",
		"name": "Reaper Boon",
		"trigger": "on_kill",
		"conditions": [],
		"effects": [
			{ "stat": "heal_hp", "op": "add", "value": 6 },
			{ "stat": "job_xp", "op": "add", "value": 25 },
		],
	}, "test_reaper_ring")

	# 1. Non-lethal combat -> on_kill must NOT trigger
	var rowan_nl: UnitInstance = _spawn(reg, "p_rowan_nl", "rowan", "player", Vector2i(2, 2))
	var brigand_nl: UnitInstance = _spawn(reg, "e_brigand_nl", "brigand_1", "enemy", Vector2i(3, 2))
	rowan_nl.equipment["accessory"] = ItemInstance.from_def(reaper_item, "reaper_nl")
	rowan_nl.hp = 12
	var nl_events: Array[Dictionary] = CombatResolver.resolve(rowan_nl, brigand_nl, grid, reg, BattleRng.new(201), [rowan_nl, brigand_nl])
	t.assert_true(brigand_nl.alive, "Defender should survive non-lethal test")
	t.assert_empty(_filter_events(nl_events, "skill_triggered"), "on_kill must not fire on non-lethal combat")
	t.assert_eq(int(rowan_nl.job_xp["vanguard"]), 15, "Only base combat XP awarded when no kill")

	# 2. Lethal combat -> on_kill heals +6 HP and adds +25 bonus Job XP (15 + 35 + 25 = 75)
	var rowan_k: UnitInstance = _spawn(reg, "p_rowan_k", "rowan", "player", Vector2i(2, 2))
	var brigand_k: UnitInstance = _spawn(reg, "e_brigand_k", "brigand_1", "enemy", Vector2i(3, 2))
	rowan_k.equipment["accessory"] = ItemInstance.from_def(reaper_item, "reaper_k")
	rowan_k.hp = 12
	brigand_k.hp = 6 # Guaranteed kill on Strike 1 (100% hit, 10 dmg)

	var k_events: Array[Dictionary] = CombatResolver.resolve(rowan_k, brigand_k, grid, reg, BattleRng.new(202), [rowan_k, brigand_k])
	t.assert_false(brigand_k.alive, "Defender should be defeated")
	t.assert_eq(rowan_k.hp, 18, "on_kill heal_hp should heal Rowan from 12 to 18")
	t.assert_eq(int(rowan_k.job_xp["vanguard"]), 75, "15 combat + 35 kill + 25 on_kill bonus == 75 Job XP")

	var k_skill_evs: Array[Dictionary] = _filter_events(k_events, "skill_triggered")
	t.assert_eq(k_skill_evs.size(), 2, "on_kill should emit skill_triggered for heal_hp and job_xp")
	t.assert_eq(String(k_skill_evs[0]["trigger"]), "on_kill")
	t.assert_eq(String(k_skill_evs[0]["effect_stat"]), "heal_hp")
	t.assert_eq(int(k_skill_evs[0]["amount"]), 6)
	t.assert_eq(int(k_skill_evs[0]["hp_after"]), 18)

	t.assert_eq(String(k_skill_evs[1]["trigger"]), "on_kill")
	t.assert_eq(String(k_skill_evs[1]["effect_stat"]), "job_xp")
	t.assert_eq(int(k_skill_evs[1]["amount"]), 25)

	var xp_evs: Array[Dictionary] = _filter_events(k_events, "job_xp_gained")
	t.assert_eq(xp_evs.size(), 1, "Combined Job XP should emit a single job_xp_gained event")
	t.assert_eq(int(xp_evs[0]["gained"]), 75)

	# 3. Lethal combat with on_kill heal_pct -> restores rounded percentage of max HP
	var pct_reaper_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_reaper_pct",
		"name": "Reaper Siphon",
		"trigger": "on_kill",
		"conditions": [],
		"effects": [
			{ "stat": "heal_pct", "op": "add", "value": 0.2 },
		],
	}, "test_reaper_pct_ring")
	var rowan_kp: UnitInstance = _spawn(reg, "p_rowan_kp", "rowan", "player", Vector2i(2, 2))
	var brigand_kp: UnitInstance = _spawn(reg, "e_brigand_kp", "brigand_1", "enemy", Vector2i(3, 2))
	rowan_kp.equipment["accessory"] = ItemInstance.from_def(pct_reaper_item, "reaper_kp")
	rowan_kp.hp = 10
	brigand_kp.hp = 5
	var expected_kp_heal: int = maxi(1, roundi(float(rowan_kp.get_max_hp(reg)) * 0.2)) # round(5.2) = 5
	var kp_events: Array[Dictionary] = CombatResolver.resolve(rowan_kp, brigand_kp, grid, reg, BattleRng.new(203), [rowan_kp, brigand_kp])
	t.assert_false(brigand_kp.alive)
	t.assert_eq(rowan_kp.hp, 10 + expected_kp_heal, "on_kill heal_pct should heal rounded percentage")
	var kp_skill_evs: Array[Dictionary] = _filter_events(kp_events, "skill_triggered")
	t.assert_eq(kp_skill_evs.size(), 1)
	t.assert_eq(String(kp_skill_evs[0]["trigger"]), "on_kill")
	t.assert_eq(String(kp_skill_evs[0]["effect_stat"]), "heal_pct")
	t.assert_eq(int(kp_skill_evs[0]["amount"]), expected_kp_heal)


func _test_turn_phase_triggers(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)

	# Register on_turn_start (heal_pct 0.2) and on_turn_end (heal_hp 5) skills
	var renewal_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_renewal",
		"name": "Renewal",
		"trigger": "on_turn_start",
		"conditions": [],
		"effects": [
			{ "stat": "heal_pct", "op": "add", "value": 0.2 },
		],
	}, "test_renewal_ring")

	var respite_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_respite",
		"name": "End Respite",
		"trigger": "on_turn_end",
		"conditions": [
			{ "type": "hp_pct_lte", "value": 0.8 },
		],
		"effects": [
			{ "stat": "heal_hp", "op": "add", "value": 5 },
		],
	}, "test_respite_ring")

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 303)

	var p1: UnitInstance = state.get_unit("player_1")
	var p2: UnitInstance = state.get_unit("player_2")
	var e1: UnitInstance = state.get_unit("enemy_1")
	p1.equipment["accessory"] = ItemInstance.from_def(respite_item, "respite_p1")
	p2.equipment["accessory"] = ItemInstance.from_def(renewal_item, "renewal_p2")
	e1.equipment["accessory"] = ItemInstance.from_def(renewal_item, "renewal_e1")

	# Wound p1 (<= 80% HP) and e1, keep p2 at full HP first
	var p1_max: int = p1.get_max_hp(reg) # 26
	var e1_max: int = e1.get_max_hp(reg) # 26
	p1.hp = 12
	e1.hp = 10
	var expected_e1_renewal: int = maxi(1, roundi(float(e1_max) * 0.2)) # round(5.2) = 5

	# Waiting with only player_1 must NOT trigger on_turn_end (player phase not over yet!)
	var w1: Dictionary = state.execute(BattleCommand.wait("player_1"))
	t.assert_true(bool(w1["ok"]))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_empty(_filter_events(w1["events"] as Array[Dictionary], "skill_triggered"), "on_turn_end must not fire mid-phase")
	t.assert_eq(p1.hp, 12)

	# Ending player phase triggers p1 on_turn_end (+5 -> 17) AND e1 on_turn_start (+5 -> 15)
	var end_p: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_p["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	t.assert_eq(p1.hp, 17, "Outgoing player_1 should heal +5 via on_turn_end")
	t.assert_eq(e1.hp, 10 + expected_e1_renewal, "Incoming enemy_1 should heal via on_turn_start")

	var end_evs: Array[Dictionary] = _filter_events(end_p["events"] as Array[Dictionary], "skill_triggered")
	t.assert_eq(end_evs.size(), 2, "Should emit one on_turn_end and one on_turn_start skill_triggered event")
	t.assert_eq(String(end_evs[0]["unit_id"]), "player_1")
	t.assert_eq(String(end_evs[0]["skill_id"]), "test_respite")
	t.assert_eq(String(end_evs[0]["trigger"]), "on_turn_end")
	t.assert_eq(String(end_evs[0]["effect_stat"]), "heal_hp")
	t.assert_eq(int(end_evs[0]["amount"]), 5)
	t.assert_eq(int(end_evs[0]["hp_after"]), 17)

	t.assert_eq(String(end_evs[1]["unit_id"]), "enemy_1")
	t.assert_eq(String(end_evs[1]["skill_id"]), "test_renewal")
	t.assert_eq(String(end_evs[1]["trigger"]), "on_turn_start")
	t.assert_eq(String(end_evs[1]["effect_stat"]), "heal_pct")
	t.assert_eq(int(end_evs[1]["amount"]), expected_e1_renewal)
	t.assert_eq(int(end_evs[1]["hp_after"]), 10 + expected_e1_renewal)

	# Wound p2, then end enemy phase -> p2 heals on player Turn 2 start; full-HP units emit nothing
	var p2_max: int = p2.get_max_hp(reg)
	p2.hp = p2_max - 2
	var end_e: Dictionary = state.execute(BattleCommand.end_phase())
	t.assert_true(bool(end_e["ok"]))
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_eq(state.get_turn_number(), 2)
	t.assert_eq(p2.hp, p2_max, "on_turn_start heal_pct should clamp cleanly at max_hp")

	var p2_evs: Array[Dictionary] = _filter_events(end_e["events"] as Array[Dictionary], "skill_triggered")
	t.assert_eq(p2_evs.size(), 1)
	t.assert_eq(String(p2_evs[0]["unit_id"]), "player_2")
	t.assert_eq(int(p2_evs[0]["amount"]), 2, "Clamped applied heal amount should equal actual HP restored")
	t.assert_eq(int(p2_evs[0]["hp_after"]), p2_max)

	# Verify condition check: when p1 is at >80% HP, on_turn_end with hp_pct_lte 0.8 does NOT fire
	p1.hp = p1_max - 1 # 25/26 > 0.8
	var end_p2: Dictionary = state.execute(BattleCommand.end_phase())
	var p1_turn2_evs: Array[Dictionary] = []
	for ev: Dictionary in _filter_events(end_p2["events"] as Array[Dictionary], "skill_triggered"):
		if String(ev["unit_id"]) == "player_1":
			p1_turn2_evs.append(ev)
	t.assert_empty(p1_turn2_evs, "hp_pct_lte 0.8 condition must prevent on_turn_end when above threshold")


func _test_three_faction_allies_and_ai(t: TestContext) -> void:
	# 1. Static alliance/hostility matrix checks
	t.assert_true(BattleState.are_factions_allied("player", "player"))
	t.assert_true(BattleState.are_factions_allied("player", "ally"))
	t.assert_true(BattleState.are_factions_allied("ally", "player"))
	t.assert_true(BattleState.are_factions_allied("ally", "ally"))
	t.assert_true(BattleState.are_factions_allied("enemy", "enemy"))
	t.assert_false(BattleState.are_factions_allied("player", "enemy"))
	t.assert_false(BattleState.are_factions_allied("ally", "enemy"))
	t.assert_false(BattleState.are_factions_allied("enemy", "player"))
	t.assert_false(BattleState.are_factions_allied("enemy", "ally"))

	t.assert_false(BattleState.are_factions_hostile("player", "ally"))
	t.assert_false(BattleState.are_factions_hostile("ally", "player"))
	t.assert_true(BattleState.are_factions_hostile("player", "enemy"))
	t.assert_true(BattleState.are_factions_hostile("ally", "enemy"))
	t.assert_true(BattleState.are_factions_hostile("enemy", "player"))
	t.assert_true(BattleState.are_factions_hostile("enemy", "ally"))

	# 2. Construct a 3-faction corridor map to test pass-through, attack prohibition, healing, trade, and AI
	var reg: DataRegistry = _load_registry(t)
	var map_def: MapDef = MapDef.from_dict({
		"id": "test_three_faction_corridor",
		"name": "Allied Bridge",
		"width": 8,
		"height": 3,
		"default_terrain": "water",
		"factions": ["player", "enemy", "ally"],
		"tiles": [
			{ "x": 1, "y": 1, "terrain": "plains" },
			{ "x": 2, "y": 1, "terrain": "plains" },
			{ "x": 3, "y": 1, "terrain": "plains" },
			{ "x": 4, "y": 1, "terrain": "plains" },
			{ "x": 5, "y": 1, "terrain": "plains" },
			{ "x": 6, "y": 1, "terrain": "plains" },
		],
		"spawns": [
			{ "unit_id": "p_rowan", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "a_guard", "character_id": "rowan", "faction": "ally", "x": 2, "y": 1, "ai_profile": "aggressive" },
			{ "unit_id": "e_brigand", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 1, "ai_profile": "aggressive" },
		],
	})
	reg._maps[map_def.id] = map_def

	var state: BattleState = BattleState.new()
	state.setup(reg, map_def.id, 404)

	# Player cannot attack adjacent ally
	var attack_ally_val: Dictionary = state.validate_command(BattleCommand.attack("p_rowan", "a_guard"))
	t.assert_false(bool(attack_ally_val["ok"]), "Player must NOT be allowed to attack adjacent ally")
	t.assert_empty(state.get_attackable_enemy_ids("p_rowan"), "Adjacent ally must not appear in attackable enemies")

	# Trade stays strictly same-faction (player cannot trade with green AI ally)
	t.assert_empty(state.get_adjacent_ally_ids("p_rowan"), "Default adjacent ally query for Trade should stay same-faction")
	t.assert_true(state.get_adjacent_ally_ids("p_rowan", false).has("a_guard"), "Allied query should include adjacent green ally")
	var trade_ally_val: Dictionary = state.validate_command(BattleCommand.trade("p_rowan", "a_guard", 0, -1))
	t.assert_false(bool(trade_ally_val["ok"]), "Trade with different-faction ally should be rejected")

	# Pack Tactics recognizes adjacent green ally!
	var lyra_map: MapDef = MapDef.from_dict({
		"id": "test_pack_tactics_ally",
		"name": "Pack Ally Test",
		"width": 6,
		"height": 3,
		"default_terrain": "plains",
		"factions": ["player", "enemy", "ally"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_lyra", "character_id": "lyra", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "a_ally", "character_id": "rowan", "faction": "ally", "x": 1, "y": 2 },
			{ "unit_id": "e_foe", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
		],
	})
	reg._maps[lyra_map.id] = lyra_map
	var pt_state: BattleState = BattleState.new()
	pt_state.setup(reg, lyra_map.id, 405)
	var pt_fc: CombatForecast = pt_state.get_combat_forecast("p_lyra", "e_foe")
	t.assert_true(pt_fc.attacker_triggered_skills.has("pack_tactics"), "Adjacent green ally should satisfy pack_tactics")

	# Player can pass THROUGH ally at (2, 1) to reach (3, 1) and (4, 1), but cannot stop ON (2, 1)
	var reachable: Dictionary = state.get_reachable_tiles("p_rowan")
	t.assert_false(reachable.has(Vector2i(2, 1)), "Player cannot stop on ally-occupied tile")
	t.assert_true(reachable.has(Vector2i(3, 1)), "Player MUST pass through ally tile to reach (3, 1)")
	t.assert_true(reachable.has(Vector2i(4, 1)), "Player MUST pass through ally tile to reach (4, 1)")
	t.assert_false(reachable.has(Vector2i(6, 1)), "Enemy at (5, 1) MUST still block player pass-through to (6, 1)")

	var pass_path: Array[Vector2i] = state.find_move_path("p_rowan", Vector2i(3, 1))
	t.assert_eq(pass_path.size(), 3, "Path through ally should be (1,1) -> (2,1) -> (3,1)")
	var move_res: Dictionary = state.execute(BattleCommand.move("p_rowan", pass_path))
	t.assert_true(bool(move_res["ok"]), "Executing move through ally tile should succeed")
	t.assert_eq(state.get_unit("p_rowan").pos, Vector2i(3, 1))

	# Roll back player move so we test player healing ally & AI targeting cleanly
	t.assert_true(bool(state.rollback(1)["ok"]))
	var ally_u: UnitInstance = state.get_unit("a_guard")
	ally_u.hp = 15
	# Player can use vulnerary (bag index 1) on adjacent wounded green ally!
	var heal_ally_val: Dictionary = state.validate_command(BattleCommand.use_item("p_rowan", 1, "a_guard"))
	t.assert_true(bool(heal_ally_val["ok"]), "Player should be able to heal adjacent green ally with Vulnerary")

	# End player phase -> Enemy Phase: enemy at (5, 1) approaches/attacks player/ally; ally blocks enemy pass-through!
	var e_reachable: Dictionary = state.get_reachable_tiles("e_brigand")
	t.assert_false(e_reachable.has(Vector2i(1, 1)), "Enemy cannot pass through ally at (2, 1)")
	t.assert_false(e_reachable.has(Vector2i(2, 1)), "Enemy cannot stop on ally at (2, 1)")

	# Place enemy at (3, 1) adjacent to ally at (2, 1) to test enemy AI attacking ally
	state.get_unit("e_brigand").pos = Vector2i(3, 1)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")

	var enemy_plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_brigand")
	t.assert_gt(enemy_plan.size(), 0)
	var enemy_last: BattleCommand = enemy_plan[enemy_plan.size() - 1]
	t.assert_eq(enemy_last.type, "attack", "Enemy AI should attack adjacent ally")
	t.assert_eq(String(enemy_last.payload.get("target_id", "")), "a_guard", "Enemy AI should target ally unit")
	for cmd: BattleCommand in enemy_plan:
		t.assert_true(bool(state.execute(cmd)["ok"]), "Enemy AI command should execute cleanly")

	# Now it should be Ally Phase!
	t.assert_eq(state.get_current_faction(), "ally", "Phase should advance from enemy to ally")
	# Wound player heavily so a buggy AI would want to kill player; verify ally AI ONLY targets enemy!
	state.get_unit("p_rowan").hp = 1
	var ally_plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "a_guard")
	t.assert_gt(ally_plan.size(), 0)
	var ally_last: BattleCommand = ally_plan[ally_plan.size() - 1]
	t.assert_eq(ally_last.type, "attack", "Ally AI should attack hostile enemy")
	t.assert_eq(String(ally_last.payload.get("target_id", "")), "e_brigand", "Ally AI must NEVER target player")
	for cmd: BattleCommand in ally_plan:
		t.assert_true(bool(state.execute(cmd)["ok"]), "Ally AI command should execute cleanly")

	t.assert_eq(state.get_current_faction(), "player", "After Ally Phase completes, turn wraps back to Player Phase")
	t.assert_eq(state.get_turn_number(), 2)


func _test_three_faction_victory_defeat(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_def: MapDef = MapDef.from_dict({
		"id": "test_three_faction_endings",
		"name": "Victory Defeat Test",
		"width": 6,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy", "ally"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "a_1", "character_id": "rowan", "faction": "ally", "x": 1, "y": 2 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 1 },
		],
	})
	reg._maps[map_def.id] = map_def

	# 1. Victory triggers when all enemies fall, even when ally died earlier
	var state_win: BattleState = BattleState.new()
	state_win.setup(reg, map_def.id, 501)
	state_win.get_unit("a_1").hp = 0
	state_win.get_unit("a_1").alive = false
	state_win.get_unit("e_1").hp = 5 # Guaranteed kill by p_1

	var win_res: Dictionary = state_win.execute(BattleCommand.attack("p_1", "e_1"))
	t.assert_true(bool(win_res["ok"]))
	t.assert_true(state_win.battle_over, "Victory must trigger when 0 living enemies remain")
	t.assert_eq(state_win.winner_faction, "player")

	# 2. Defeat triggers when 0 living player units remain, even while ally is still alive
	var state_lose: BattleState = BattleState.new()
	state_lose.setup(reg, map_def.id, 502)
	state_lose.get_unit("p_1").hp = 1
	state_lose.get_unit("e_1").pos = Vector2i(2, 1)
	# Give enemy 100% hit override so defeat is guaranteed on enemy attack
	var sure_hit_item: ItemDef = _register_skill_accessory(reg, {
		"id": "test_sure_hit",
		"name": "Sure Hit",
		"trigger": "on_forecast",
		"conditions": [],
		"effects": [
			{ "stat": "hit", "op": "override", "value": 100 },
		],
	}, "test_sure_hit_ring")
	state_lose.get_unit("e_1").equipment["accessory"] = ItemInstance.from_def(sure_hit_item, "sure_1")

	t.assert_true(bool(state_lose.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state_lose.get_current_faction(), "enemy")
	var lose_res: Dictionary = state_lose.execute(BattleCommand.attack("e_1", "p_1"))
	t.assert_true(bool(lose_res["ok"]))
	t.assert_false(state_lose.get_unit("p_1").alive)
	t.assert_true(state_lose.get_unit("a_1").alive, "Ally unit is still alive")
	t.assert_true(state_lose.battle_over, "Defeat must trigger when 0 living player units remain")
	t.assert_eq(state_lose.winner_faction, "enemy")


func _test_unit_edge_cases(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var cap: int = reg.get_ruleset().bag_capacity # 6

	# 1. change_class MUST refuse when bag is full with NO compatible weapon (zero item loss!)
	var rowan: UnitInstance = _spawn(reg, "p_rowan_cc", "rowan", "player", Vector2i(1, 1))
	var vuln_def: ItemDef = reg.get_item_def("vulnerary")
	rowan.bag.clear()
	for i: int in range(cap):
		rowan.bag.append(ItemInstance.from_def(vuln_def, "v_%d" % i))
	t.assert_eq(rowan.bag.size(), cap)
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")

	var refused: bool = rowan.change_class("archer", reg)
	t.assert_false(refused, "change_class must return false when bag is full and no compatible weapon exists")
	t.assert_eq(rowan.active_class_id, "vanguard", "Refused class change must not mutate active_class_id")
	t.assert_false(rowan.job_xp.has("archer"), "Refused class change must not pollute job_xp")
	t.assert_not_null(rowan.get_equipped_weapon(), "Refused class change must preserve equipped weapon")
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(rowan.bag.size(), cap, "Bag contents must remain completely intact")

	# 2. change_class MUST SUCCEED when bag is full BUT contains a compatible weapon (swaps cleanly!)
	var bow_def: ItemDef = reg.get_item_def("iron_bow")
	rowan.bag[cap - 1] = ItemInstance.from_def(bow_def, "swap_bow")
	var allowed: bool = rowan.change_class("archer", reg)
	t.assert_true(allowed, "change_class should succeed when full bag has a compatible weapon to swap")
	t.assert_eq(rowan.active_class_id, "archer")
	t.assert_not_null(rowan.get_equipped_weapon())
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_bow", "Compatible bow from full bag should equip")
	t.assert_eq(rowan.bag.size(), cap, "Old sword should occupy the freed slot in bag")
	var found_sword: bool = false
	for item: ItemInstance in rowan.bag:
		if item.item_id == "iron_sword":
			found_sword = true
			break
	t.assert_true(found_sword, "Old iron_sword must be preserved in bag after full-bag swap")

	# 3. auto_equip_next_weapon MUST clamp HP when a modded +HP weapon breaks
	var vitality_blade_def: ItemDef = ItemDef.from_dict({
		"id": "test_vitality_sword",
		"name": "Vitality Sword",
		"item_type": "weapon",
		"weapon_category": "sword",
		"damage_type": "physical",
		"might": 6,
		"hit": 90,
		"crit": 0,
		"weight": 5,
		"min_range": 1,
		"max_range": 1,
		"max_uses": 1,
		"stat_bonuses": { "hp": 10 },
	})
	reg._items["test_vitality_sword"] = vitality_blade_def

	var rowan_hp: UnitInstance = _spawn(reg, "p_rowan_hp", "rowan", "player", Vector2i(2, 2))
	var base_max_hp: int = rowan_hp.get_max_hp(reg) # 26
	rowan_hp.equipment["weapon"] = ItemInstance.from_def(vitality_blade_def, "vit_sword_1")
	t.assert_eq(rowan_hp.get_max_hp(reg), base_max_hp + 10, "Modded +10 HP weapon should increase max HP")
	rowan_hp.hp = base_max_hp + 10 # 36

	# Break the +10 HP weapon -> auto_equip_next_weapon swaps in steel_sword and clamps HP to 26
	t.assert_true(rowan_hp.get_equipped_weapon().consume_use(1))
	var replacement: ItemInstance = rowan_hp.auto_equip_next_weapon(reg)
	t.assert_not_null(replacement)
	t.assert_eq(replacement.item_id, "steel_sword")
	t.assert_eq(rowan_hp.get_max_hp(reg), base_max_hp)
	t.assert_eq(rowan_hp.hp, base_max_hp, "auto_equip_next_weapon must clamp HP down to new max_hp")

	# Also verify HP clamping when +10 HP weapon breaks with NO backup weapon in bag
	rowan_hp.bag.clear()
	rowan_hp.equipment["weapon"] = ItemInstance.from_def(vitality_blade_def, "vit_sword_2")
	rowan_hp.hp = base_max_hp + 10
	t.assert_true(rowan_hp.get_equipped_weapon().consume_use(1))
	var no_replacement: ItemInstance = rowan_hp.auto_equip_next_weapon(reg)
	t.assert_null(no_replacement)
	t.assert_eq(rowan_hp.hp, base_max_hp, "auto_equip_next_weapon must clamp HP even when no backup weapon exists")


func _test_player_class_change_gating(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg.get_class_def("orc_chieftain") == null:
		reg._classes["orc_chieftain"] = ClassDef.from_dict({
			"id": "orc_chieftain",
			"name": "Orc Chieftain",
			"movement_type": "infantry",
			"weapon_categories": ["axe"],
			"tags": ["infantry", "orc"],
			"base_stats": { "hp": 30, "str": 11, "mov": 5 },
		})

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 606)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan)
	t.assert_eq(rowan.active_class_id, "vanguard")

	for restricted_id: String in [
		"frost_monarch", "veil_queen", "orc_chieftain", "knight_boss",
		"goblin_shaman", "skeleton_warrior",
	]:
		t.assert_false(state.is_class_playable(restricted_id), "%s must not be playable" % restricted_id)
	for playable_id: String in [
		"vanguard", "cavalier", "archer", "mage", "knight", "brigand",
		"paladin", "ironbreaker", "berserker", "dark_mage", "wyvern_rider",
		"frost_warden", "night_ranger", "lantern_warden",
		"rogue", "blade_master", "dragoon", "war_monk", "bard", "alchemist", "beast_tamer", "siege_engineer",
	]:
		t.assert_true(state.is_class_playable(playable_id), "%s must remain playable" % playable_id)

	var allowed: Array[String] = state.get_allowed_class_ids("player_1")
	t.assert_true(allowed.has("vanguard"))
	t.assert_true(allowed.has("cavalier"))
	t.assert_true(allowed.has("archer"))
	t.assert_true(allowed.has("night_ranger"))
	for restricted_id: String in ["frost_monarch", "veil_queen", "orc_chieftain", "skeleton_warrior", "goblin_shaman"]:
		t.assert_false(allowed.has(restricted_id), "Allowed classes must exclude %s" % restricted_id)
	var sorted_allowed: Array[String] = allowed.duplicate()
	sorted_allowed.sort()
	t.assert_eq(allowed, sorted_allowed, "Allowed class IDs must be sorted")

	for restricted_id: String in ["frost_monarch", "veil_queen", "orc_chieftain"]:
		var cls_def: ClassDef = reg.get_class_def(restricted_id)
		t.assert_not_null(cls_def)
		var val: Dictionary = state.validate_command(BattleCommand.change_class("player_1", restricted_id))
		t.assert_false(bool(val.get("ok", true)), "Player must not change into %s" % restricted_id)
		t.assert_eq(
			String(val.get("error", "")),
			"Class '%s' is not available for player class change." % cls_def.name
		)
		var res: Dictionary = state.execute(BattleCommand.change_class("player_1", restricted_id))
		t.assert_false(bool(res.get("ok", true)))
		t.assert_eq(rowan.active_class_id, "vanguard", "Rejected class change must not mutate active class")

	var valid_res: Dictionary = state.execute(BattleCommand.change_class("player_1", "cavalier"))
	t.assert_true(bool(valid_res.get("ok", false)), "Player must still switch between playable classes")
	t.assert_eq(rowan.active_class_id, "cavalier")
	var back_res: Dictionary = state.execute(BattleCommand.change_class("player_1", "vanguard"))
	t.assert_true(bool(back_res.get("ok", false)), "Player must be able to switch back to starting class")
	t.assert_eq(rowan.active_class_id, "vanguard")


func _test_assist_shove_reposition(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_assist_state(
		reg,
		"test_assist_shove_repo",
		8,
		6,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_ally1", "character_id": "lyra", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "p_block", "character_id": "maren", "faction": "player", "x": 4, "y": 2 },
			{ "unit_id": "p_cav", "character_id": "cavalier_1", "faction": "player", "x": 1, "y": 4 },
			{ "unit_id": "p_ally2", "character_id": "rowan", "faction": "player", "x": 2, "y": 4 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		{},
		701
	)

	var vanguard_skills: Array[String] = state.get_unit_assist_skills("p_vanguard")
	t.assert_eq(vanguard_skills.size(), 2)
	t.assert_true(vanguard_skills.has("shove"))
	t.assert_true(vanguard_skills.has("rally"))
	t.assert_empty(state.get_unit_assist_skills("p_ally1"), "Archer has no built-in assists")
	var cav_skills: Array[String] = state.get_unit_assist_skills("p_cav")
	t.assert_eq(cav_skills.size(), 1)
	t.assert_true(cav_skills.has("reposition"))

	# Occupied shove destination blocks the target; rally still has an adjacent ally.
	t.assert_empty(state.get_assist_targets("p_vanguard", "shove"))
	var rally_targets: Array[String] = state.get_assist_targets("p_vanguard", "rally")
	t.assert_eq(rally_targets.size(), 1)
	t.assert_true(rally_targets.has("p_ally1"))
	var blocked_available: Array[Dictionary] = state.get_available_assists("p_vanguard")
	t.assert_eq(blocked_available.size(), 1)
	t.assert_eq(String(blocked_available[0]["id"]), "rally")
	t.assert_eq(String(blocked_available[0]["label"]), "Rally")
	var blocked_val: Dictionary = state.validate_command(
		BattleCommand.assist("p_vanguard", "shove", "p_ally1")
	)
	t.assert_false(bool(blocked_val["ok"]), "Shove into occupied tile must be rejected")
	var blocked_res: Dictionary = state.execute(
		BattleCommand.assist("p_vanguard", "shove", "p_ally1")
	)
	t.assert_false(bool(blocked_res["ok"]))
	t.assert_eq(state.get_undo_depth(), 0, "Rejected assist must not push an undo snapshot")

	# Remove the blocker and verify shove target + available assist metadata.
	var blocker: UnitInstance = state.get_unit("p_block")
	blocker.hp = 0
	blocker.alive = false
	var shove_targets: Array[String] = state.get_assist_targets("p_vanguard", "shove")
	t.assert_eq(shove_targets.size(), 1)
	t.assert_true(shove_targets.has("p_ally1"))
	var available: Array[Dictionary] = state.get_available_assists("p_vanguard")
	t.assert_eq(available.size(), 2)
	t.assert_eq(String(available[0]["id"]), "shove")
	t.assert_eq(String(available[0]["label"]), "Shove")
	t.assert_true((available[0]["targets"] as Array).has("p_ally1"))

	var shove_res: Dictionary = state.execute(
		BattleCommand.assist("p_vanguard", "shove", "p_ally1")
	)
	t.assert_true(bool(shove_res["ok"]), "Shove should execute: %s" % String(shove_res["error"]))
	var shove_events: Array[Dictionary] = _filter_events(shove_res["events"] as Array[Dictionary], "unit_assisted")
	t.assert_eq(shove_events.size(), 1)
	t.assert_eq(String(shove_events[0]["assist_id"]), "shove")
	t.assert_eq(String(shove_events[0]["unit_id"]), "p_vanguard")
	t.assert_eq(String(shove_events[0]["target_id"]), "p_ally1")
	t.assert_eq(shove_events[0]["from_pos"], Vector2i(3, 2))
	t.assert_eq(shove_events[0]["to_pos"], Vector2i(4, 2))
	var vg_after: UnitInstance = state.get_unit("p_vanguard")
	t.assert_eq(state.get_unit("p_ally1").pos, Vector2i(4, 2), "Shove pushes target one tile away")
	t.assert_true(vg_after.has_acted, "Shove ends actor's turn")
	t.assert_false(state.get_unit("p_ally1").has_acted, "Shove must not consume target's action")
	t.assert_eq(vg_after.xp, 10)
	t.assert_eq(int(vg_after.job_xp.get("vanguard", 0)), 10)
	var shove_jxp: Array[Dictionary] = _filter_events(
		shove_res["events"] as Array[Dictionary],
		"job_xp_gained"
	)
	t.assert_eq(shove_jxp.size(), 1)
	t.assert_eq(int(shove_jxp[0]["gained"]), 10)

	# Rollback restores exact target position, action flags, and earned XP.
	t.assert_true(bool(state.rollback(1)["ok"]))
	vg_after = state.get_unit("p_vanguard")
	t.assert_eq(state.get_unit("p_ally1").pos, Vector2i(3, 2), "Rollback must restore shoved position")
	t.assert_eq(vg_after.pos, Vector2i(2, 2))
	t.assert_false(vg_after.has_acted)
	t.assert_eq(vg_after.xp, 0)
	t.assert_eq(int(vg_after.job_xp.get("vanguard", 0)), 0)
	t.assert_true(state.used_rollback)

	# Reposition pulls the adjacent ally to the tile directly behind the actor.
	var repo_targets: Array[String] = state.get_assist_targets("p_cav", "reposition")
	t.assert_eq(repo_targets.size(), 1)
	t.assert_true(repo_targets.has("p_ally2"))
	var repo_res: Dictionary = state.execute(
		BattleCommand.assist("p_cav", "reposition", "p_ally2")
	)
	t.assert_true(bool(repo_res["ok"]), "Reposition should execute: %s" % String(repo_res["error"]))
	var repo_events: Array[Dictionary] = _filter_events(repo_res["events"] as Array[Dictionary], "unit_assisted")
	t.assert_eq(repo_events.size(), 1)
	t.assert_eq(String(repo_events[0]["assist_id"]), "reposition")
	t.assert_eq(String(repo_events[0]["unit_id"]), "p_cav")
	t.assert_eq(String(repo_events[0]["target_id"]), "p_ally2")
	t.assert_eq(repo_events[0]["from_pos"], Vector2i(2, 4))
	t.assert_eq(repo_events[0]["to_pos"], Vector2i(0, 4))
	var cav_after: UnitInstance = state.get_unit("p_cav")
	t.assert_eq(state.get_unit("p_ally2").pos, Vector2i(0, 4), "Reposition places ally behind actor")
	t.assert_eq(cav_after.pos, Vector2i(1, 4), "Reposition must not move actor")
	t.assert_true(cav_after.has_acted)
	t.assert_eq(cav_after.xp, 10)
	t.assert_eq(int(cav_after.job_xp.get("cavalier", 0)), 10)

	t.assert_true(bool(state.rollback(1)["ok"]))
	cav_after = state.get_unit("p_cav")
	t.assert_eq(state.get_unit("p_ally2").pos, Vector2i(2, 4), "Rollback must restore repositioned ally")
	t.assert_eq(cav_after.pos, Vector2i(1, 4))
	t.assert_false(cav_after.has_acted)
	t.assert_eq(cav_after.xp, 0)
	t.assert_eq(int(cav_after.job_xp.get("cavalier", 0)), 0)


func _test_assist_rally(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_assist_state(
		reg,
		"test_assist_rally",
		8,
		6,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_ally1", "character_id": "lyra", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "p_ally2", "character_id": "maren", "faction": "player", "x": 2, "y": 3 },
			{ "unit_id": "p_far", "character_id": "lyra", "faction": "player", "x": 6, "y": 5 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 7, "y": 5 },
		],
		{},
		702
	)

	var ally1: UnitInstance = state.get_unit("p_ally1")
	var ally2: UnitInstance = state.get_unit("p_ally2")
	var str_before: int = ally1.get_stat("str", reg)
	var mag_before: int = ally1.get_stat("mag", reg)
	var def_before: int = ally1.get_stat("def", reg)
	var res_before: int = ally1.get_stat("res", reg)

	var targets: Array[String] = state.get_assist_targets("p_vanguard", "rally")
	t.assert_eq(targets.size(), 2)
	t.assert_true(targets.has("p_ally1"))
	t.assert_true(targets.has("p_ally2"))
	t.assert_false(targets.has("p_far"), "Rally must only affect adjacent living allies")

	var rally_res: Dictionary = state.execute(
		BattleCommand.assist("p_vanguard", "rally", "p_ally1")
	)
	t.assert_true(bool(rally_res["ok"]), "Rally should execute: %s" % String(rally_res["error"]))
	var events: Array[Dictionary] = rally_res["events"] as Array[Dictionary]
	var assist_evs: Array[Dictionary] = _filter_events(events, "unit_assisted")
	t.assert_eq(assist_evs.size(), 1)
	t.assert_eq(String(assist_evs[0]["assist_id"]), "rally")
	t.assert_eq(String(assist_evs[0]["unit_id"]), "p_vanguard")
	t.assert_eq(String(assist_evs[0]["target_id"]), "p_ally1")
	var affected: Array = assist_evs[0]["affected_ids"] as Array
	t.assert_eq(affected.size(), 2)
	t.assert_true(affected.has("p_ally1"))
	t.assert_true(affected.has("p_ally2"))

	var status_evs: Array[Dictionary] = _filter_events(events, "status_applied")
	t.assert_eq(status_evs.size(), 4, "Each adjacent ally receives power_up and guard_up")
	var ally1_statuses: int = 0
	var ally2_statuses: int = 0
	for ev: Dictionary in status_evs:
		t.assert_eq(String(ev.get("source_id", "")), "p_vanguard")
		t.assert_eq(int(ev.get("turns", 0)), 2)
		t.assert_eq(int(ev.get("potency", 0)), 3)
		var sid: String = String(ev.get("status_id", ""))
		t.assert_true(sid == "power_up" or sid == "guard_up")
		if String(ev.get("unit_id", "")) == "p_ally1":
			ally1_statuses += 1
		elif String(ev.get("unit_id", "")) == "p_ally2":
			ally2_statuses += 1
	t.assert_eq(ally1_statuses, 2)
	t.assert_eq(ally2_statuses, 2)

	t.assert_true(ally1.has_status("power_up"))
	t.assert_true(ally1.has_status("guard_up"))
	t.assert_true(ally2.has_status("power_up"))
	t.assert_true(ally2.has_status("guard_up"))
	t.assert_false(state.get_unit("p_far").has_status("power_up"))
	t.assert_false(state.get_unit("p_vanguard").has_status("power_up"))
	t.assert_eq(ally1.get_stat("str", reg), str_before + 3)
	t.assert_eq(ally1.get_stat("mag", reg), mag_before + 3)
	t.assert_eq(ally1.get_stat("def", reg), def_before + 3)
	t.assert_eq(ally1.get_stat("res", reg), res_before + 3)

	var vanguard: UnitInstance = state.get_unit("p_vanguard")
	t.assert_true(vanguard.has_acted)
	t.assert_eq(vanguard.xp, 12)
	t.assert_eq(int(vanguard.job_xp.get("vanguard", 0)), 12)
	var xp_evs: Array[Dictionary] = _filter_events(events, "xp_gained")
	t.assert_eq(xp_evs.size(), 1)
	t.assert_eq(int(xp_evs[0]["gained"]), 12)
	var jxp_evs: Array[Dictionary] = _filter_events(events, "job_xp_gained")
	t.assert_eq(jxp_evs.size(), 1)
	t.assert_eq(int(jxp_evs[0]["gained"]), 12)

	# Rollback clears buffs and restores exact state.
	t.assert_true(bool(state.rollback(1)["ok"]))
	ally1 = state.get_unit("p_ally1")
	ally2 = state.get_unit("p_ally2")
	vanguard = state.get_unit("p_vanguard")
	t.assert_false(ally1.has_status("power_up"))
	t.assert_false(ally1.has_status("guard_up"))
	t.assert_false(ally2.has_status("power_up"))
	t.assert_false(ally2.has_status("guard_up"))
	t.assert_empty(ally1.get_status_effects())
	t.assert_eq(ally1.get_stat("str", reg), str_before)
	t.assert_eq(ally1.get_stat("def", reg), def_before)
	t.assert_false(vanguard.has_acted)
	t.assert_eq(vanguard.xp, 0)
	t.assert_eq(int(vanguard.job_xp.get("vanguard", 0)), 0)
	t.assert_eq(state.get_unit("p_ally1").pos, Vector2i(3, 2))
	t.assert_eq(state.get_unit("p_ally2").pos, Vector2i(2, 3))


func _test_assist_dance(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	if reg.get_class_def("dancer") == null:
		reg._classes["dancer"] = ClassDef.from_dict({
			"id": "dancer",
			"name": "Dancer",
			"movement_type": "infantry",
			"weapon_categories": [],
			"tags": ["infantry"],
			"base_stats": {
				"hp": 18, "str": 4, "mag": 4, "dex": 7, "spd": 9,
				"lck": 6, "def": 3, "res": 4, "mov": 6, "con": 5,
			},
			"mastery_xp": 100,
		})
	var state: BattleState = _make_assist_state(
		reg,
		"test_assist_dance",
		6,
		4,
		[],
		[
			{
				"unit_id": "p_dancer1", "character_id": "rowan", "faction": "player",
				"x": 1, "y": 1, "class_id": "dancer",
			},
			{
				"unit_id": "p_dancer2", "character_id": "lyra", "faction": "player",
				"x": 2, "y": 1, "class_id": "dancer",
			},
			{ "unit_id": "p_ally", "character_id": "maren", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		{},
		703
	)

	var dancer1: UnitInstance = state.get_unit("p_dancer1")
	var dancer2: UnitInstance = state.get_unit("p_dancer2")
	var ally: UnitInstance = state.get_unit("p_ally")
	t.assert_eq(dancer1.active_class_id, "dancer")
	var dancer_skills: Array[String] = state.get_unit_assist_skills("p_dancer1")
	t.assert_eq(dancer_skills.size(), 1)
	t.assert_true(dancer_skills.has("dance"))

	dancer2.has_acted = true
	ally.has_acted = true
	ally.has_moved = true

	var targets: Array[String] = state.get_assist_targets("p_dancer1", "dance")
	t.assert_eq(targets.size(), 1, "Only acted non-dancer allies are dance targets")
	t.assert_true(targets.has("p_ally"))
	t.assert_false(targets.has("p_dancer2"), "Acted dancer must never be a Dance target")
	var available: Array[Dictionary] = state.get_available_assists("p_dancer1")
	t.assert_eq(available.size(), 1)
	t.assert_eq(String(available[0]["id"]), "dance")
	t.assert_eq(String(available[0]["label"]), "Dance")

	var invalid_val: Dictionary = state.validate_command(
		BattleCommand.assist("p_dancer1", "dance", "p_dancer2")
	)
	t.assert_false(bool(invalid_val["ok"]), "Dance must reject dancer targets")
	var invalid_res: Dictionary = state.execute(
		BattleCommand.assist("p_dancer1", "dance", "p_dancer2")
	)
	t.assert_false(bool(invalid_res["ok"]))
	t.assert_eq(state.get_undo_depth(), 0)
	t.assert_true(state.get_unit("p_dancer2").has_acted)

	var dance_res: Dictionary = state.execute(
		BattleCommand.assist("p_dancer1", "dance", "p_ally")
	)
	t.assert_true(bool(dance_res["ok"]), "Dance should execute: %s" % String(dance_res["error"]))
	var events: Array[Dictionary] = dance_res["events"] as Array[Dictionary]
	var assist_evs: Array[Dictionary] = _filter_events(events, "unit_assisted")
	t.assert_eq(assist_evs.size(), 1)
	t.assert_eq(String(assist_evs[0]["assist_id"]), "dance")
	t.assert_eq(String(assist_evs[0]["unit_id"]), "p_dancer1")
	t.assert_eq(String(assist_evs[0]["target_id"]), "p_ally")

	ally = state.get_unit("p_ally")
	dancer1 = state.get_unit("p_dancer1")
	dancer2 = state.get_unit("p_dancer2")
	t.assert_false(ally.has_acted, "Dance must refresh target's action")
	t.assert_false(ally.has_moved, "Dance must refresh target's movement")
	t.assert_true(state.can_unit_act("p_ally"), "Danced ally should be able to act again")
	t.assert_eq(state.get_current_faction(), "player")
	t.assert_true(dancer1.has_acted, "Dance consumes the dancer's action")
	t.assert_true(dancer2.has_acted, "Other dancer remains acted")
	t.assert_eq(dancer1.xp, 20)
	t.assert_eq(int(dancer1.job_xp.get("dancer", 0)), 20)
	var xp_evs: Array[Dictionary] = _filter_events(events, "xp_gained")
	t.assert_eq(xp_evs.size(), 1)
	t.assert_eq(int(xp_evs[0]["gained"]), 20)
	var jxp_evs: Array[Dictionary] = _filter_events(events, "job_xp_gained")
	t.assert_eq(jxp_evs.size(), 1)
	t.assert_eq(int(jxp_evs[0]["gained"]), 20)
	t.assert_true(jxp_evs[0]["newly_unlocked_skills"] is Array)

	t.assert_true(bool(state.rollback(1)["ok"]))
	ally = state.get_unit("p_ally")
	dancer1 = state.get_unit("p_dancer1")
	t.assert_true(ally.has_acted)
	t.assert_true(ally.has_moved)
	t.assert_false(dancer1.has_acted)
	t.assert_eq(dancer1.xp, 0)
	t.assert_eq(int(dancer1.job_xp.get("dancer", 0)), 0)


func _test_assist_seize_victory(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var shove_state: BattleState = _make_assist_state(
		reg,
		"test_assist_shove_seize",
		6,
		4,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 1 },
			{ "unit_id": "p_ally", "character_id": "lyra", "faction": "player", "x": 3, "y": 1 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		{ "type": "seize", "tile_x": 4, "tile_y": 1, "label": "Seize the gate" },
		704
	)
	var shove_res: Dictionary = shove_state.execute(
		BattleCommand.assist("p_vanguard", "shove", "p_ally")
	)
	t.assert_true(bool(shove_res["ok"]), "Shove onto seize tile should execute")
	t.assert_eq(shove_state.get_unit("p_ally").pos, Vector2i(4, 1))
	t.assert_true(shove_state.battle_over, "Shoving ally onto seize tile must end battle")
	t.assert_eq(shove_state.winner_faction, "player")
	var shove_ended: Array[Dictionary] = _filter_events(
		shove_res["events"] as Array[Dictionary],
		"battle_ended"
	)
	t.assert_eq(shove_ended.size(), 1)
	t.assert_eq(String(shove_ended[0]["winner_faction"]), "player")

	var repo_state: BattleState = _make_assist_state(
		reg,
		"test_assist_reposition_seize",
		6,
		4,
		[],
		[
			{ "unit_id": "p_cav", "character_id": "cavalier_1", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "p_ally", "character_id": "rowan", "faction": "player", "x": 2, "y": 1 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 3 },
		],
		{ "type": "seize", "tile_x": 0, "tile_y": 1, "label": "Seize the gate" },
		705
	)
	var repo_res: Dictionary = repo_state.execute(
		BattleCommand.assist("p_cav", "reposition", "p_ally")
	)
	t.assert_true(bool(repo_res["ok"]), "Reposition onto seize tile should execute")
	t.assert_eq(repo_state.get_unit("p_ally").pos, Vector2i(0, 1))
	t.assert_true(repo_state.battle_over, "Repositioning ally onto seize tile must end battle")
	t.assert_eq(repo_state.winner_faction, "player")
	var repo_ended: Array[Dictionary] = _filter_events(
		repo_res["events"] as Array[Dictionary],
		"battle_ended"
	)
	t.assert_eq(repo_ended.size(), 1)
	t.assert_eq(String(repo_ended[0]["winner_faction"]), "player")


func _test_ai_dance_assist(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_assist_state(
		reg,
		"test_ai_dance_assist",
		10,
		5,
		[],
		[
			{
				"unit_id": "p_dancer",
				"character_id": "rowan",
				"faction": "player",
				"x": 2,
				"y": 2,
				"class_id": "dancer",
			},
			{ "unit_id": "p_ally", "character_id": "lyra", "faction": "player", "x": 1, "y": 2 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 4 },
		],
		{},
		707
	)

	var ally: UnitInstance = state.get_unit("p_ally")
	t.assert_not_null(ally)
	t.assert_true(bool(state.execute(BattleCommand.wait("p_ally"))["ok"]))
	t.assert_true(ally.has_acted, "Ally should be acted before Dance")
	t.assert_true(state.can_unit_act("p_dancer"), "Dancer should still be able to act")

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "p_dancer")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "p_dancer")
	t.assert_gt(float(plan_a.size()), 0.0, "Dancer AI should produce an action plan")
	t.assert_eq(plan_a.size(), plan_b.size(), "Dancer AI must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())

	var last_cmd: BattleCommand = plan_a[plan_a.size() - 1]
	t.assert_eq(last_cmd.type, "assist", "Dancer AI should emit an assist command")
	t.assert_eq(String(last_cmd.payload.get("assist_id", "")), "dance")
	t.assert_eq(String(last_cmd.payload.get("target_id", "")), "p_ally")

	var last_events: Array[Dictionary] = []
	for cmd: BattleCommand in plan_a:
		var res: Dictionary = state.execute(cmd)
		t.assert_true(bool(res.get("ok", false)), "Dance AI command failed: %s" % String(res.get("error", "")))
		last_events = res.get("events", []) as Array[Dictionary]
	var assist_evs: Array[Dictionary] = _filter_events(last_events, "unit_assisted")
	t.assert_eq(assist_evs.size(), 1)
	t.assert_eq(String(assist_evs[0].get("assist_id", "")), "dance")
	ally = state.get_unit("p_ally")
	t.assert_false(ally.has_acted, "Dance should refresh the acted ally")
	t.assert_false(ally.has_moved)
	t.assert_true(state.can_unit_act("p_ally"), "Danced ally should be able to act again")
	t.assert_true(state.get_unit("p_dancer").has_acted, "Dance should consume the dancer's action")


func _test_ai_rally_assist(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = _make_assist_state(
		reg,
		"test_ai_rally_assist",
		10,
		5,
		[],
		[
			{ "unit_id": "p_vanguard", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_ally1", "character_id": "lyra", "faction": "player", "x": 3, "y": 2 },
			{ "unit_id": "p_ally2", "character_id": "maren", "faction": "player", "x": 2, "y": 3 },
			{ "unit_id": "e_far", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 4 },
		],
		{},
		708
	)

	var plan_a: Array[BattleCommand] = AiController.decide_unit_actions(state, "p_vanguard")
	var plan_b: Array[BattleCommand] = AiController.decide_unit_actions(state, "p_vanguard")
	t.assert_gt(float(plan_a.size()), 0.0, "Vanguard AI should produce an action plan")
	t.assert_eq(plan_a.size(), plan_b.size(), "Rally AI must be deterministic")
	for i: int in range(plan_a.size()):
		t.assert_eq(plan_a[i].serialize(), plan_b[i].serialize())

	var last_cmd: BattleCommand = plan_a[plan_a.size() - 1]
	t.assert_eq(last_cmd.type, "assist")
	t.assert_eq(String(last_cmd.payload.get("assist_id", "")), "rally")
	var target_id: String = String(last_cmd.payload.get("target_id", ""))
	t.assert_true(target_id == "p_ally1" or target_id == "p_ally2", "Rally target should be an unbuffed adjacent ally")

	var last_events: Array[Dictionary] = []
	for cmd: BattleCommand in plan_a:
		var res: Dictionary = state.execute(cmd)
		t.assert_true(bool(res.get("ok", false)), "Rally AI command failed: %s" % String(res.get("error", "")))
		last_events = res.get("events", []) as Array[Dictionary]
	var ally1: UnitInstance = state.get_unit("p_ally1")
	var ally2: UnitInstance = state.get_unit("p_ally2")
	t.assert_true(ally1.has_status("power_up"), "Adjacent ally 1 should gain power_up")
	t.assert_true(ally1.has_status("guard_up"), "Adjacent ally 1 should gain guard_up")
	t.assert_true(ally2.has_status("power_up"), "Adjacent ally 2 should gain power_up")
	t.assert_true(ally2.has_status("guard_up"), "Adjacent ally 2 should gain guard_up")
	t.assert_true(state.get_unit("p_vanguard").has_acted, "Rally should end the actor's turn")
	var assist_evs: Array[Dictionary] = _filter_events(last_events, "unit_assisted")
	t.assert_eq(assist_evs.size(), 1)
	t.assert_eq(String(assist_evs[0].get("assist_id", "")), "rally")
	t.assert_eq((assist_evs[0].get("affected_ids", []) as Array).size(), 2)


func _test_ai_terrain_siege(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for blocker_id: String in ["barricade", "cracked_wall"]:
		var map_id: String = "test_ai_terrain_%s" % blocker_id
		var state: BattleState = _make_terrain_siege_state(reg, map_id, blocker_id)
		t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
		t.assert_eq(state.get_current_faction(), "enemy")

		var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_ai")
		t.assert_gt(float(plan.size()), 0.0, "AI should plan an action against %s" % blocker_id)
		var last_cmd: BattleCommand = plan[plan.size() - 1]
		t.assert_eq(
			last_cmd.type,
			"attack_terrain",
			"AI should break blocking %s toward hostiles" % blocker_id
		)
		t.assert_eq(last_cmd.payload.get("target_pos"), Vector2i(2, 1))
		for cmd: BattleCommand in plan:
			var res: Dictionary = state.execute(cmd)
			t.assert_true(
				bool(res.get("ok", false)),
				"Terrain siege AI command failed for %s: %s" % [blocker_id, String(res.get("error", ""))]
			)
		var expected_terrain: String = "plains" if blocker_id == "barricade" else "rubble"
		t.assert_eq(
			state.grid.get_terrain_id(Vector2i(2, 1)),
			expected_terrain,
			"%s should be destroyed and transformed into %s" % [blocker_id, expected_terrain]
		)
		t.assert_true(state.get_unit("e_ai").has_acted, "Terrain attack should consume AI unit turn")


func _test_ai_guard_antikite_swap(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)

	# 1. Idle guard knight_boss with iron_lance and javelin in bag swaps to javelin
	# when an enemy archer threatens from range 2, staying on its guard tile.
	var state: BattleState = _make_assist_state(
		reg,
		"test_guard_antikite_swap",
		10,
		6,
		[],
		[
			{ "unit_id": "p_archer", "character_id": "lyra", "faction": "player", "x": 5, "y": 5 },
			{
				"unit_id": "e_guard", "character_id": "knight_boss", "faction": "enemy",
				"x": 5, "y": 2, "ai_profile": "guard",
			},
			{ "unit_id": "e_partner", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 5 },
		],
		{},
		721
	)
	t.assert_true(bool(state.execute(BattleCommand.end_phase())["ok"]))
	t.assert_eq(state.get_current_faction(), "enemy")
	var guard: UnitInstance = state.get_unit("e_guard")
	t.assert_not_null(guard)
	t.assert_eq(guard.ai_profile, "guard")
	t.assert_eq(guard.get_equipped_weapon().item_id, "iron_lance")
	var javelin_index: int = -1
	for i: int in range(guard.bag.size()):
		if guard.bag[i] != null and guard.bag[i].item_id == "javelin":
			javelin_index = i
			break
	t.assert_true(javelin_index >= 0, "knight_boss should start with javelin in bag")
	var guard_post: Vector2i = guard.pos

	var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e_guard")
	t.assert_eq(plan.size(), 2, "Guard should equip ranged counter and wait")
	if plan.size() == 2:
		t.assert_eq(plan[0].type, "equip_weapon")
		t.assert_eq(int(plan[0].payload.get("bag_index", -1)), javelin_index)
		t.assert_eq(plan[1].type, "wait")
	for cmd: BattleCommand in plan:
		var res: Dictionary = state.execute(cmd)
		t.assert_true(bool(res.get("ok", false)), "Guard antikite command failed: %s" % String(res.get("error", "")))
	t.assert_eq(state.get_unit("e_guard").pos, guard_post, "Guard must stay on its post")
	t.assert_eq(state.get_unit("e_guard").get_equipped_weapon().item_id, "javelin")
	t.assert_true(state.get_unit("e_guard").has_acted, "Guard wait should consume its action")

	# 2. Prefer a 1..2 weapon (javelin) over a 2..2-only weapon listed earlier in bag.
	var orb_def: ItemDef = ItemDef.from_dict({
		"id": "test_ranged_orb",
		"name": "Ranged Orb",
		"item_type": "weapon",
		"weapon_category": "lance",
		"damage_type": "physical",
		"might": 3,
		"hit": 80,
		"crit": 0,
		"weight": 3,
		"min_range": 2,
		"max_range": 2,
		"max_uses": 20,
	})
	reg._items["test_ranged_orb"] = orb_def
	var prefer_state: BattleState = _make_assist_state(
		reg,
		"test_guard_antikite_prefer",
		10,
		6,
		[],
		[
			{ "unit_id": "p_archer", "character_id": "lyra", "faction": "player", "x": 5, "y": 5 },
			{
				"unit_id": "e_guard", "character_id": "knight_boss", "faction": "enemy",
				"x": 5, "y": 2, "ai_profile": "guard",
			},
			{ "unit_id": "e_partner", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 5 },
		],
		{},
		722
	)
	t.assert_true(bool(prefer_state.execute(BattleCommand.end_phase())["ok"]))
	var prefer_guard: UnitInstance = prefer_state.get_unit("e_guard")
	prefer_guard.bag.insert(0, ItemInstance.from_def(orb_def, "test_orb_inst"))
	var prefer_plan: Array[BattleCommand] = AiController.decide_unit_actions(prefer_state, "e_guard")
	t.assert_eq(prefer_plan.size(), 2)
	t.assert_eq(prefer_plan[0].type, "equip_weapon")
	t.assert_eq(int(prefer_plan[0].payload.get("bag_index", -1)), 1, "1..2 javelin should be preferred over 2..2-only orb")
	for cmd: BattleCommand in prefer_plan:
		t.assert_true(bool(prefer_state.execute(cmd)["ok"]))
	t.assert_eq(prefer_state.get_unit("e_guard").get_equipped_weapon().item_id, "javelin")

	# 3. No ranged threat nearby -> guard waits without swapping weapons.
	var safe_state: BattleState = _make_assist_state(
		reg,
		"test_guard_antikite_safe",
		10,
		6,
		[],
		[
			{ "unit_id": "p_melee", "character_id": "rowan", "faction": "player", "x": 0, "y": 2 },
			{
				"unit_id": "e_guard", "character_id": "knight_boss", "faction": "enemy",
				"x": 5, "y": 2, "ai_profile": "guard",
			},
			{ "unit_id": "e_partner", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 5 },
		],
		{},
		723
	)
	t.assert_true(bool(safe_state.execute(BattleCommand.end_phase())["ok"]))
	var safe_guard: UnitInstance = safe_state.get_unit("e_guard")
	var safe_plan: Array[BattleCommand] = AiController.decide_unit_actions(safe_state, "e_guard")
	t.assert_eq(safe_plan.size(), 1, "Guard with no ranged threat nearby should only wait")
	if safe_plan.size() == 1:
		t.assert_eq(safe_plan[0].type, "wait")
	t.assert_eq(safe_guard.get_equipped_weapon().item_id, "iron_lance", "Guard must not pre-swap without a ranged threat")
	t.assert_eq(safe_guard.pos, Vector2i(5, 2))

	# 4. Guard already wielding a range-2 weapon does not swap again; it simply waits.
	var armed_state: BattleState = _make_assist_state(
		reg,
		"test_guard_antikite_already_armed",
		10,
		6,
		[],
		[
			{ "unit_id": "p_archer", "character_id": "lyra", "faction": "player", "x": 5, "y": 5 },
			{
				"unit_id": "e_guard", "character_id": "knight_boss", "faction": "enemy",
				"x": 5, "y": 2, "ai_profile": "guard",
			},
			{ "unit_id": "e_partner", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 5 },
		],
		{},
		724
	)
	t.assert_true(bool(armed_state.execute(BattleCommand.end_phase())["ok"]))
	var armed_guard: UnitInstance = armed_state.get_unit("e_guard")
	var javelin_def: ItemDef = reg.get_item_def("javelin")
	armed_guard.equipment["weapon"] = ItemInstance.from_def(javelin_def, "armed_javelin")
	var armed_plan: Array[BattleCommand] = AiController.decide_unit_actions(armed_state, "e_guard")
	t.assert_eq(armed_plan.size(), 1)
	if armed_plan.size() == 1:
		t.assert_eq(armed_plan[0].type, "wait")
	t.assert_eq(armed_guard.get_equipped_weapon().item_id, "javelin")
