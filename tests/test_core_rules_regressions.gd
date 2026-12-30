extends RefCounted
## Regression tests for combat, enemy AI, and roster rules in src/core.


func run_tests(t: TestContext) -> void:
	for case_def: Array in [
		["staff_cannot_attack_or_counter", _test_staff_cannot_attack],
		["auto_equip_prefers_a_real_weapon_over_a_staff", _test_auto_equip_prefers_weapon],
		["danger_zone_covers_bag_weapon_attacks", _test_danger_zone_covers_bag_weapons],
		["enemy_skips_attacks_that_do_nothing", _test_ai_skips_pointless_attacks],
		["enemy_still_attacks_for_a_status_effect", _test_ai_attacks_for_status],
		["enemy_advances_instead_of_hitting_a_wall", _test_ai_advances_before_wall],
		["terrain_change_keeps_map_height", _test_terrain_change_keeps_height],
		["forecast_stops_at_the_last_weapon_use", _test_forecast_last_use],
		["forecast_counts_a_replacement_weapon", _test_forecast_replacement],
		["projected_hp_stops_at_a_killing_blow", _test_projected_hp],
		["dance_only_targets_own_faction", _test_dance_own_faction],
		["class_change_equips_a_bag_weapon", _test_class_change_equips_bag_weapon],
		["roster_does_not_add_a_weapon_each_battle", _test_roster_no_extra_weapon],
		["roster_replaces_a_broken_last_weapon", _test_roster_replaces_broken_weapon],
	]:
		t.run_case(String(case_def[0]), func() -> void: (case_def[1] as Callable).call(t))


func _test_projected_hp(t: TestContext) -> void:
	var fc: CombatForecast = CombatForecast.new()
	fc.attacker_can_attack = true
	fc.defender_can_counter = true
	fc.attacker_hp_before = 10
	fc.defender_hp_before = 10
	fc.attacker_damage = 12
	fc.attacker_strikes = 1
	fc.defender_damage = 6
	fc.defender_strikes = 2
	t.assert_eq(fc.projected_hp(), Vector2i(10, 0), "A foe who falls to the first hit does not strike back")
	fc.attacker_damage = 5
	fc.attacker_strikes = 2
	t.assert_eq(fc.projected_hp(), Vector2i(4, 0), "One counter comes before the second hit, none after it")
	fc.defender_damage = 10
	t.assert_eq(fc.projected_hp(), Vector2i(0, 5), "A fallen attacker does not strike a second time")
	fc.attacker_can_attack = false
	t.assert_eq(fc.projected_hp(), Vector2i(10, 10), "Out of range nothing happens")


func _new_state(map_id: String) -> BattleState:
	var reg: DataRegistry = DataRegistry.new()
	reg.load_all()
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, 5)
	return state


## A flat 12x6 plains map with Rowan (p1) at (2, 2) and one brigand (e1) at the given tile.
func _new_duel(enemy_pos: Vector2i) -> BattleState:
	var reg: DataRegistry = DataRegistry.new()
	reg.load_all()
	var tiles: Array[Dictionary] = []
	reg._maps["test_core_duel"] = MapDef.from_dict({
		"id": "test_core_duel",
		"name": "Duel",
		"width": 12,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": tiles,
		"spawns": [
			{ "unit_id": "p1", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "e1", "character_id": "brigand_1", "faction": "enemy", "x": enemy_pos.x, "y": enemy_pos.y },
		],
	})
	var state: BattleState = BattleState.new()
	state.setup(reg, "test_core_duel", 5)
	return state


func _give_weapon(state: BattleState, unit: UnitInstance, item_id: String) -> void:
	unit.equipment["weapon"] = ItemInstance.from_def(state.registry.get_item_def(item_id), "test_" + item_id)


func _bag_ids(unit: UnitInstance) -> Array[String]:
	var ids: Array[String] = []
	for inst: ItemInstance in unit.bag:
		ids.append(inst.item_id)
	return ids


