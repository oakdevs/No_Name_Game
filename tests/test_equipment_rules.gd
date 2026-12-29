extends RefCounted
## End-to-end BattleState.execute() tests for Equipment vs Bag rules,
## mid-combat weapon breaking auto-equip, adjacent ally trading, and consumables.


func run_tests(t: TestContext) -> void:
	t.run_case("weapon_swap_is_free_and_allows_followup_actions", func() -> void: _test_weapon_swap_is_free(t))
	t.run_case("accessory_unequip_ends_turn_and_advances_phase", func() -> void: _test_accessory_unequip_ends_turn(t))
	t.run_case("weapon_break_mid_combat_auto_equips_next_usable", func() -> void: _test_weapon_break_auto_equip(t))
	t.run_case("trade_adjacent_allies_and_reject_non_adjacent", func() -> void: _test_trade_rules(t))
	t.run_case("consumable_vulnerary_heals_depletes_and_ends_turn", func() -> void: _test_consumable_healing(t))
	t.run_case("staff_healing_scales_with_mag_awards_xp_and_rolls_back", func() -> void:
		_test_staff_healing(t)
	)
	t.run_case("ward_tonic_applies_guard_up_at_full_hp", func() -> void: _test_ward_tonic(t))
	t.run_case("antidote_cures_statuses_rejects_clean_and_rolls_back", func() -> void:
		_test_antidote_cure_status(t)
	)
	t.run_case("horseslayer_effectiveness_and_venom_blade_poison", func() -> void:
		_test_combat_item_effects(t)
	)


func _create_state(t: TestContext, rng_seed: int = 1337) -> BattleState:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load cleanly")
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", rng_seed)
	return state


func _has_event_type(events: Array[Dictionary], event_type: String) -> bool:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			return true
	return false


func _find_event(events: Array[Dictionary], event_type: String) -> Dictionary:
	for ev: Dictionary in events:
		if String(ev.get("type", "")) == event_type:
			return ev
	return {}


func _test_weapon_swap_is_free(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan)
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(rowan.bag[0].item_id, "steel_sword")

	# Swap iron_sword <-> steel_sword via BattleCommand.equip_weapon
	var swap_res: Dictionary = state.execute(BattleCommand.equip_weapon("player_1", 0))
	t.assert_true(bool(swap_res["ok"]), "Weapon swap should succeed: %s" % String(swap_res["error"]))
	t.assert_eq(rowan.get_equipped_weapon().item_id, "steel_sword")
	t.assert_eq(rowan.bag[0].item_id, "iron_sword")
	t.assert_false(rowan.has_acted, "Weapon swap must be free and must not end turn")
	t.assert_true(state.can_unit_act("player_1"), "Unit should remain active after weapon swap")

	var swap_events: Array[Dictionary] = swap_res["events"] as Array[Dictionary]
	var eq_ev: Dictionary = _find_event(swap_events, "weapon_equipped")
	t.assert_eq(String(eq_ev.get("item_id", "")), "steel_sword")
	t.assert_false(bool(eq_ev.get("ended_turn", true)), "weapon_equipped event should report ended_turn=false")

	# Unit can still move and wait on the same turn
	var path: Array[Vector2i] = state.find_move_path("player_1", Vector2i(9, 10))
	t.assert_eq(path.size(), 2)
	var move_res: Dictionary = state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res["ok"]), "Unit should be able to move after free weapon swap")
	t.assert_eq(rowan.pos, Vector2i(9, 10))
	t.assert_false(rowan.has_acted)

	var wait_res: Dictionary = state.execute(BattleCommand.wait("player_1"))
	t.assert_true(bool(wait_res["ok"]))
	t.assert_true(rowan.has_acted)


