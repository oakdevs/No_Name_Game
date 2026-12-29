extends RefCounted
## Headless unit tests for ModifierEngine, CombatForecast, and CombatResolver.


func run_tests(t: TestContext) -> void:
	t.run_case("weapon_triangle_advantage_and_disadvantage", func() -> void: _test_weapon_triangle(t))
	t.run_case("weapon_effectiveness_against_armored", func() -> void: _test_effectiveness(t))
	t.run_case("terrain_bonuses_and_range_counter_checks", func() -> void: _test_terrain_and_range(t))
	t.run_case("modifier_engine_conditions_and_effect_ops", func() -> void: _test_modifier_engine_all_ops(t))
	t.run_case("declarative_combat_skills_in_forecast", func() -> void: _test_declarative_skills(t))
	t.run_case("doubling_threshold_and_deterministic_resolve", func() -> void: _test_doubling_and_determinism(t))
	t.run_case("weapon_break_mid_combat_auto_equips_backup", func() -> void: _test_weapon_break_mid_combat(t))
	t.run_case("job_xp_awards_mastery_and_defeat_events", func() -> void: _test_job_xp_and_defeat(t))
	t.run_case("high_ground_elevation_bonuses_forecast_and_resolve", func() -> void: _test_elevation_bonuses(t))
	t.run_case("weapon_inflicts_status_on_hit", func() -> void: _test_weapon_status_infliction(t))
	t.run_case("heal_and_swap_positions_command_roundtrip", func() -> void: _test_new_command_roundtrip(t))
	t.run_case("support_bond_combat_bonuses_caps_and_resolve", func() -> void:
		_test_support_bond_combat_bonuses(t)
	)


func _load_base_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	return reg


func _make_grid(reg: DataRegistry, tiles: Array[Dictionary] = []) -> TacticalGrid:
	var map_def: MapDef = MapDef.from_dict({
		"id": "combat_test_map",
		"name": "Combat Test Map",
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


func _test_weapon_triangle(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	# Sword (Rowan) vs Axe (Brigand) -> Sword has advantage (+15 hit, +1 might)
	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))

	var fc_sa: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_true(fc_sa.attacker_can_attack)
	t.assert_true(fc_sa.defender_can_counter)
	t.assert_eq(fc_sa.distance, 1)
	t.assert_eq(fc_sa.attacker_triangle, 1, "Sword beats Axe")
	t.assert_eq(fc_sa.defender_triangle, -1, "Axe loses to Sword")
	t.assert_eq(fc_sa.attacker_weapon_id, "iron_sword")
	t.assert_eq(fc_sa.defender_weapon_id, "iron_axe")

	# Exact math check for Rowan (str 8, dex 7, spd 8, lck 5, def 8, con 8; iron_sword mt 5, hit 90, wt 5; duelist_focus +10 hit, +10 avoid)
	# vs Brigand (str 9, dex 5, spd 6, lck 3, def 4, con 10; iron_axe mt 8, hit 75, wt 9)
	# Rowan dmg: (8 + 5 + 1 tri) - 4 = 10
	# Rowan hit: 90 + 14 + 2 + 15 tri + 10 duelist - (6*2 + 3) = 131 - 15 = 116 -> clamped 100
	# Brigand dmg: (9 + 8 - 1 tri) - 8 = 8
	# Brigand hit: 75 + 10 + 1 - 15 tri - (8*2 + 5 + 10 duelist) = 71 - 31 = 40
	t.assert_eq(fc_sa.attacker_damage, 10)
	t.assert_eq(fc_sa.attacker_hit, 100)
	t.assert_eq(fc_sa.defender_damage, 8)
	t.assert_eq(fc_sa.defender_hit, 40)

	# Sword (Rowan) vs Lance (Cavalier) -> Sword has disadvantage (-15 hit, -1 might)
	var cavalier: UnitInstance = _spawn(reg, "e_cav", "cavalier_1", "enemy", Vector2i(3, 2))
	var fc_sl: CombatForecast = CombatResolver.forecast(rowan, cavalier, grid, reg, [rowan, cavalier])
	t.assert_eq(fc_sl.attacker_triangle, -1, "Sword loses to Lance")
	t.assert_eq(fc_sl.defender_triangle, 1, "Lance beats Sword")
	# Rowan dmg vs Cavalier (def 6): (8 + 5 - 1) - 6 = 6
	# Cavalier dmg vs Rowan (def 8): (9 + 7 + 1) - 8 = 9
	t.assert_eq(fc_sl.attacker_damage, 6)
	t.assert_eq(fc_sl.defender_damage, 9)

	# Axe (Brigand) vs Lance (Cavalier) -> Axe beats Lance
	brigand.pos = Vector2i(2, 2)
	var fc_al: CombatForecast = CombatResolver.forecast(brigand, cavalier, grid, reg, [brigand, cavalier])
	t.assert_eq(fc_al.attacker_triangle, 1, "Axe beats Lance")
	t.assert_eq(fc_al.defender_triangle, -1, "Lance loses to Axe")

	# Verify attacker_pos_override and to_dict()
	rowan.pos = Vector2i(0, 0)
	var fc_override: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand], Vector2i(2, 3))
	t.assert_eq(fc_override.distance, 1, "attacker_pos_override should compute distance from override tile")
	t.assert_true(fc_override.attacker_can_attack)
	var fc_dict: Dictionary = fc_override.to_dict()
	t.assert_eq(String(fc_dict["attacker_id"]), "p_rowan")
	t.assert_eq(int(fc_dict["attacker_triangle"]), 1)
	t.assert_eq(int(fc_dict["distance"]), 1)