func _count_strikes(result: Dictionary, attacker_id: String) -> int:
	var count: int = 0
	for event: Dictionary in result["events"]:
		if String(event["type"]) == "combat_strike" and String(event["attacker_id"]) == attacker_id:
			count += 1
	return count


func _plan_has(plan: Array[BattleCommand], type: String) -> bool:
	for command: BattleCommand in plan:
		if command.type == type:
			return true
	return false


func _test_staff_cannot_attack(t: TestContext) -> void:
	var state: BattleState = _new_state("demo_skirmish")
	var maren: UnitInstance = state.get_unit("player_3")
	var brigand: UnitInstance = state.get_unit("enemy_1")
	brigand.pos = maren.pos + Vector2i(1, 0)
	_give_weapon(state, maren, "heal_staff")

	t.assert_empty(state.get_attackable_enemy_ids("player_3"), "A staff has no attack targets")
	t.assert_false(state.get_combat_forecast("player_3", "enemy_1").attacker_can_attack, "A staff cannot attack")
	t.assert_false(state.get_combat_forecast("enemy_1", "player_3").defender_can_counter, "A staff cannot counter")
	t.assert_false(bool(state.execute(BattleCommand.attack("player_3", "enemy_1"))["ok"]), "The attack is refused")


func _test_auto_equip_prefers_weapon(t: TestContext) -> void:
	var state: BattleState = _new_state("demo_skirmish")
	var maren: UnitInstance = state.get_unit("player_3")
	maren.equipment["weapon"] = null
	maren.bag.clear()
	maren.bag.append(ItemInstance.from_def(state.registry.get_item_def("heal_staff"), "staff"))
	maren.bag.append(ItemInstance.from_def(state.registry.get_item_def("fire_tome"), "tome"))

	maren.auto_equip_next_weapon(state.registry)
	t.assert_eq(maren.get_equipped_weapon().item_id, "fire_tome", "The tome is picked over the staff before it")
	maren.equipment["weapon"] = null
	maren.auto_equip_next_weapon(state.registry)
	t.assert_eq(maren.get_equipped_weapon().item_id, "heal_staff", "A staff is still better than nothing")


func _test_danger_zone_covers_bag_weapons(t: TestContext) -> void:
	# The brigand holds an iron axe (range 1) and has a hand axe (range 1-2) in its bag.
	var state: BattleState = _new_duel(Vector2i(9, 2))
	var rowan: UnitInstance = state.get_unit("p1")
	state.execute(BattleCommand.end_phase())
	var bag_attacks: int = 0
	for x: int in range(9):
		rowan.pos = Vector2i(x, 2)
		var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "e1")
		if not _plan_has(plan, "attack"):
			continue
		if _plan_has(plan, "equip_weapon"):
			bag_attacks += 1
		t.assert_true(state.get_danger_zone("enemy").has(rowan.pos), "Danger zone must cover %s" % str(rowan.pos))
		var threat: Dictionary = state.get_unit_threat_tiles("e1")
		t.assert_true(
			(threat["attack_tiles"] as Array).has(rowan.pos) or (threat["move_tiles"] as Array).has(rowan.pos),
			"Unit threat tiles must cover %s" % str(rowan.pos)
		)
	t.assert_gt(float(bag_attacks), 0.0, "The brigand should use its hand axe at least once")


func _test_ai_skips_pointless_attacks(t: TestContext) -> void:
	var state: BattleState = _new_duel(Vector2i(4, 2))
	state.get_unit("p1").level_bonus_stats["def"] = 60
	state.execute(BattleCommand.end_phase())
	t.assert_eq(state.get_combat_forecast("e1", "p1", Vector2i(3, 2)).attacker_damage, 0, "Setup: no damage")
	t.assert_false(_plan_has(AiController.decide_unit_actions(state, "e1"), "attack"), "A 0-damage attack is skipped")

	state.get_unit("p1").level_bonus_stats["def"] = 0
	t.assert_true(_plan_has(AiController.decide_unit_actions(state, "e1"), "attack"), "A useful attack is still made")