func _test_accessory_unequip_ends_turn(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan)
	t.assert_eq(rowan.get_equipped("accessory").item_id, "iron_ring")
	var def_with_ring: int = rowan.get_stat("def", state.registry)

	# End turns for all other player units so player_1 is the last unacted player unit
	for pu: UnitInstance in state.get_faction_units("player", true):
		if pu.unit_id != "player_1":
			t.assert_true(bool(state.execute(BattleCommand.wait(pu.unit_id))["ok"]))
	t.assert_eq(state.get_current_faction(), "player")

	# Unequipping accessory into bag ends player_1's turn and triggers phase transition
	var unequip_res: Dictionary = state.execute(BattleCommand.unequip_gear("player_1", "accessory"))
	t.assert_true(bool(unequip_res["ok"]), "Accessory unequip should succeed: %s" % String(unequip_res["error"]))
	t.assert_null(rowan.get_equipped("accessory"), "Accessory slot should now be empty")
	t.assert_eq(rowan.get_stat("def", state.registry), def_with_ring - 2, "Removing iron_ring should drop DEF by 2")
	t.assert_true(rowan.has_acted, "Unequipping accessory into bag must end unit's turn")

	var found_ring_in_bag: bool = false
	for item: ItemInstance in rowan.bag:
		if item.item_id == "iron_ring":
			found_ring_in_bag = true
	t.assert_true(found_ring_in_bag, "Unequipped iron_ring should be placed into bag")

	var events: Array[Dictionary] = unequip_res["events"] as Array[Dictionary]
	var uneq_ev: Dictionary = _find_event(events, "gear_unequipped")
	t.assert_eq(String(uneq_ev.get("slot_id", "")), "accessory")
	t.assert_eq(String(uneq_ev.get("item_id", "")), "iron_ring")
	t.assert_true(bool(uneq_ev.get("ended_turn", false)), "gear_unequipped must report ended_turn=true")
	t.assert_true(_has_event_type(events, "phase_ended"), "Last player unit ending turn should emit phase_ended")
	t.assert_true(_has_event_type(events, "phase_started"), "Should advance to enemy phase")
	t.assert_eq(state.get_current_faction(), "enemy")

	# On a fresh state, equipping an accessory from bag is free (equip_ends_turn == false in ruleset)
	var state2: BattleState = _create_state(t)
	var maren: UnitInstance = state2.get_unit("player_3")
	t.assert_null(maren.get_equipped("accessory"))
	maren.bag.append(ItemInstance.from_def(state2.registry.get_item_def("iron_ring"), "test_ring"))
	var ring_idx: int = maren.bag.size() - 1
	var eq_res: Dictionary = state2.execute(BattleCommand.equip_gear("player_3", "accessory", ring_idx))
	t.assert_true(bool(eq_res["ok"]), "Equipping accessory from bag should succeed")
	t.assert_eq(maren.get_equipped("accessory").item_id, "iron_ring")
	t.assert_false(maren.has_acted, "Equipping accessory should not end turn per base ruleset")


func _test_weapon_break_auto_equip(t: TestContext) -> void:
	var state: BattleState = _create_state(t, 42)
	var rowan: UnitInstance = state.get_unit("player_1")
	var brigand: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(rowan)
	t.assert_not_null(brigand)

	# Move rowan onto bridge (9, 7), adjacent to enemy_1 at (9, 6)
	var path: Array[Vector2i] = state.find_move_path("player_1", Vector2i(9, 7))
	t.assert_true(path.size() >= 2, "Rowan should reach (9, 7) on the bridge")
	var move_res: Dictionary = state.execute(BattleCommand.move("player_1", path))
	t.assert_true(bool(move_res["ok"]))

	# Set Rowan's equipped iron_sword to 1 use remaining; steel_sword is in bag[0]
	rowan.get_equipped_weapon().uses = 1
	t.assert_eq(rowan.bag[0].item_id, "steel_sword")

	var atk_res: Dictionary = state.execute(BattleCommand.attack("player_1", "enemy_1"))
	t.assert_true(bool(atk_res["ok"]), "Attack should succeed: %s" % String(atk_res["error"]))
	var events: Array[Dictionary] = atk_res["events"] as Array[Dictionary]

	var broken_ev: Dictionary = _find_event(events, "weapon_broken")
	t.assert_false(broken_ev.is_empty(), "Expected weapon_broken event when 1-use weapon strikes")
	t.assert_eq(String(broken_ev.get("unit_id", "")), "player_1")
	t.assert_eq(String(broken_ev.get("item_id", "")), "iron_sword")
	t.assert_eq(String(broken_ev.get("auto_equipped_id", "")), "steel_sword")

	t.assert_not_null(rowan.get_equipped_weapon(), "Unit should have auto-equipped steel_sword")
	t.assert_eq(rowan.get_equipped_weapon().item_id, "steel_sword")
	t.assert_true(rowan.has_acted)