func _test_effectiveness(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var knight: UnitInstance = _spawn(reg, "e_boss", "knight_boss", "enemy", Vector2i(3, 2))

	# With iron_sword: not effective against armored
	var fc_iron: CombatForecast = CombatResolver.forecast(rowan, knight, grid, reg, [rowan, knight])
	t.assert_false(fc_iron.attacker_effective)
	t.assert_false(fc_iron.defender_effective)
	# Rowan iron_sword atk: 8 + 5 - 1 (sword vs lance) = 12 vs knight def (11+1+2 ring + 2 vanguard_stance = 16) -> 0
	t.assert_eq(fc_iron.attacker_damage, 0)

	# Equip armorslayer (might 7, effective_against ["armored"], effectiveness_multiplier 2.0)
	var armorslayer_def: ItemDef = reg.get_item_def("armorslayer")
	rowan.equipment["weapon"] = ItemInstance.from_def(armorslayer_def, "test_armorslayer")

	var fc_slayer: CombatForecast = CombatResolver.forecast(rowan, knight, grid, reg, [rowan, knight])
	t.assert_true(fc_slayer.attacker_effective, "Armorslayer should be effective against armored knight")
	t.assert_false(fc_slayer.defender_effective)
	# Effective might = 7 * 2.0 = 14; triangle sword vs lance = -1 -> weapon contrib = 13; + str 8 = 21 atk
	# Knight def = 11 (class) + 1 (char) + 2 (iron_ring) + 2 (vanguard_stance) = 16 -> raw 5
	# Stalwart Guard (HP >= 50%) reduces incoming damage by 2 -> 3
	t.assert_eq(fc_slayer.attacker_damage, 3)

	# Drop knight below 50% HP so stalwart_guard turns off -> damage should become 5
	knight.hp = 10
	var fc_slayer_low: CombatForecast = CombatResolver.forecast(rowan, knight, grid, reg, [rowan, knight])
	t.assert_eq(fc_slayer_low.attacker_damage, 5, "Without stalwart_guard, effective armorslayer should deal 5")


func _test_terrain_and_range(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg, [
		{ "x": 3, "y": 2, "terrain": "forest" },
		{ "x": 4, "y": 2, "terrain": "fort" },
	])

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(2, 3))

	# Baseline on plains: Brigand at (2, 3), Rowan at (2, 2)
	var fc_plains: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])

	# Move Brigand onto Forest (3, 2): +20 avoid, +1 def
	brigand.pos = Vector2i(3, 2)
	var fc_forest: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_eq(fc_forest.attacker_damage, fc_plains.attacker_damage - 1, "Forest should add +1 Def")
	# Use cavalier attacking brigand so hit isn't capped at 100
	var cav: UnitInstance = _spawn(reg, "e_cav", "cavalier_1", "enemy", Vector2i(2, 2))
	cav.faction = "player"
	brigand.pos = Vector2i(2, 3) # plains
	var fc_cav_plains: CombatForecast = CombatResolver.forecast(cav, brigand, grid, reg, [cav, brigand])
	brigand.pos = Vector2i(3, 2) # forest (+20 avoid, +1 def)
	var fc_cav_forest: CombatForecast = CombatResolver.forecast(cav, brigand, grid, reg, [cav, brigand])
	t.assert_eq(fc_cav_forest.attacker_hit, fc_cav_plains.attacker_hit - 20, "Forest should grant +20 avoid")
	t.assert_eq(fc_cav_forest.attacker_damage, fc_cav_plains.attacker_damage - 1, "Forest should grant +1 def")

	# Move Brigand onto Fort (4, 2) and Cavalier adjacent at (4, 3): +20 avoid, +2 def, +1 res
	cav.pos = Vector2i(4, 3)
	brigand.pos = Vector2i(4, 2)
	var fc_cav_fort: CombatForecast = CombatResolver.forecast(cav, brigand, grid, reg, [cav, brigand])
	t.assert_eq(fc_cav_fort.attacker_hit, fc_cav_plains.attacker_hit - 20, "Fort should grant +20 avoid")
	t.assert_eq(fc_cav_fort.attacker_damage, fc_cav_plains.attacker_damage - 2, "Fort should grant +2 def")

	# Magical attack vs Fort (+1 res) vs Forest (0 res)
	var maren: UnitInstance = _spawn(reg, "p_maren", "maren", "player", Vector2i(3, 3))
	brigand.pos = Vector2i(3, 2) # forest (res 0)
	var fc_mag_forest: CombatForecast = CombatResolver.forecast(maren, brigand, grid, reg, [maren, brigand])
	brigand.pos = Vector2i(4, 2) # fort (res +1)
	maren.pos = Vector2i(4, 3)
	var fc_mag_fort: CombatForecast = CombatResolver.forecast(maren, brigand, grid, reg, [maren, brigand])
	t.assert_eq(fc_mag_fort.attacker_damage, fc_mag_forest.attacker_damage - 1, "Fort should grant +1 Res vs magical damage")

	# Range check: Bow (2-2) vs Sword (1-1) at distance 2 -> attacker can attack, defender cannot counter
	var lyra: UnitInstance = _spawn(reg, "p_lyra", "lyra", "player", Vector2i(1, 1))
	var sword_enemy: UnitInstance = _spawn(reg, "e_sword", "rowan", "enemy", Vector2i(3, 1))
	var fc_bow: CombatForecast = CombatResolver.forecast(lyra, sword_enemy, grid, reg, [lyra, sword_enemy])
	t.assert_eq(fc_bow.distance, 2)
	t.assert_true(fc_bow.attacker_can_attack, "Bow should attack at range 2")
	t.assert_false(fc_bow.defender_can_counter, "Melee sword cannot counter at range 2")
	t.assert_eq(fc_bow.defender_strikes, 0)
	t.assert_eq(fc_bow.defender_damage, 0)

	# Bow at range 1 cannot attack
	lyra.pos = Vector2i(2, 1)
	var fc_bow_close: CombatForecast = CombatResolver.forecast(lyra, sword_enemy, grid, reg, [lyra, sword_enemy])
	t.assert_eq(fc_bow_close.distance, 1)
	t.assert_false(fc_bow_close.attacker_can_attack, "Bow (2-2) cannot attack at range 1")
	t.assert_eq(fc_bow_close.attacker_strikes, 0)

	# Hand Axe (1-2) CAN counter Bow at range 2
	lyra.pos = Vector2i(1, 1)
	var hand_axe_def: ItemDef = reg.get_item_def("hand_axe")
	brigand.pos = Vector2i(3, 1)
	brigand.equipment["weapon"] = ItemInstance.from_def(hand_axe_def, "test_hand_axe")
	var fc_bow_vs_hand_axe: CombatForecast = CombatResolver.forecast(lyra, brigand, grid, reg, [lyra, brigand])
	t.assert_true(fc_bow_vs_hand_axe.attacker_can_attack)
	t.assert_true(fc_bow_vs_hand_axe.defender_can_counter, "Hand Axe (1-2) should counter at range 2")