func _test_ai_attacks_for_status(t: TestContext) -> void:
	var state: BattleState = _new_duel(Vector2i(4, 2))
	var brigand: UnitInstance = state.get_unit("e1")
	brigand.active_class_id = "vanguard"
	brigand.bag.clear()
	state.get_unit("p1").level_bonus_stats["def"] = 60
	state.execute(BattleCommand.end_phase())

	_give_weapon(state, brigand, "iron_sword")
	t.assert_false(_plan_has(AiController.decide_unit_actions(state, "e1"), "attack"), "An iron sword does nothing here")
	_give_weapon(state, brigand, "venom_blade")
	t.assert_eq(state.get_combat_forecast("e1", "p1", Vector2i(3, 2)).attacker_damage, 0, "Setup: no damage")
	t.assert_true(_plan_has(AiController.decide_unit_actions(state, "e1"), "attack"), "Poison is worth a 0-damage hit")


func _test_ai_advances_before_wall(t: TestContext) -> void:
	# The marksman starts in range of a barricade, but has open ground to advance over.
	var state: BattleState = _new_state("demo_skirmish")
	state.execute(BattleCommand.end_phase())
	var marksman: UnitInstance = state.get_unit("enemy_6")
	t.assert_false(state.get_attackable_terrain_tiles("enemy_6").is_empty(), "Setup: a wall is in range")
	var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, "enemy_6")
	var start: Vector2i = marksman.pos
	for command: BattleCommand in plan:
		t.assert_true(bool(state.execute(command)["ok"]), "The plan should be legal")
	t.assert_ne(marksman.pos, start, "The marksman should advance")


func _test_terrain_change_keeps_height(t: TestContext) -> void:
	var state: BattleState = _new_state("highland_fortress")
	var tile: Vector2i = Vector2i(3, 4)
	var before: float = state.grid.get_elevation(tile)
	var old_default: float = state.registry.get_terrain(state.grid.get_terrain_id(tile)).default_elevation
	state.get_unit("player_3").pos = Vector2i(4, 4)
	t.assert_true(bool(state.execute(BattleCommand.attack_terrain("player_3", tile))["ok"]), "Fire hits the forest")

	var new_default: float = state.registry.get_terrain(state.grid.get_terrain_id(tile)).default_elevation
	var expected: float = before + new_default - old_default
	t.assert_true(
		absf(state.grid.get_elevation(tile) - expected) < 0.001,
		"Burnt forest should stay on its hill: expected %s, got %s" % [expected, state.grid.get_elevation(tile)]
	)


## Lyra with one arrow left, two tiles from a brigand that she can double.
func _new_last_arrow(t: TestContext) -> BattleState:
	var state: BattleState = _new_state("demo_skirmish")
	var lyra: UnitInstance = state.get_unit("player_2")
	var brigand: UnitInstance = state.get_unit("enemy_1")
	brigand.pos = lyra.pos + Vector2i(2, 0)
	brigand.level_bonus_stats["hp"] = 50
	brigand.hp = brigand.get_max_hp(state.registry)
	lyra.bag.clear()
	t.assert_eq(state.get_combat_forecast("player_2", "enemy_1").attacker_strikes, 2, "Setup: Lyra doubles")
	lyra.get_equipped_weapon().uses = 1
	return state


func _test_forecast_last_use(t: TestContext) -> void:
	var state: BattleState = _new_last_arrow(t)
	t.assert_eq(state.get_combat_forecast("player_2", "enemy_1").attacker_strikes, 1, "One arrow means one strike")
	var result: Dictionary = state.execute(BattleCommand.attack("player_2", "enemy_1"))
	t.assert_eq(_count_strikes(result, "player_2"), 1, "The battle matches the forecast")


func _test_forecast_replacement(t: TestContext) -> void:
	var state: BattleState = _new_last_arrow(t)
	var lyra: UnitInstance = state.get_unit("player_2")
	lyra.bag.append(ItemInstance.from_def(state.registry.get_item_def("iron_bow"), "spare_bow"))
	t.assert_eq(state.get_combat_forecast("player_2", "enemy_1").attacker_strikes, 2, "A spare bow allows both strikes")
	var result: Dictionary = state.execute(BattleCommand.attack("player_2", "enemy_1"))
	t.assert_eq(_count_strikes(result, "player_2"), 2, "The battle matches the forecast")