func _test_trade_rules(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	var lyra: UnitInstance = state.get_unit("player_2")
	var maren: UnitInstance = state.get_unit("player_3")
	t.assert_not_null(rowan)
	t.assert_not_null(lyra)
	t.assert_not_null(maren)

	# Non-adjacent trade must fail without mutating undo stack or bags
	var undo_before: bool = state.can_rollback()
	var bad_trade: Dictionary = state.execute(BattleCommand.trade("player_1", "player_2", 0, -1))
	t.assert_false(bool(bad_trade["ok"]), "Trade with non-adjacent ally must fail validation")
	t.assert_eq(state.can_rollback(), undo_before, "Failed command must not push onto undo stack")

	# Move Maren from (10, 12) to (9, 12) adjacent to Rowan at (9, 11)
	var maren_path: Array[Vector2i] = state.find_move_path("player_3", Vector2i(9, 12))
	t.assert_true(bool(state.execute(BattleCommand.move("player_3", maren_path))["ok"]))
	t.assert_true(state.get_adjacent_ally_ids("player_1").has("player_3"))

	# Rowan starts with [steel_sword, vulnerary]; Maren starts with [vulnerary, heal_staff, ward_tonic]
	t.assert_eq(rowan.bag.size(), 2)
	t.assert_eq(maren.bag.size(), 3)

	# One-way give: Rowan gives vulnerary (index 1) to Maren
	var give_res: Dictionary = state.execute(BattleCommand.trade("player_1", "player_3", 1, -1))
	t.assert_true(bool(give_res["ok"]), "Adjacent trade give should succeed: %s" % String(give_res["error"]))
	t.assert_eq(rowan.bag.size(), 1)
	t.assert_eq(maren.bag.size(), 4)
	t.assert_eq(maren.bag[3].item_id, "vulnerary")
	t.assert_false(rowan.has_acted, "Trade must not end actor's turn")

	var give_ev: Dictionary = _find_event(give_res["events"] as Array[Dictionary], "items_traded")
	t.assert_eq(String(give_ev.get("given_item_id", "")), "vulnerary")
	t.assert_eq(String(give_ev.get("taken_item_id", "")), "")

	# Two-way swap: Rowan swaps steel_sword (0) with Maren's vulnerary (0)
	var swap_res: Dictionary = state.execute(BattleCommand.trade("player_1", "player_3", 0, 0))
	t.assert_true(bool(swap_res["ok"]), "Adjacent two-way trade swap should succeed")
	t.assert_eq(rowan.bag[0].item_id, "vulnerary")
	t.assert_eq(maren.bag[0].item_id, "steel_sword")
	t.assert_false(rowan.has_acted, "Two-way trade must not end actor's turn")

	# One-way take when actor bag is full should fail
	var cap: int = state.registry.get_ruleset().bag_capacity
	while rowan.bag.size() < cap:
		rowan.bag.append(ItemInstance.from_def(state.registry.get_item_def("vulnerary")))
	var full_res: Dictionary = state.execute(BattleCommand.trade("player_1", "player_3", -1, 0))
	t.assert_false(bool(full_res["ok"]), "One-way take into full bag must fail validation")


func _test_consumable_healing(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan)

	# Using vulnerary at full HP should fail validation
	var full_hp_res: Dictionary = state.execute(BattleCommand.use_item("player_1", 1, "player_1"))
	t.assert_false(bool(full_hp_res["ok"]), "Consumable heal at full HP should fail validation")

	# Damage Rowan and use vulnerary (bag index 1, heals 12, 3 uses)
	var max_hp: int = rowan.get_max_hp(state.registry)
	rowan.hp = max_hp - 15
	var heal_res: Dictionary = state.execute(BattleCommand.use_item("player_1", 1, "player_1"))
	t.assert_true(bool(heal_res["ok"]), "Vulnerary heal should succeed: %s" % String(heal_res["error"]))
	t.assert_eq(rowan.hp, max_hp - 3, "Vulnerary should restore 12 HP")
	t.assert_eq(rowan.bag[1].uses, 2, "Vulnerary uses should decrement from 3 to 2")
	t.assert_true(rowan.has_acted, "Using a consumable must end the unit's turn")

	var used_ev: Dictionary = _find_event(heal_res["events"] as Array[Dictionary], "item_used")
	t.assert_eq(String(used_ev.get("item_id", "")), "vulnerary")
	t.assert_eq(int(used_ev.get("amount", 0)), 12)
	t.assert_eq(int(used_ev.get("remaining_uses", -1)), 2)
	t.assert_false(bool(used_ev.get("depleted", true)))

	# Move Maren adjacent to Rowan and use a 1-use vulnerary to heal Rowan and deplete the item
	var maren: UnitInstance = state.get_unit("player_3")
	var maren_path: Array[Vector2i] = state.find_move_path("player_3", Vector2i(9, 12))
	t.assert_true(bool(state.execute(BattleCommand.move("player_3", maren_path))["ok"]))
	maren.bag[0].uses = 1

	var ally_heal_res: Dictionary = state.execute(BattleCommand.use_item("player_3", 0, "player_1"))
	t.assert_true(bool(ally_heal_res["ok"]), "Healing adjacent ally should succeed")
	t.assert_eq(rowan.hp, max_hp, "Healing should clamp at max HP")
	t.assert_eq(maren.bag.size(), 2, "Depleted consumable should be removed from bag")
	t.assert_eq(maren.bag[0].item_id, "heal_staff")
	t.assert_eq(maren.bag[1].item_id, "ward_tonic")
	t.assert_true(maren.has_acted)
	var ally_ev: Dictionary = _find_event(ally_heal_res["events"] as Array[Dictionary], "item_used")
	t.assert_true(bool(ally_ev.get("depleted", false)))


func _test_staff_healing(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	var maren: UnitInstance = state.get_unit("player_3")
	t.assert_not_null(rowan)
	t.assert_not_null(maren)
	if rowan == null or maren == null:
		return
	t.assert_eq(maren.get_equipped_weapon().item_id, "fire_tome")
	t.assert_eq(maren.bag[1].item_id, "heal_staff")
	t.assert_eq(state.find_usable_staff_bag_index(maren), 1)

	# Move Maren adjacent to Rowan at (9, 11).
	var path: Array[Vector2i] = state.find_move_path("player_3", Vector2i(9, 12))
	t.assert_true(path.size() >= 2, "Maren should be able to move to (9, 12)")
	t.assert_true(bool(state.execute(BattleCommand.move("player_3", path))["ok"]))

	# Full-HP and self-heal attempts are rejected without pushing undo snapshots.
	var full_hp_res: Dictionary = state.execute(BattleCommand.heal("player_3", "player_1", 1))
	t.assert_false(bool(full_hp_res["ok"]), "Staff heal at full HP should fail validation")
	var self_res: Dictionary = state.execute(BattleCommand.heal("player_3", "player_3", 1))
	t.assert_false(bool(self_res["ok"]), "Staff self-heal should fail validation")

	# Injure Rowan and verify healable query.
	var max_hp: int = rowan.get_max_hp(state.registry)
	rowan.hp = maxi(1, max_hp - 20)
	var hp_before: int = rowan.hp
	t.assert_true(state.get_healable_ally_ids("player_3").has("player_1"))

	var mag: int = maren.get_stat("mag", state.registry)
	var staff_def: ItemDef = state.registry.get_item_def("heal_staff")
	var expected_heal: int = staff_def.get_heal_amount(mag)
	t.assert_gt(
		float(expected_heal),
		float(int(staff_def.effect.get("base_heal", 0))),
		"Staff healing should scale above base heal with MAG"
	)
	var expected_hp_after: int = mini(max_hp, hp_before + expected_heal)
	var uses_before: int = maren.bag[1].uses
	var xp_before: int = maren.xp
	var job_xp_before: int = int(maren.job_xp.get("mage", 0))

	var heal_res: Dictionary = state.execute(BattleCommand.heal("player_3", "player_1", 1))
	t.assert_true(bool(heal_res["ok"]), "Staff heal should succeed: %s" % String(heal_res["error"]))
	t.assert_eq(rowan.hp, expected_hp_after)
	t.assert_eq(maren.bag[1].item_id, "heal_staff")
	t.assert_eq(maren.bag[1].uses, uses_before - 1)
	t.assert_eq(maren.xp, xp_before + 15)
	t.assert_eq(int(maren.job_xp.get("mage", 0)), job_xp_before + 15)
	t.assert_true(maren.has_acted, "Staff heal must end the unit's turn")

	var events: Array[Dictionary] = heal_res["events"] as Array[Dictionary]
	var heal_ev: Dictionary = _find_event(events, "unit_healed")
	t.assert_eq(String(heal_ev.get("unit_id", "")), "player_3")
	t.assert_eq(String(heal_ev.get("target_id", "")), "player_1")
	t.assert_eq(String(heal_ev.get("item_id", "")), "heal_staff")
	t.assert_eq(int(heal_ev.get("amount", -1)), expected_hp_after - hp_before)
	t.assert_eq(int(heal_ev.get("hp_before", -1)), hp_before)
	t.assert_eq(int(heal_ev.get("hp_after", -1)), expected_hp_after)
	t.assert_eq(int(heal_ev.get("remaining_uses", -1)), uses_before - 1)
	t.assert_false(bool(heal_ev.get("depleted", true)))
	t.assert_true(_has_event_type(events, "xp_gained"), "Staff heal should award Unit XP")
	t.assert_true(_has_event_type(events, "job_xp_gained"), "Staff heal should award Job XP")

	# Rollback restores exact HP, staff uses, XP, Job XP, and action flags.
	var rb_res: Dictionary = state.rollback(1)
	t.assert_true(bool(rb_res["ok"]))
	rowan = state.get_unit("player_1")
	maren = state.get_unit("player_3")
	t.assert_eq(rowan.hp, hp_before, "Rollback must restore target HP")
	t.assert_eq(maren.bag[1].item_id, "heal_staff")
	t.assert_eq(maren.bag[1].uses, uses_before, "Rollback must restore staff uses")
	t.assert_eq(maren.xp, xp_before, "Rollback must restore Unit XP")
	t.assert_eq(int(maren.job_xp.get("mage", 0)), job_xp_before, "Rollback must restore Job XP")
	t.assert_false(maren.has_acted, "Rollback must clear has_acted")


func _test_ward_tonic(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var maren: UnitInstance = state.get_unit("player_3")
	t.assert_not_null(maren)
	if maren == null:
		return
	t.assert_eq(maren.hp, maren.get_max_hp(state.registry), "Maren starts at full HP")
	t.assert_eq(maren.bag[2].item_id, "ward_tonic")

	var def_before: int = maren.get_stat("def", state.registry)
	var res_before: int = maren.get_stat("res", state.registry)
	var uses_before: int = maren.bag[2].uses

	var tonic_res: Dictionary = state.execute(BattleCommand.use_item("player_3", 2, "player_3"))
	t.assert_true(
		bool(tonic_res["ok"]),
		"Ward tonic apply_status should succeed at full HP: %s" % String(tonic_res["error"])
	)
	t.assert_true(maren.has_status("guard_up"), "Ward tonic should apply guard_up")
	t.assert_eq(maren.get_stat("def", state.registry), def_before + 3, "guard_up potency should add DEF")
	t.assert_eq(maren.get_stat("res", state.registry), res_before + 3, "guard_up potency should add RES")
	t.assert_eq(maren.bag[2].uses, uses_before - 1)
	t.assert_true(maren.has_acted)

	var events: Array[Dictionary] = tonic_res["events"] as Array[Dictionary]
	var used_ev: Dictionary = _find_event(events, "item_used")
	t.assert_eq(String(used_ev.get("item_id", "")), "ward_tonic")
	t.assert_eq(String(used_ev.get("effect_type", "")), "apply_status")
	var status_ev: Dictionary = _find_event(events, "status_applied")
	t.assert_eq(String(status_ev.get("unit_id", "")), "player_3")
	t.assert_eq(String(status_ev.get("source_id", "")), "player_3")
	t.assert_eq(String(status_ev.get("status_id", "")), "guard_up")
	t.assert_eq(int(status_ev.get("turns", 0)), 3)
	t.assert_eq(int(status_ev.get("potency", 0)), 3)


func _test_antidote_cure_status(t: TestContext) -> void:
	var state: BattleState = _create_state(t)
	var rowan: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(rowan)
	if rowan == null:
		return

	var antidote_def: ItemDef = state.registry.get_item_def("antidote")
	t.assert_not_null(antidote_def)
	rowan.bag.append(ItemInstance.from_def(antidote_def, "test_antidote"))
	var antidote_idx: int = rowan.bag.size() - 1

	# Reject when target has no curable status and do not push undo state.
	var reject: Dictionary = state.execute(BattleCommand.use_item("player_1", antidote_idx, "player_1"))
	t.assert_false(bool(reject.get("ok", true)), "Antidote should fail when target has no status")
	t.assert_eq(
		String(reject.get("error", "")),
		"Target has no curable status effects.",
		"Antidote rejection should report no curable statuses"
	)
	t.assert_eq(state.get_undo_depth(), 0, "Rejected antidote must not push undo snapshot")

	rowan.add_status("poison", 3, 4)
	rowan.add_status("slow", 2, 2)
	rowan.add_status("guard_up", 2, 3)
	var hp_before: int = rowan.hp
	var antidote_uses_before: int = rowan.bag[antidote_idx].uses

	var cure_res: Dictionary = state.execute(BattleCommand.use_item("player_1", antidote_idx, "player_1"))
	t.assert_true(bool(cure_res.get("ok", false)), "Antidote use should succeed: %s" % String(cure_res.get("error", "")))
	t.assert_false(rowan.has_status("poison"), "Antidote should remove poison")
	t.assert_false(rowan.has_status("slow"), "Antidote should remove slow")
	t.assert_true(rowan.has_status("guard_up"), "Antidote must preserve non-curable statuses")
	t.assert_eq(rowan.hp, hp_before, "Antidote must not alter HP")
	t.assert_eq(rowan.bag[antidote_idx].uses, antidote_uses_before - 1)
	t.assert_true(rowan.has_acted, "Using antidote must end the unit's turn")

	var events: Array[Dictionary] = cure_res.get("events", []) as Array[Dictionary]
	var used_ev: Dictionary = _find_event(events, "item_used")
	t.assert_eq(String(used_ev.get("effect_type", "")), "cure_status")
	var cured_ev: Dictionary = _find_event(events, "status_cured")
	t.assert_eq(String(cured_ev.get("unit_id", "")), "player_1")
	t.assert_eq(String(cured_ev.get("target_id", "")), "player_1")
	t.assert_eq(String(cured_ev.get("item_id", "")), "antidote")
	var cured_statuses: Array = cured_ev.get("cured_statuses", []) as Array
	t.assert_eq(cured_statuses.size(), 2)
	if cured_statuses.size() == 2:
		t.assert_eq(String(cured_statuses[0]), "poison")
		t.assert_eq(String(cured_statuses[1]), "slow")
	t.assert_eq(int(cured_ev.get("remaining_uses", -1)), antidote_uses_before - 1)
	t.assert_false(bool(cured_ev.get("depleted", true)))

	# Rollback restores statuses, item uses, and action flag.
	var rb: Dictionary = state.rollback(1)
	t.assert_true(bool(rb.get("ok", false)))
	rowan = state.get_unit("player_1")
	t.assert_true(rowan.has_status("poison"), "Rollback must restore poison")
	t.assert_true(rowan.has_status("slow"), "Rollback must restore slow")
	t.assert_true(rowan.has_status("guard_up"))
	t.assert_eq(rowan.bag[antidote_idx].uses, antidote_uses_before, "Rollback must restore antidote uses")
	t.assert_false(rowan.has_acted, "Rollback must restore actor action flag")

	# Depleting the last antidote use removes the item from the bag.
	rowan.bag[antidote_idx].uses = 1
	var deplete_res: Dictionary = state.execute(BattleCommand.use_item("player_1", antidote_idx, "player_1"))
	t.assert_true(bool(deplete_res.get("ok", false)))
	t.assert_eq(rowan.bag.size(), 2, "Depleted antidote should be removed from bag")
	var deplete_events: Array[Dictionary] = deplete_res.get("events", []) as Array[Dictionary]
	var deplete_cured: Dictionary = _find_event(deplete_events, "status_cured")
	t.assert_true(bool(deplete_cured.get("depleted", false)))
	t.assert_eq(int(deplete_cured.get("remaining_uses", -1)), 0)

	# Adjacent allied target can also be cured.
	var maren: UnitInstance = state.get_unit("player_3")
	t.assert_not_null(maren)
	var maren_path: Array[Vector2i] = state.find_move_path("player_3", Vector2i(9, 12))
	t.assert_true(bool(state.execute(BattleCommand.move("player_3", maren_path))["ok"]))
	maren = state.get_unit("player_3")
	maren.bag.append(ItemInstance.from_def(antidote_def, "maren_antidote"))
	var maren_antidote_idx: int = maren.bag.size() - 1
	rowan = state.get_unit("player_1")
	rowan.add_status("poison", 2, 4)
	var ally_cure: Dictionary = state.execute(
		BattleCommand.use_item("player_3", maren_antidote_idx, "player_1")
	)
	t.assert_true(
		bool(ally_cure.get("ok", false)),
		"Antidote should cure an adjacent ally: %s" % String(ally_cure.get("error", ""))
	)
	t.assert_false(rowan.has_status("poison"), "Adjacent ally's poison should be cured")


func _test_combat_item_effects(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load cleanly")

	var map_def: MapDef = MapDef.from_dict({
		"id": "test_combat_item_effects",
		"name": "Combat Item Effects",
		"width": 6,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [],
	})
	var grid: TacticalGrid = TacticalGrid.new()
	grid.setup(map_def, reg)

	var attacker: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p_lancer",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)
	var cavalier: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "e_cav",
		"character_id": "cavalier_1",
		"faction": "enemy",
		"x": 2,
		"y": 1,
	}, reg)
	var brigand: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "e_brig",
		"character_id": "brigand_1",
		"faction": "enemy",
		"x": 1,
		"y": 2,
	}, reg)
	t.assert_not_null(reg.get_item_def("horseslayer"))
	t.assert_not_null(reg.get_item_def("venom_blade"))

	var horseslayer_def: ItemDef = reg.get_item_def("horseslayer")
	attacker.equipment["weapon"] = ItemInstance.from_def(horseslayer_def, "test_horseslayer")
	var all_units: Array[UnitInstance] = [attacker, cavalier, brigand]
	var fc_cav: CombatForecast = CombatResolver.forecast(attacker, cavalier, grid, reg, all_units)
	t.assert_true(fc_cav.attacker_can_attack)
	t.assert_true(fc_cav.attacker_effective, "Horseslayer should be effective against cavalry")
	var fc_brig: CombatForecast = CombatResolver.forecast(attacker, brigand, grid, reg, all_units)
	t.assert_true(fc_brig.attacker_can_attack)
	t.assert_false(fc_brig.attacker_effective, "Horseslayer should not be effective against infantry")

	var iron_lance_def: ItemDef = reg.get_item_def("iron_lance")
	var baseline: UnitInstance = UnitInstance.deserialize(attacker.serialize())
	baseline.equipment["weapon"] = ItemInstance.from_def(iron_lance_def, "test_iron_lance")
	var fc_base: CombatForecast = CombatResolver.forecast(baseline, cavalier, grid, reg, all_units)
	t.assert_false(fc_base.attacker_effective)
	t.assert_gt(
		float(fc_cav.attacker_damage),
		float(fc_base.attacker_damage),
		"Horseslayer should deal more damage than an equal-might lance to cavalry"
	)

	# Venom Blade poisons a surviving target when its hit lands.
	var venom_attacker: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p_venom",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)
	var venom_target: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "e_venom_target",
		"character_id": "brigand_1",
		"faction": "enemy",
		"x": 2,
		"y": 1,
	}, reg)
	venom_attacker.equipment["weapon"] = ItemInstance.from_def(
		reg.get_item_def("venom_blade"),
		"test_venom_blade"
	)
	var combat_events: Array[Dictionary] = CombatResolver.resolve(
		venom_attacker,
		venom_target,
		grid,
		reg,
		BattleRng.new(909),
		[venom_attacker, venom_target]
	)
	t.assert_true(venom_target.alive, "Venom target should survive to receive poison")
	t.assert_true(venom_target.has_status("poison"), "Venom Blade hit should inflict poison")
	t.assert_eq(venom_target.get_status_potency("poison", 4), 4, "Venom Blade poison potency should be 4")
	var poison_ev: Dictionary = _find_event(combat_events, "status_applied")
	t.assert_false(poison_ev.is_empty(), "Venom Blade hit should emit status_applied")
	t.assert_eq(String(poison_ev.get("unit_id", "")), "e_venom_target")
	t.assert_eq(String(poison_ev.get("source_id", "")), "p_venom")
	t.assert_eq(String(poison_ev.get("status_id", "")), "poison")
	t.assert_eq(int(poison_ev.get("turns", 0)), 3)
	t.assert_eq(int(poison_ev.get("potency", 0)), 4)