func _test_modifier_engine_all_ops(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)

	# Test apply_stat with add, mul, override directly
	var mods: Dictionary = {
		"atk": { "add": 4.0, "mul": 1.5, "has_override": false, "override": 0.0 },
		"hit": { "add": 10.0, "mul": 2.0, "has_override": true, "override": 77.0 },
	}
	t.assert_eq(ModifierEngine.apply_stat(10.0, mods, "atk"), 21.0, "(10 + 4) * 1.5 == 21.0")
	t.assert_eq(ModifierEngine.apply_stat(50.0, mods, "hit"), 77.0, "Override should take precedence")
	t.assert_eq(ModifierEngine.apply_stat(12.0, mods, "def"), 12.0, "Missing stat should return base")

	# Inject custom synthetic skills into registry for testing terrain_is, target_has_tag, mul, override
	var custom_skill: SkillDef = SkillDef.from_dict({
		"id": "test_forest_bane",
		"name": "Forest Bane",
		"trigger": "on_forecast",
		"conditions": [
			{ "type": "terrain_is", "value": "forest" },
			{ "type": "target_has_tag", "value": "armored" },
		],
		"effects": [
			{ "stat": "damage_out", "op": "mul", "value": 1.5 },
			{ "stat": "crit", "op": "override", "value": 50 },
		],
	})
	reg._skills["test_forest_bane"] = custom_skill
	var test_ring_def: ItemDef = ItemDef.from_dict({
		"id": "test_skill_ring",
		"name": "Skill Ring",
		"item_type": "accessory",
		"max_uses": -1,
		"granted_skills": ["test_forest_bane"],
	})
	reg._items["test_skill_ring"] = test_ring_def

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(1, 1))
	var knight: UnitInstance = _spawn(reg, "e_knight", "knight_boss", "enemy", Vector2i(2, 1))
	rowan.equipment["accessory"] = ItemInstance.from_def(test_ring_def, "ring_1")

	# Should trigger when terrain is forest and target is armored
	var res_hit: Dictionary = ModifierEngine.evaluate_triggers(["on_forecast"], rowan, {
		"is_attacker": true,
		"is_defender": false,
		"terrain_id": "forest",
		"weapon_category": "sword",
		"target": knight,
		"adjacent_allies": 0,
	}, reg)
	var skills_hit: Array[String] = res_hit["triggered_skills"] as Array[String]
	t.assert_true(skills_hit.has("test_forest_bane"), "Custom skill should trigger on forest vs armored")
	var mods_hit: Dictionary = res_hit["mods"] as Dictionary
	t.assert_eq(ModifierEngine.apply_stat(10.0, mods_hit, "damage_out"), 15.0)
	t.assert_eq(ModifierEngine.apply_stat(5.0, mods_hit, "crit"), 50.0)

	# Should NOT trigger on plains
	var res_miss: Dictionary = ModifierEngine.evaluate_triggers(["on_forecast"], rowan, {
		"is_attacker": true,
		"is_defender": false,
		"terrain_id": "plains",
		"weapon_category": "sword",
		"target": knight,
		"adjacent_allies": 0,
	}, reg)
	var skills_miss: Array[String] = res_miss["triggered_skills"] as Array[String]
	t.assert_false(skills_miss.has("test_forest_bane"), "Should not trigger on plains")


func _test_declarative_skills(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))

	# 1. duelist_focus triggers on_attack for Rowan with sword, vanguard_stance does NOT
	var fc_atk: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_true(fc_atk.attacker_triggered_skills.has("duelist_focus"), "Rowan should trigger duelist_focus when attacking with sword")
	t.assert_false(fc_atk.attacker_triggered_skills.has("vanguard_stance"), "vanguard_stance should not trigger when attacking")

	# 2. vanguard_stance triggers on_defend when Brigand attacks Rowan (+2 def)
	var fc_def: CombatForecast = CombatResolver.forecast(brigand, rowan, grid, reg, [rowan, brigand])
	t.assert_true(fc_def.defender_triggered_skills.has("vanguard_stance"), "Rowan should trigger vanguard_stance when defending")
	t.assert_false(fc_def.defender_triggered_skills.has("duelist_focus"), "duelist_focus should not trigger when defending")
	# Brigand (str 9 + iron_axe 8 - 1 tri = 16) vs Rowan (def 8 + 2 vanguard_stance = 10) -> 6 dmg
	t.assert_eq(fc_def.attacker_damage, 6, "Vanguard Stance +2 Def should reduce Brigand damage to 6")

	# 3. resolve triggers on_forecast when unlocked (100 job XP) AND HP <= 50%
	rowan.award_job_xp(100, reg)
	var fc_full_hp: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_false(fc_full_hp.attacker_triggered_skills.has("resolve"), "Resolve must not trigger at full HP")
	var crit_full: int = fc_full_hp.attacker_crit

	rowan.hp = 13 # 13 / 26 == 0.50 -> triggers hp_pct_lte 0.5
	var fc_half_hp: CombatForecast = CombatResolver.forecast(rowan, brigand, grid, reg, [rowan, brigand])
	t.assert_true(fc_half_hp.attacker_triggered_skills.has("resolve"), "Resolve should trigger at 50% HP")
	t.assert_eq(fc_half_hp.attacker_crit, crit_full + 15, "Resolve should add +15 Crit")

	# 4. pack_tactics triggers when adjacent to >= 1 living same-faction ally (+2 atk, +10 hit)
	var lyra: UnitInstance = _spawn(reg, "p_lyra", "lyra", "player", Vector2i(1, 2))
	var maren: UnitInstance = _spawn(reg, "p_maren", "maren", "player", Vector2i(5, 5))
	brigand.pos = Vector2i(3, 2) # distance 2 from Lyra

	var fc_alone: CombatForecast = CombatResolver.forecast(lyra, brigand, grid, reg, [lyra, maren, brigand])
	t.assert_false(fc_alone.attacker_triggered_skills.has("pack_tactics"), "No adjacent ally -> no pack_tactics")

	# Place Maren adjacent to Lyra at (1, 3)
	maren.pos = Vector2i(1, 3)
	var fc_pack: CombatForecast = CombatResolver.forecast(lyra, brigand, grid, reg, [lyra, maren, brigand])
	t.assert_true(fc_pack.attacker_triggered_skills.has("pack_tactics"), "Adjacent ally should trigger pack_tactics")
	t.assert_eq(fc_pack.attacker_damage, fc_alone.attacker_damage + 2, "Pack Tactics should add +2 Atk")

	# Dead adjacent ally must NOT trigger pack_tactics
	maren.alive = false
	var fc_dead_ally: CombatForecast = CombatResolver.forecast(lyra, brigand, grid, reg, [lyra, maren, brigand])
	t.assert_false(fc_dead_ally.attacker_triggered_skills.has("pack_tactics"), "Dead ally must not trigger pack_tactics")