func _test_dance_own_faction(t: TestContext) -> void:
	var state: BattleState = _new_state("border_citadel")
	var dancer: UnitInstance = state.get_unit("player_1")
	var friend: UnitInstance = state.get_unit("player_2")
	var ally: UnitInstance = state.get_unit("ally_1")
	dancer.active_class_id = "dancer"
	dancer.pos = ally.pos + Vector2i(0, 1)
	friend.pos = dancer.pos + Vector2i(0, 1)
	ally.has_acted = true
	friend.has_acted = true

	var targets: Array[String] = state.get_assist_targets("player_1", "dance")
	t.assert_true(targets.has("player_2"), "A player unit that has acted can be danced for")
	t.assert_false(targets.has("ally_1"), "An NPC ally cannot act in the player phase, so a dance is wasted")
	t.assert_false(bool(state.execute(BattleCommand.assist("player_1", "dance", "ally_1"))["ok"]), "The dance is refused")


func _test_class_change_equips_bag_weapon(t: TestContext) -> void:
	var state: BattleState = _new_state("demo_skirmish")
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_true(bool(state.execute(BattleCommand.change_class("player_1", "mage"))["ok"]), "Rowan becomes a mage")
	t.assert_null(rowan.get_equipped_weapon(), "Setup: a mage cannot use Rowan's swords")
	t.assert_true(bool(state.execute(BattleCommand.change_class("player_1", "vanguard"))["ok"]), "Rowan changes back")
	t.assert_not_null(rowan.get_equipped_weapon(), "Rowan takes a sword from the bag again")


func _count_item(unit: UnitInstance, item_id: String) -> int:
	var weapon: ItemInstance = unit.get_equipped_weapon()
	return _bag_ids(unit).count(item_id) + (1 if weapon != null and weapon.item_id == item_id else 0)


func _test_roster_no_extra_weapon(t: TestContext) -> void:
	var state: BattleState = _new_state("demo_skirmish")
	var rowan: UnitInstance = state.get_unit("player_1")
	state.execute(BattleCommand.change_class("player_1", "mage"))
	var saved: Dictionary = rowan.serialize()
	var swords: int = _count_item(rowan, "iron_sword")

	var next: BattleState = _new_state("demo_skirmish")
	next.apply_campaign_roster({ "rowan": saved })
	var mage: UnitInstance = next.get_unit("player_1")
	t.assert_eq(mage.active_class_id, "mage", "Setup: the class carries over")
	t.assert_null(mage.get_equipped_weapon(), "A mage is not handed a sword it cannot use")
	t.assert_eq(_count_item(mage, "iron_sword"), swords, "No extra sword appears")

	# Saved unarmed, but with a usable sword in the bag: that sword is equipped, not a new one.
	saved["active_class_id"] = "vanguard"
	var third: BattleState = _new_state("demo_skirmish")
	third.apply_campaign_roster({ "rowan": saved })
	var vanguard: UnitInstance = third.get_unit("player_1")
	t.assert_not_null(vanguard.get_equipped_weapon(), "A bag sword is equipped")
	t.assert_eq(_count_item(vanguard, "iron_sword"), swords, "No extra sword appears")


func _test_roster_replaces_broken_weapon(t: TestContext) -> void:
	var state: BattleState = _new_state("demo_skirmish")
	var rowan: UnitInstance = state.get_unit("player_1")
	var default_id: String = rowan.get_equipped_weapon().item_id
	rowan.equipment["weapon"] = null
	rowan.bag.clear()

	var next: BattleState = _new_state("demo_skirmish")
	next.apply_campaign_roster({ "rowan": rowan.serialize() })
	t.assert_eq(next.get_unit("player_1").get_equipped_weapon().item_id, default_id, "An unarmed unit gets its default weapon")