func _test_doubling_and_determinism(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	# Doubling threshold test: Lyra (AS 11) vs Knight (AS 4) -> diff 7 >= 4 -> 2 strikes
	var lyra: UnitInstance = _spawn(reg, "p_lyra", "lyra", "player", Vector2i(1, 1))
	var knight: UnitInstance = _spawn(reg, "e_boss", "knight_boss", "enemy", Vector2i(3, 1))
	var fc_double: CombatForecast = CombatResolver.forecast(lyra, knight, grid, reg, [lyra, knight])
	t.assert_eq(fc_double.attacker_strikes, 2, "AS diff >= 4 should double")

	# Rowan (AS 8) vs Brigand (AS 6) -> diff 2 < 4 -> 1 strike each
	var rowan1: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand1: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))
	var fc_single: CombatForecast = CombatResolver.forecast(rowan1, brigand1, grid, reg, [rowan1, brigand1])
	t.assert_eq(fc_single.attacker_strikes, 1, "AS diff 2 < 4 should not double")
	t.assert_eq(fc_single.defender_strikes, 1)

	# Verify forecast does not advance RNG or mutate units
	var rng_check: BattleRng = BattleRng.new(999)
	var rng_before: Dictionary = rng_check.serialize()
	var _fc_pure: CombatForecast = CombatResolver.forecast(rowan1, brigand1, grid, reg, [rowan1, brigand1])
	t.assert_eq(rng_check.serialize(), rng_before, "forecast() must never touch RNG")
	t.assert_eq(rowan1.hp, 26)
	t.assert_eq(brigand1.hp, 26)

	# Deterministic resolve(): two identical runs with same seed produce identical events and outcomes
	var rowan2: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand2: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))

	var rng_a: BattleRng = BattleRng.new(4242)
	var rng_b: BattleRng = BattleRng.new(4242)
	var events_a: Array[Dictionary] = CombatResolver.resolve(rowan1, brigand1, grid, reg, rng_a, [rowan1, brigand1])
	var events_b: Array[Dictionary] = CombatResolver.resolve(rowan2, brigand2, grid, reg, rng_b, [rowan2, brigand2])

	t.assert_gt(events_a.size(), 0)
	t.assert_eq(events_a, events_b, "Same RNG seed must produce identical combat event logs")
	t.assert_eq(rowan1.hp, rowan2.hp)
	t.assert_eq(brigand1.hp, brigand2.hp)
	t.assert_eq(rowan1.get_equipped_weapon().uses, 29, "Attacker weapon should consume 1 durability")
	t.assert_eq(brigand1.get_equipped_weapon().uses, 29, "Countering defender weapon should consume 1 durability")
	t.assert_eq(String(events_a[0]["type"]), "combat_started")
	t.assert_eq(String(events_a[events_a.size() - 1]["type"]), "combat_ended")


func _test_weapon_break_mid_combat(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	# Rowan with speed_charm (spd 8 + 2 = 10 AS) vs Knight (AS 4) -> Rowan doubles!
	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var knight: UnitInstance = _spawn(reg, "e_boss", "knight_boss", "enemy", Vector2i(3, 2))
	var speed_charm_def: ItemDef = reg.get_item_def("speed_charm")
	rowan.equipment["accessory"] = ItemInstance.from_def(speed_charm_def, "test_speed_charm")

	# Set Rowan's iron_sword to 1 use remaining; Rowan has steel_sword in bag!
	var iron_sword: ItemInstance = rowan.get_equipped_weapon()
	iron_sword.uses = 1
	t.assert_eq(rowan.bag[0].item_id, "steel_sword")

	var rng: BattleRng = BattleRng.new(1337)
	var events: Array[Dictionary] = CombatResolver.resolve(rowan, knight, grid, reg, rng, [rowan, knight])

	# Verify weapon_broken event fired and auto-equipped steel_sword
	var break_events: Array[Dictionary] = []
	var rowan_strikes: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev["type"]) == "weapon_broken" and String(ev["unit_id"]) == "p_rowan":
			break_events.append(ev)
		elif String(ev["type"]) == "combat_strike" and String(ev["attacker_id"]) == "p_rowan":
			rowan_strikes.append(ev)

	t.assert_eq(break_events.size(), 1, "Should emit exactly one weapon_broken event for Rowan")
	t.assert_eq(String(break_events[0]["item_id"]), "iron_sword")
	t.assert_eq(String(break_events[0]["auto_equipped_id"]), "steel_sword")

	var current_w: ItemInstance = rowan.get_equipped_weapon()
	t.assert_not_null(current_w, "Rowan should have auto-equipped steel_sword")
	t.assert_eq(current_w.item_id, "steel_sword")
	# Rowan struck once with iron_sword (broke), then followed up with steel_sword (consumed 1 use -> 24)
	t.assert_eq(rowan_strikes.size(), 2, "Rowan should execute follow-up with auto-equipped steel_sword")
	t.assert_eq(String(rowan_strikes[0]["weapon_id"]), "iron_sword")
	t.assert_eq(String(rowan_strikes[1]["weapon_id"]), "steel_sword")
	t.assert_eq(current_w.uses, 24, "Auto-equipped steel_sword should consume 1 durability on follow-up")

	# Now test breaking with NO backup weapon in bag -> follow-up skipped
	var lyra: UnitInstance = _spawn(reg, "p_lyra", "lyra", "player", Vector2i(1, 1))
	var knight2: UnitInstance = _spawn(reg, "e_boss2", "knight_boss", "enemy", Vector2i(3, 1))
	lyra.get_equipped_weapon().uses = 1 # Lyra has only vulnerary in bag, no backup bow

	var events2: Array[Dictionary] = CombatResolver.resolve(lyra, knight2, grid, reg, BattleRng.new(77), [lyra, knight2])
	var lyra_strikes: Array[Dictionary] = []
	var lyra_breaks: Array[Dictionary] = []
	for ev: Dictionary in events2:
		if String(ev["type"]) == "combat_strike" and String(ev["attacker_id"]) == "p_lyra":
			lyra_strikes.append(ev)
		elif String(ev["type"]) == "weapon_broken" and String(ev["unit_id"]) == "p_lyra":
			lyra_breaks.append(ev)

	t.assert_eq(lyra_strikes.size(), 1, "Without backup weapon, follow-up strike must be skipped")
	t.assert_eq(lyra_breaks.size(), 1)
	t.assert_eq(String(lyra_breaks[0]["auto_equipped_id"]), "")
	t.assert_null(lyra.get_equipped_weapon(), "Broken weapon with no backup leaves slot null")


func _test_job_xp_and_defeat(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	# 1. Non-lethal combat -> both participants receive +15 Job XP
	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))

	var events_survive: Array[Dictionary] = CombatResolver.resolve(rowan, brigand, grid, reg, BattleRng.new(101), [rowan, brigand])
	t.assert_true(rowan.alive)
	t.assert_true(brigand.alive)
	t.assert_eq(int(rowan.job_xp["vanguard"]), 15, "Living attacker gets +15 Job XP")
	t.assert_eq(int(brigand.job_xp["brigand"]), 15, "Living defender gets +15 Job XP")

	var xp_events_survive: Array[Dictionary] = []
	for ev: Dictionary in events_survive:
		if String(ev["type"]) == "job_xp_gained":
			xp_events_survive.append(ev)
	t.assert_eq(xp_events_survive.size(), 2, "Both surviving participants emit job_xp_gained")

	# 2. Lethal combat -> +15 + +35 = +50 Job XP, triggers vanguard mastery (starts at 60 -> 110 -> unlocks resolve)
	var rowan_kill: UnitInstance = _spawn(reg, "p_rowan_k", "rowan", "player", Vector2i(2, 2))
	rowan_kill.award_job_xp(60, reg)
	var weak_brigand: UnitInstance = _spawn(reg, "e_weak", "brigand_1", "enemy", Vector2i(3, 2))
	weak_brigand.hp = 5 # Rowan has 100% hit and 10 dmg vs Brigand -> guaranteed kill on Strike 1

	var events_kill: Array[Dictionary] = CombatResolver.resolve(rowan_kill, weak_brigand, grid, reg, BattleRng.new(202), [rowan_kill, weak_brigand])
	t.assert_true(rowan_kill.alive)
	t.assert_false(weak_brigand.alive)
	t.assert_eq(weak_brigand.hp, 0)
	t.assert_eq(int(rowan_kill.job_xp["vanguard"]), 110, "60 + 15 combat + 35 kill bonus == 110")
	t.assert_true(rowan_kill.mastered_classes.has("vanguard"))

	var defeat_events: Array[Dictionary] = []
	var xp_events_kill: Array[Dictionary] = []
	for ev: Dictionary in events_kill:
		if String(ev["type"]) == "unit_defeated":
			defeat_events.append(ev)
		elif String(ev["type"]) == "job_xp_gained":
			xp_events_kill.append(ev)

	t.assert_eq(defeat_events.size(), 1, "Should emit unit_defeated event")
	t.assert_eq(String(defeat_events[0]["unit_id"]), "e_weak")
	t.assert_eq(String(defeat_events[0]["killer_id"]), "p_rowan_k")
	t.assert_eq(String(defeat_events[0]["defeat_mode"]), "casual")

	t.assert_eq(xp_events_kill.size(), 1, "Only living participant receives Job XP")
	t.assert_eq(String(xp_events_kill[0]["unit_id"]), "p_rowan_k")
	t.assert_eq(int(xp_events_kill[0]["gained"]), 50)
	t.assert_eq(int(xp_events_kill[0]["total"]), 110)
	t.assert_true(bool(xp_events_kill[0]["newly_mastered"]))
	t.assert_true((xp_events_kill[0]["newly_unlocked_skills"] as Array).has("resolve"))


func _test_elevation_bonuses(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var flat_grid: TacticalGrid = _make_grid(reg)
	var high_grid: TacticalGrid = _make_grid(reg, [
		{ "x": 2, "y": 2, "terrain": "plains", "elevation": 1.0 },
		{ "x": 3, "y": 2, "terrain": "plains", "elevation": 0.0 },
	])

	# Cavalier (mid hit, non-capped) vs Brigand on flat terrain.
	var cav_flat: UnitInstance = _spawn(reg, "p_cav_flat", "cavalier_1", "player", Vector2i(2, 2))
	var brig_flat: UnitInstance = _spawn(reg, "e_brig_flat", "brigand_1", "enemy", Vector2i(3, 2))
	var fc_flat: CombatForecast = CombatResolver.forecast(cav_flat, brig_flat, flat_grid, reg, [cav_flat, brig_flat])
	t.assert_eq(fc_flat.attacker_elevation_diff, 0.0, "Flat terrain diff is 0")
	t.assert_eq(fc_flat.defender_elevation_diff, 0.0, "Flat terrain defender diff is 0")
	t.assert_true(fc_flat.attacker_can_attack)
	t.assert_true(fc_flat.defender_can_counter)
	t.assert_gt(fc_flat.attacker_hit, 10)
	t.assert_lt(fc_flat.attacker_hit, 100)
	t.assert_gt(fc_flat.defender_hit, 10)
	t.assert_lt(fc_flat.defender_hit, 100)

	# High ground: attacker at elevation 1.0 -> +10 Hit, +1 DMG; defender counter gets -10 Hit.
	var cav_high: UnitInstance = _spawn(reg, "p_cav_high", "cavalier_1", "player", Vector2i(2, 2))
	var brig_low: UnitInstance = _spawn(reg, "e_brig_low", "brigand_1", "enemy", Vector2i(3, 2))
	var fc_high: CombatForecast = CombatResolver.forecast(cav_high, brig_low, high_grid, reg, [cav_high, brig_low])
	t.assert_eq(fc_high.attacker_elevation_diff, 1.0)
	t.assert_eq(fc_high.defender_elevation_diff, -1.0)
	t.assert_eq(fc_high.attacker_hit, fc_flat.attacker_hit + 10, "High ground grants +10 Hit")
	t.assert_eq(fc_high.attacker_damage, fc_flat.attacker_damage + 1, "High ground grants +1 DMG")
	t.assert_eq(fc_high.defender_hit, fc_flat.defender_hit - 10, "Counterattacking uphill suffers -10 Hit")
	t.assert_eq(fc_high.defender_damage, fc_flat.defender_damage, "Counterattacking uphill has no damage penalty")

	# Uphill attacker: attacker at elevation 0.0 vs defender at 1.0 -> -10 Hit; defender counter gets +10 Hit/+1 DMG.
	var cav_low: UnitInstance = _spawn(reg, "p_cav_low", "cavalier_1", "player", Vector2i(3, 2))
	var brig_high: UnitInstance = _spawn(reg, "e_brig_high", "brigand_1", "enemy", Vector2i(2, 2))
	var fc_uphill: CombatForecast = CombatResolver.forecast(cav_low, brig_high, high_grid, reg, [cav_low, brig_high])
	t.assert_eq(fc_uphill.attacker_elevation_diff, -1.0)
	t.assert_eq(fc_uphill.defender_elevation_diff, 1.0)
	t.assert_eq(fc_uphill.attacker_hit, fc_flat.attacker_hit - 10, "Attacking uphill suffers -10 Hit")
	t.assert_eq(fc_uphill.attacker_damage, fc_flat.attacker_damage, "Attacking uphill has no damage penalty")
	t.assert_eq(fc_uphill.defender_hit, fc_flat.defender_hit + 10, "Defender on high ground gains +10 Hit on counter")
	t.assert_eq(fc_uphill.defender_damage, fc_flat.defender_damage + 1, "Defender on high ground gains +1 DMG on counter")

	# Resolve high-ground combat: combat_started numbers match forecast and a landed hit deals elevated damage.
	var found_high_hit: bool = false
	for seed_val: int in range(1, 41):
		var r_cav: UnitInstance = _spawn(reg, "p_cav_res_high", "cavalier_1", "player", Vector2i(2, 2))
		var r_brig: UnitInstance = _spawn(reg, "e_brig_res_high", "brigand_1", "enemy", Vector2i(3, 2))
		var high_events: Array[Dictionary] = CombatResolver.resolve(
			r_cav, r_brig, high_grid, reg, BattleRng.new(seed_val), [r_cav, r_brig]
		)
		t.assert_gt(high_events.size(), 0)
		var started_high: Dictionary = high_events[0]
		t.assert_eq(String(started_high["type"]), "combat_started")
		t.assert_eq(int(started_high["attacker_hit"]), fc_high.attacker_hit)
		t.assert_eq(int(started_high["attacker_damage"]), fc_high.attacker_damage)
		t.assert_eq(int(started_high["defender_hit"]), fc_high.defender_hit)
		for ev: Dictionary in high_events:
			if String(ev["type"]) == "combat_strike" and String(ev["attacker_id"]) == "p_cav_res_high":
				if bool(ev["hit"]) and not bool(ev["crit"]):
					t.assert_eq(int(ev["damage"]), fc_high.attacker_damage, "Resolved high-ground strike deals +1 damage")
					found_high_hit = true
				break
		if found_high_hit:
			break
	t.assert_true(found_high_hit, "Should find a deterministic seed where high-ground attacker lands a non-crit hit")

	# Resolve uphill combat: combat_started numbers reflect uphill -10 Hit and defender high-ground bonus.
	var u_cav: UnitInstance = _spawn(reg, "p_cav_res_up", "cavalier_1", "player", Vector2i(3, 2))
	var u_brig: UnitInstance = _spawn(reg, "e_brig_res_up", "brigand_1", "enemy", Vector2i(2, 2))
	var uphill_events: Array[Dictionary] = CombatResolver.resolve(
		u_cav, u_brig, high_grid, reg, BattleRng.new(99), [u_cav, u_brig]
	)
	t.assert_gt(uphill_events.size(), 0)
	var started_uphill: Dictionary = uphill_events[0]
	t.assert_eq(String(started_uphill["type"]), "combat_started")
	t.assert_eq(int(started_uphill["attacker_hit"]), fc_uphill.attacker_hit)
	t.assert_eq(int(started_uphill["attacker_damage"]), fc_uphill.attacker_damage)
	t.assert_eq(int(started_uphill["defender_hit"]), fc_uphill.defender_hit)
	t.assert_eq(int(started_uphill["defender_damage"]), fc_uphill.defender_damage)


func _test_weapon_status_infliction(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)

	var venom_def: ItemDef = ItemDef.from_dict({
		"id": "test_venom_sword",
		"name": "Venom Sword",
		"item_type": "weapon",
		"weapon_category": "sword",
		"damage_type": "physical",
		"might": 5,
		"hit": 200,
		"crit": 0,
		"weight": 5,
		"min_range": 1,
		"max_range": 1,
		"max_uses": 20,
		"inflicts_status": { "id": "poison", "turns": 3, "potency": 5 },
	})
	reg._items["test_venom_sword"] = venom_def

	var rowan: UnitInstance = _spawn(reg, "p_rowan", "rowan", "player", Vector2i(2, 2))
	var brigand: UnitInstance = _spawn(reg, "e_brigand", "brigand_1", "enemy", Vector2i(3, 2))
	rowan.equipment["weapon"] = ItemInstance.from_def(venom_def, "test_venom_inst")

	var events: Array[Dictionary] = CombatResolver.resolve(rowan, brigand, grid, reg, BattleRng.new(12345), [rowan, brigand])
	var status_events: Array[Dictionary] = []
	for ev: Dictionary in events:
		if String(ev["type"]) == "status_applied":
			status_events.append(ev)

	t.assert_true(brigand.alive, "Target should survive this non-lethal exchange")
	t.assert_true(brigand.has_status("poison"), "Hit should inflict poison on surviving target")
	t.assert_eq(status_events.size(), 1, "Should emit exactly one status_applied event")
	if status_events.size() == 1:
		var sev: Dictionary = status_events[0]
		t.assert_eq(String(sev["type"]), "status_applied")
		t.assert_eq(String(sev["unit_id"]), "e_brigand")
		t.assert_eq(String(sev["source_id"]), "p_rowan")
		t.assert_eq(String(sev["status_id"]), "poison")
		t.assert_eq(int(sev["turns"]), 3)
		t.assert_eq(int(sev["potency"]), 5)

	var applied_effects: Array[Dictionary] = brigand.get_status_effects()
	var has_expected: bool = false
	for effect: Dictionary in applied_effects:
		if String(effect["id"]) == "poison" and int(effect["turns"]) == 3 and int(effect["potency"]) == 5:
			has_expected = true
	t.assert_true(has_expected, "Poison entry should be stored on target with weapon turns/potency")

	# Lethal hit must not apply status to a defeated target.
	var lethal_rowan: UnitInstance = _spawn(reg, "p_venom_kill", "rowan", "player", Vector2i(2, 2))
	var weak_brigand: UnitInstance = _spawn(reg, "e_venom_victim", "brigand_1", "enemy", Vector2i(3, 2))
	lethal_rowan.equipment["weapon"] = ItemInstance.from_def(venom_def, "test_venom_inst_kill")
	weak_brigand.hp = 1
	var lethal_events: Array[Dictionary] = CombatResolver.resolve(
		lethal_rowan, weak_brigand, grid, reg, BattleRng.new(55), [lethal_rowan, weak_brigand]
	)
	t.assert_false(weak_brigand.alive)
	t.assert_false(weak_brigand.has_status("poison"), "Defeated target must not receive status")
	for ev: Dictionary in lethal_events:
		t.assert_true(String(ev["type"]) != "status_applied", "No status_applied event on lethal hit")


func _test_new_command_roundtrip(t: TestContext) -> void:
	var heal_cmd: BattleCommand = BattleCommand.heal("player_1", "player_2")
	t.assert_eq(heal_cmd.type, "heal")
	t.assert_eq(heal_cmd.actor_id, "player_1")
	t.assert_eq(String(heal_cmd.payload["target_id"]), "player_2")
	t.assert_eq(int(heal_cmd.payload["bag_index"]), -1)
	var heal_restored: BattleCommand = BattleCommand.deserialize(heal_cmd.serialize())
	t.assert_eq(heal_restored.type, "heal")
	t.assert_eq(heal_restored.actor_id, "player_1")
	t.assert_eq(heal_restored.payload, heal_cmd.payload)

	var heal_bag_cmd: BattleCommand = BattleCommand.heal("player_1", "player_2", 3)
	t.assert_eq(int(heal_bag_cmd.payload["bag_index"]), 3)
	var heal_bag_restored: BattleCommand = BattleCommand.deserialize(heal_bag_cmd.serialize())
	t.assert_eq(heal_bag_restored.payload, heal_bag_cmd.payload)
	t.assert_eq(int(heal_bag_restored.payload["bag_index"]), 3)

	var swap_cmd: BattleCommand = BattleCommand.swap_positions("player_1", "ally_1")
	t.assert_eq(swap_cmd.type, "swap_positions")
	t.assert_eq(swap_cmd.actor_id, "player_1")
	t.assert_eq(String(swap_cmd.payload["partner_id"]), "ally_1")
	var swap_restored: BattleCommand = BattleCommand.deserialize(swap_cmd.serialize())
	t.assert_eq(swap_restored.type, "swap_positions")
	t.assert_eq(swap_restored.actor_id, "player_1")
	t.assert_eq(swap_restored.payload, swap_cmd.payload)


func _test_support_bond_combat_bonuses(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var grid: TacticalGrid = _make_grid(reg)
	var venom_def: ItemDef = reg.get_item_def("venom_blade")
	t.assert_not_null(venom_def)

	var atk: UnitInstance = _spawn(reg, "p_cav", "cavalier_1", "player", Vector2i(2, 2))
	atk.equipment["weapon"] = ItemInstance.from_def(venom_def, "atk_venom")
	var ally1: UnitInstance = _spawn(reg, "p_lyra", "lyra", "player", Vector2i(2, 3))
	var ally2: UnitInstance = _spawn(reg, "p_maren", "maren", "player", Vector2i(2, 1))
	var ally3: UnitInstance = _spawn(reg, "p_archer", "archer_1", "player", Vector2i(1, 2))
	var enemy_ally: UnitInstance = _spawn(reg, "e_brig", "brigand_1", "enemy", Vector2i(3, 1))
	var def: UnitInstance = _spawn(reg, "e_rowan", "rowan", "enemy", Vector2i(3, 2))
	def.equipment["weapon"] = ItemInstance.from_def(venom_def, "def_venom")
	var all_units: Array[UnitInstance] = [atk, ally1, ally2, ally3, enemy_ally, def]

	var key_al1: String = CampaignManager.make_bond_key("cavalier_1", "lyra")
	var key_def: String = CampaignManager.make_bond_key("rowan", "brigand_1")

	# Solo baseline (no adjacent allies => no pack_tactics) and adjacent baseline
	# (one adjacent ally keeps pack_tactics constant across support bonus tests).
	ally1.pos = Vector2i(7, 7)
	ally2.pos = Vector2i(8, 7)
	ally3.pos = Vector2i(7, 8)
	enemy_ally.pos = Vector2i(8, 8)
	var solo_fc: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units)
	ally1.pos = Vector2i(2, 3)
	var base_fc: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units)
	t.assert_lt(base_fc.attacker_hit, 100, "Baseline hit should not be capped so support bonuses are visible")
	t.assert_gt(base_fc.defender_hit, 10, "Baseline counter hit should have room for avoid reduction")
	t.assert_eq(base_fc.attacker_support_hit, 0)
	t.assert_eq(base_fc.attacker_support_avoid, 0)
	t.assert_eq(base_fc.attacker_support_crit, 0)
	t.assert_eq(base_fc.attacker_support_rank, "")
	t.assert_eq(base_fc.defender_support_hit, 0)
	t.assert_eq(base_fc.defender_support_avoid, 0)
	t.assert_eq(base_fc.defender_support_crit, 0)
	t.assert_eq(base_fc.defender_support_rank, "")

	# C rank (20 points): +5 hit, +5 avoid, +0 crit.
	var bonds_c: Dictionary = { key_al1: 20 }
	var fc_c: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units, Vector2i(-1, -1), bonds_c)
	t.assert_eq(fc_c.attacker_support_hit, 5)
	t.assert_eq(fc_c.attacker_support_avoid, 5)
	t.assert_eq(fc_c.attacker_support_crit, 0)
	t.assert_eq(fc_c.attacker_support_rank, "C")
	t.assert_eq(fc_c.attacker_hit, clampi(base_fc.attacker_hit + 5, 0, 100))
	t.assert_eq(fc_c.attacker_crit, clampi(base_fc.attacker_crit, 0, 100))
	t.assert_eq(fc_c.defender_hit, clampi(base_fc.defender_hit - 5, 0, 100))
	t.assert_eq(fc_c.defender_crit, base_fc.defender_crit)
	var fc_dict: Dictionary = fc_c.to_dict()
	for field: String in [
		"attacker_support_hit", "attacker_support_avoid", "attacker_support_crit",
		"attacker_support_rank", "defender_support_hit", "defender_support_avoid",
		"defender_support_crit", "defender_support_rank",
	]:
		t.assert_true(fc_dict.has(field), "CombatForecast.to_dict() must include %s" % field)

	# B rank (50 points): +10 hit, +10 avoid, +5 crit.
	var bonds_b: Dictionary = { key_al1: 50 }
	var fc_b: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units, Vector2i(-1, -1), bonds_b)
	t.assert_eq(fc_b.attacker_support_hit, 10)
	t.assert_eq(fc_b.attacker_support_avoid, 10)
	t.assert_eq(fc_b.attacker_support_crit, 5)
	t.assert_eq(fc_b.attacker_support_rank, "B")
	t.assert_eq(fc_b.attacker_hit, clampi(base_fc.attacker_hit + 10, 0, 100))
	t.assert_eq(fc_b.attacker_crit, clampi(base_fc.attacker_crit + 5, 0, 100))
	t.assert_eq(fc_b.defender_hit, clampi(base_fc.defender_hit - 10, 0, 100))

	# A rank (80 points): +15 hit, +15 avoid, +10 crit.
	var bonds_a: Dictionary = { key_al1: 80 }
	var fc_a: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units, Vector2i(-1, -1), bonds_a)
	t.assert_eq(fc_a.attacker_support_hit, 15)
	t.assert_eq(fc_a.attacker_support_avoid, 15)
	t.assert_eq(fc_a.attacker_support_crit, 10)
	t.assert_eq(fc_a.attacker_support_rank, "A")
	t.assert_eq(fc_a.attacker_hit, clampi(base_fc.attacker_hit + 15, 0, 100))
	t.assert_eq(fc_a.attacker_crit, clampi(base_fc.attacker_crit + 10, 0, 100))

	# Non-adjacent allies grant zero support.
	ally1.pos = Vector2i(8, 8)
	ally2.pos = Vector2i(8, 9)
	ally3.pos = Vector2i(9, 8)
	var fc_far: CombatForecast = CombatResolver.forecast(atk, def, grid, reg, all_units, Vector2i(-1, -1), bonds_a)
	t.assert_eq(fc_far.attacker_support_hit, 0)
	t.assert_eq(fc_far.attacker_support_avoid, 0)
	t.assert_eq(fc_far.attacker_support_crit, 0)
	t.assert_eq(fc_far.attacker_support_rank, "")
	t.assert_eq(fc_far.attacker_hit, solo_fc.attacker_hit)
	t.assert_eq(fc_far.attacker_crit, solo_fc.attacker_crit)

	# Stacking three A-rank partners caps summed bonuses at 20 / 20 / 15.
	ally1.pos = Vector2i(2, 3)
	ally2.pos = Vector2i(2, 1)
	ally3.pos = Vector2i(1, 2)
	var stack_bonds: Dictionary = {
		CampaignManager.make_bond_key("cavalier_1", "lyra"): 80,
		CampaignManager.make_bond_key("cavalier_1", "maren"): 80,
		CampaignManager.make_bond_key("cavalier_1", "archer_1"): 80,
	}
	var stack_bonus: Dictionary = CombatResolver.compute_support_bonus(
		atk, atk.pos, all_units, stack_bonds, {}
	)
	t.assert_eq(int(stack_bonus["hit"]), 20)
	t.assert_eq(int(stack_bonus["avoid"]), 20)
	t.assert_eq(int(stack_bonus["crit"]), 15)
	t.assert_eq(String(stack_bonus["best_rank"]), "A")
	t.assert_eq((stack_bonus["partners"] as Array).size(), 3)
	var fc_stack: CombatForecast = CombatResolver.forecast(
		atk, def, grid, reg, all_units, Vector2i(-1, -1), stack_bonds
	)
	t.assert_eq(fc_stack.attacker_support_hit, 20)
	t.assert_eq(fc_stack.attacker_support_avoid, 20)
	t.assert_eq(fc_stack.attacker_support_crit, 15)
	t.assert_eq(fc_stack.attacker_support_rank, "A")
	t.assert_eq(fc_stack.attacker_hit, clampi(base_fc.attacker_hit + 20, 0, 100))
	t.assert_eq(fc_stack.attacker_crit, clampi(base_fc.attacker_crit + 15, 0, 100))
	t.assert_eq(fc_stack.defender_hit, clampi(base_fc.defender_hit - 20, 0, 100))

	# Symmetric defender support: enemy ally adjacent to defender grants defender hit/avoid/crit.
	ally1.pos = Vector2i(7, 7)
	ally2.pos = Vector2i(8, 7)
	ally3.pos = Vector2i(7, 8)
	enemy_ally.pos = Vector2i(3, 1)
	var def_bonds: Dictionary = { key_def: 50 }
	var fc_def: CombatForecast = CombatResolver.forecast(
		atk, def, grid, reg, all_units, Vector2i(-1, -1), def_bonds
	)
	t.assert_eq(fc_def.attacker_support_hit, 0)
	t.assert_eq(fc_def.defender_support_hit, 10)
	t.assert_eq(fc_def.defender_support_avoid, 10)
	t.assert_eq(fc_def.defender_support_crit, 5)
	t.assert_eq(fc_def.defender_support_rank, "B")
	t.assert_eq(fc_def.attacker_hit, clampi(solo_fc.attacker_hit - 10, 0, 100))
	t.assert_eq(fc_def.defender_hit, clampi(solo_fc.defender_hit + 10, 0, 100))
	t.assert_eq(fc_def.defender_crit, clampi(solo_fc.defender_crit + 5, 0, 100))

	# Resolved hit/crit chances match the bond-adjusted forecast exactly.
	ally1.pos = Vector2i(2, 3)
	enemy_ally.pos = Vector2i(8, 8)
	var resolve_units: Array[UnitInstance] = [atk, ally1, def]
	var fc_res_preview: CombatForecast = CombatResolver.forecast(
		atk, def, grid, reg, resolve_units, Vector2i(-1, -1), bonds_b
	)
	var events: Array[Dictionary] = CombatResolver.resolve(
		atk, def, grid, reg, BattleRng.new(909), resolve_units, bonds_b
	)
	t.assert_gt(events.size(), 0)
	var started: Dictionary = events[0]
	t.assert_eq(String(started["type"]), "combat_started")
	t.assert_eq(int(started["attacker_hit"]), fc_res_preview.attacker_hit)
	t.assert_eq(int(started["attacker_crit"]), fc_res_preview.attacker_crit)
	t.assert_eq(int(started["defender_hit"]), fc_res_preview.defender_hit)
	t.assert_eq(int(started["defender_crit"]), fc_res_preview.defender_crit)
	var strike_count: int = 0
	for ev: Dictionary in events:
		if String(ev["type"]) == "combat_strike":
			strike_count += 1
			if String(ev["attacker_id"]) == "p_cav":
				t.assert_eq(int(ev["hit_chance"]), fc_res_preview.attacker_hit)
				t.assert_eq(int(ev["crit_chance"]), fc_res_preview.attacker_crit)
			else:
				t.assert_eq(int(ev["hit_chance"]), fc_res_preview.defender_hit)
				t.assert_eq(int(ev["crit_chance"]), fc_res_preview.defender_crit)
	t.assert_gt(strike_count, 0)

	# BattleState.get_combat_forecast passes support_bonds through.
	var map_def: MapDef = MapDef.from_dict({
		"id": "test_support_bond_state",
		"name": "Support Bond State Test",
		"width": 8,
		"height": 8,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_cav", "character_id": "cavalier_1", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_lyra", "character_id": "lyra", "faction": "player", "x": 2, "y": 3 },
			{ "unit_id": "e_rowan", "character_id": "rowan", "faction": "enemy", "x": 3, "y": 2 },
		],
	})
	reg._maps[map_def.id] = map_def
	var state: BattleState = BattleState.new()
	state.setup(reg, map_def.id, 1337)
	state.set_support_bonds({ key_al1: 50 })
	var state_fc: CombatForecast = state.get_combat_forecast("p_cav", "e_rowan")
	t.assert_eq(state_fc.attacker_support_rank, "B")
	t.assert_eq(state_fc.attacker_support_hit, 10)
	t.assert_eq(state_fc.attacker_support_avoid, 10)
	t.assert_eq(state_fc.attacker_support_crit, 5)
	var unit_bonus: Dictionary = state.get_unit_support_bonus("p_cav")
	t.assert_eq(int(unit_bonus.get("hit", 0)), 10)
	t.assert_eq(String(unit_bonus.get("best_rank", "")), "B")
