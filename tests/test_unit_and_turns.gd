extends RefCounted
## Unit tests for ItemInstance, UnitInstance (class-driven stats/progression,
## Equipment vs Bag rules, serialization), and PhaseTurnScheduler.


func run_tests(t: TestContext) -> void:
	t.run_case("item_instance_lifecycle_and_serialization", func() -> void: _test_item_instance_lifecycle(t))
	t.run_case("class_driven_stats_and_job_xp_mastery", func() -> void: _test_class_driven_stats_and_progression(t))
	t.run_case("class_change_updates_stats_and_weapon", func() -> void: _test_class_change(t))
	t.run_case("weapon_free_swap_and_auto_equip_on_break", func() -> void: _test_weapon_swap_and_break_auto_equip(t))
	t.run_case("accessory_unequip_ends_turn_and_bag_capacity", func() -> void: _test_accessory_rules_and_bag_capacity(t))
	t.run_case("unit_serialize_deserialize_roundtrip", func() -> void: _test_unit_serialization(t))
	t.run_case("timed_status_effects_ticks_and_stat_mods", func() -> void: _test_timed_status_effects(t))
	t.run_case("phase_turn_scheduler_flow_and_serialization", func() -> void: _test_phase_turn_scheduler(t))


func _load_base_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	return reg


func _test_item_instance_lifecycle(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var sword_def: ItemDef = reg.get_item_def("iron_sword")
	var ring_def: ItemDef = reg.get_item_def("iron_ring")
	t.assert_not_null(sword_def)
	t.assert_not_null(ring_def)

	var sword: ItemInstance = ItemInstance.from_def(sword_def, "test_sword_1")
	t.assert_eq(sword.instance_id, "test_sword_1")
	t.assert_eq(sword.item_id, "iron_sword")
	t.assert_eq(sword.uses, 30)
	t.assert_false(sword.is_infinite())
	t.assert_false(sword.is_broken())

	# Decrement without breaking
	t.assert_false(sword.consume_use(10), "Consuming 10/30 uses should not break sword")
	t.assert_eq(sword.uses, 20)
	t.assert_false(sword.is_broken())

	# Exact breaking use returns true once
	t.assert_true(sword.consume_use(20), "Consuming remaining uses should return true (just broke)")
	t.assert_eq(sword.uses, 0)
	t.assert_true(sword.is_broken())
	t.assert_false(sword.consume_use(1), "Consuming on an already-broken item should return false")

	# Infinite uses item
	var ring: ItemInstance = ItemInstance.from_def(ring_def)
	t.assert_true(ring.instance_id != "", "Auto-generated instance_id should be non-empty")
	t.assert_true(ring.is_infinite())
	t.assert_false(ring.is_broken())
	t.assert_false(ring.consume_use(5), "Infinite item should never break")
	t.assert_eq(ring.uses, -1)

	# Duplicate and serialize/deserialize
	var dup: ItemInstance = sword.duplicate_instance()
	dup.uses = 12
	t.assert_eq(sword.uses, 0, "Mutating duplicate must not affect original")

	var raw: Dictionary = dup.serialize()
	var restored: ItemInstance = ItemInstance.deserialize(raw)
	t.assert_eq(restored.instance_id, dup.instance_id)
	t.assert_eq(restored.item_id, dup.item_id)
	t.assert_eq(restored.uses, 12)


func _test_class_driven_stats_and_progression(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var spawn: Dictionary = {
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 5,
		"y": 7,
	}
	var rowan: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)

	t.assert_eq(rowan.unit_id, "player_1")
	t.assert_eq(rowan.character_id, "rowan")
	t.assert_eq(rowan.display_name, "Rowan")
	t.assert_eq(rowan.faction, "player")
	t.assert_eq(rowan.active_class_id, "vanguard")
	t.assert_eq(rowan.pos, Vector2i(5, 7))
	t.assert_true(rowan.alive)
	t.assert_eq(int(rowan.job_xp.get("vanguard", -1)), 0)

	# Vanguard base + Rowan stat_mods (hp+2, spd+1) + Guard Ring (def+2, res+1)
	var stats: Dictionary = rowan.get_effective_stats(reg)
	t.assert_eq(int(stats["hp"]), 26, "24 class + 2 char mod")
	t.assert_eq(int(stats["str"]), 8)
	t.assert_eq(int(stats["mag"]), 2)
	t.assert_eq(int(stats["dex"]), 7)
	t.assert_eq(int(stats["spd"]), 8, "7 class + 1 char mod")
	t.assert_eq(int(stats["lck"]), 5)
	t.assert_eq(int(stats["def"]), 8, "6 class + 2 iron_ring")
	t.assert_eq(int(stats["res"]), 4, "3 class + 1 iron_ring")
	t.assert_eq(int(stats["mov"]), 5)
	t.assert_eq(int(stats["con"]), 8)
	t.assert_eq(rowan.get_max_hp(reg), 26)
	t.assert_eq(rowan.hp, 26)
	t.assert_eq(rowan.get_stat("def", reg), 8)
	t.assert_eq(rowan.get_movement_type(reg), "infantry")
	t.assert_true(rowan.get_tags(reg).has("infantry"))

	# Initial skills: personal (duelist_focus) + vanguard lv0 (vanguard_stance)
	var initial_skills: Array[String] = rowan.get_active_skill_ids(reg)
	t.assert_eq(initial_skills.size(), 2)
	t.assert_eq(initial_skills[0], "duelist_focus")
	t.assert_eq(initial_skills[1], "vanguard_stance")

	# Award partial Job XP (50 / 100)
	var xp_res1: Dictionary = rowan.award_job_xp(50, reg)
	t.assert_eq(int(xp_res1["gained"]), 50)
	t.assert_eq(int(xp_res1["total"]), 50)
	t.assert_false(bool(xp_res1["newly_mastered"]))
	t.assert_empty(xp_res1["newly_unlocked_skills"])
	t.assert_empty(rowan.mastered_classes)

	# Award remaining Job XP to reach 100 -> mastery + resolve unlocked
	var xp_res2: Dictionary = rowan.award_job_xp(50, reg)
	t.assert_eq(int(xp_res2["gained"]), 50)
	t.assert_eq(int(xp_res2["total"]), 100)
	t.assert_true(bool(xp_res2["newly_mastered"]), "Should master vanguard at 100 XP")
	var unlocked: Array[String] = xp_res2["newly_unlocked_skills"]
	t.assert_eq(unlocked.size(), 1)
	t.assert_eq(unlocked[0], "resolve")
	t.assert_true(rowan.mastered_classes.has("vanguard"))

	var mastered_skills: Array[String] = rowan.get_active_skill_ids(reg)
	t.assert_true(mastered_skills.has("duelist_focus"))
	t.assert_true(mastered_skills.has("vanguard_stance"))
	t.assert_true(mastered_skills.has("resolve"))

	# Additional XP should not double-master or re-unlock
	var xp_res3: Dictionary = rowan.award_job_xp(25, reg)
	t.assert_eq(int(xp_res3["total"]), 125)
	t.assert_false(bool(xp_res3["newly_mastered"]))
	t.assert_empty(xp_res3["newly_unlocked_skills"])


func _test_class_change(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var rowan: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)

	# Master vanguard first so mastery skills carry across class change
	rowan.award_job_xp(100, reg)
	t.assert_eq(rowan.hp, 26)

	# Change to cavalier (hp 22 + 2 mod = 24, mov 7, movement_type cavalry, swords still allowed)
	t.assert_false(rowan.change_class("nonexistent_class", reg), "Unknown class should fail")
	t.assert_true(rowan.change_class("cavalier", reg))
	t.assert_eq(rowan.active_class_id, "cavalier")
	t.assert_eq(rowan.get_movement_type(reg), "cavalry")
	t.assert_true(rowan.get_tags(reg).has("cavalry"))
	t.assert_eq(rowan.get_max_hp(reg), 24)
	t.assert_eq(rowan.hp, 24, "HP should clamp down to new class max HP")
	t.assert_eq(rowan.get_stat("mov", reg), 7)
	t.assert_eq(int(rowan.job_xp.get("cavalier", -1)), 0)
	t.assert_not_null(rowan.get_equipped_weapon())
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword", "Cavalier can still wield swords")

	var cav_skills: Array[String] = rowan.get_active_skill_ids(reg)
	t.assert_true(cav_skills.has("duelist_focus"), "Personal skill preserved")
	t.assert_true(cav_skills.has("pack_tactics"), "New class skill active")
	t.assert_true(cav_skills.has("resolve"), "Mastered vanguard skill carried over")

	# Add a bow to bag and change to archer -> sword becomes incompatible, bow auto-equips
	var bow_def: ItemDef = reg.get_item_def("iron_bow")
	rowan.bag.append(ItemInstance.from_def(bow_def, "rowan_backup_bow"))
	t.assert_true(rowan.change_class("archer", reg))
	t.assert_eq(rowan.get_movement_type(reg), "infantry")
	t.assert_eq(rowan.get_max_hp(reg), 22, "20 archer + 2 rowan mod")
	t.assert_eq(rowan.hp, 22)
	t.assert_not_null(rowan.get_equipped_weapon())
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_bow", "Incompatible sword replaced by bow from bag")

	var found_old_sword_in_bag: bool = false
	for item: ItemInstance in rowan.bag:
		if item.item_id == "iron_sword":
			found_old_sword_in_bag = true
			break
	t.assert_true(found_old_sword_in_bag, "Old incompatible sword should be moved into bag")


func _test_weapon_swap_and_break_auto_equip(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var rowan: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 2,
		"y": 2,
	}, reg)

	# Rowan starts with iron_sword equipped, bag = [steel_sword, vulnerary]
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(rowan.bag.size(), 2)
	t.assert_eq(rowan.bag[0].item_id, "steel_sword")
	t.assert_eq(rowan.bag[1].item_id, "vulnerary")

	# Free weapon swap from bag[0]
	var swap_res: Dictionary = rowan.swap_weapon_from_bag(0, reg)
	t.assert_true(bool(swap_res["ok"]), "Weapon swap should succeed")
	t.assert_false(bool(swap_res["ends_turn"]), "Weapon swap must be free (ends_turn == false)")
	t.assert_eq(rowan.get_equipped_weapon().item_id, "steel_sword")
	t.assert_eq(rowan.bag[0].item_id, "iron_sword", "Previous weapon placed in swapped bag slot")

	# Reject equipping consumable in weapon slot
	var bad_consumable: Dictionary = rowan.swap_weapon_from_bag(1, reg)
	t.assert_false(bool(bad_consumable["ok"]), "Consumable cannot be equipped in weapon slot")

	# Reject weapon disallowed by class (vanguard cannot use bow)
	rowan.bag.append(ItemInstance.from_def(reg.get_item_def("iron_bow"), "illegal_bow"))
	var bad_weapon: Dictionary = rowan.swap_weapon_from_bag(2, reg)
	t.assert_false(bool(bad_weapon["ok"]), "Vanguard cannot equip bow")

	# Break equipped steel_sword -> auto_equip_next_weapon equips iron_sword from bag (skipping vulnerary & bow)
	var active_weapon: ItemInstance = rowan.get_equipped_weapon()
	t.assert_true(active_weapon.consume_use(25), "Steel sword should break at 0 uses")
	t.assert_true(active_weapon.is_broken())

	var replacement: ItemInstance = rowan.auto_equip_next_weapon(reg)
	t.assert_not_null(replacement, "Should auto-equip next usable weapon from bag")
	t.assert_eq(replacement.item_id, "iron_sword")
	t.assert_eq(rowan.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(rowan.bag.size(), 2, "iron_sword removed from bag, leaving vulnerary and iron_bow")

	# Break iron_sword with no usable weapon left in bag -> returns null and clears slot
	t.assert_true(rowan.get_equipped_weapon().consume_use(30))
	var none_left: ItemInstance = rowan.auto_equip_next_weapon(reg)
	t.assert_null(none_left, "No usable weapon left in bag should return null")
	t.assert_null(rowan.get_equipped_weapon(), "Broken weapon slot should be cleared to null")


func _test_accessory_rules_and_bag_capacity(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var ruleset: RulesetDef = reg.get_ruleset()
	t.assert_eq(ruleset.bag_capacity, 6)

	var rowan: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 2,
		"y": 2,
	}, reg)

	# Rowan starts with iron_ring (+2 def, +1 res)
	t.assert_not_null(rowan.get_equipped("accessory"))
	t.assert_eq(rowan.get_stat("def", reg), 8)
	t.assert_eq(rowan.get_stat("res", reg), 4)

	# Unequip accessory into bag -> ends_turn MUST be true
	var unequip_res: Dictionary = rowan.unequip_gear_to_bag("accessory", reg)
	t.assert_true(bool(unequip_res["ok"]), "Unequipping accessory should succeed")
	t.assert_true(bool(unequip_res["ends_turn"]), "Unequipping accessory must end unit turn")
	t.assert_null(rowan.get_equipped("accessory"))
	t.assert_eq(rowan.bag.size(), 3)
	t.assert_eq(rowan.bag[2].item_id, "iron_ring")
	t.assert_eq(rowan.get_stat("def", reg), 6, "Def bonus removed when accessory unequipped")
	t.assert_eq(rowan.get_stat("res", reg), 3, "Res bonus removed when accessory unequipped")

	# Unequipping an already-empty slot fails
	var empty_res: Dictionary = rowan.unequip_gear_to_bag("accessory", reg)
	t.assert_false(bool(empty_res["ok"]))

	# Re-equip accessory from bag -> ends_turn is false per ruleset
	var equip_res: Dictionary = rowan.equip_gear_from_bag("accessory", 2, reg)
	t.assert_true(bool(equip_res["ok"]))
	t.assert_false(bool(equip_res["ends_turn"]))
	t.assert_not_null(rowan.get_equipped("accessory"))
	t.assert_eq(rowan.get_equipped("accessory").item_id, "iron_ring")
	t.assert_eq(rowan.get_stat("def", reg), 8)

	# Fill bag to capacity (6 items) -> unequip_gear_to_bag must fail
	var vuln_def: ItemDef = reg.get_item_def("vulnerary")
	while rowan.bag.size() < ruleset.bag_capacity:
		rowan.bag.append(ItemInstance.from_def(vuln_def))
	t.assert_eq(rowan.bag.size(), 6)

	var full_res: Dictionary = rowan.unequip_gear_to_bag("accessory", reg)
	t.assert_false(bool(full_res["ok"]), "Unequipping when bag is full must be rejected")
	t.assert_not_null(rowan.get_equipped("accessory"), "Accessory must remain equipped on failure")
	t.assert_eq(rowan.bag.size(), 6)


func _test_unit_serialization(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var rowan: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 4,
		"y": 6,
	}, reg)

	rowan.hp = 17
	rowan.pos = Vector2i(7, 3)
	rowan.has_moved = true
	rowan.has_acted = true
	rowan.award_job_xp(100, reg)
	rowan.get_equipped_weapon().consume_use(4)
	rowan.unequip_gear_to_bag("accessory", reg)

	var serialized: Dictionary = rowan.serialize()
	var restored: UnitInstance = UnitInstance.deserialize(serialized)

	t.assert_eq(restored.unit_id, rowan.unit_id)
	t.assert_eq(restored.character_id, rowan.character_id)
	t.assert_eq(restored.display_name, rowan.display_name)
	t.assert_eq(restored.faction, rowan.faction)
	t.assert_eq(restored.active_class_id, rowan.active_class_id)
	t.assert_eq(restored.pos, Vector2i(7, 3))
	t.assert_eq(restored.hp, 17)
	t.assert_eq(restored.alive, true)
	t.assert_eq(restored.has_moved, true)
	t.assert_eq(restored.has_acted, true)
	t.assert_eq(int(restored.job_xp["vanguard"]), 100)
	t.assert_eq(restored.mastered_classes, ["vanguard"] as Array[String])
	t.assert_not_null(restored.get_equipped_weapon())
	t.assert_eq(restored.get_equipped_weapon().item_id, "iron_sword")
	t.assert_eq(restored.get_equipped_weapon().uses, 26)
	t.assert_null(restored.get_equipped("accessory"))
	t.assert_eq(restored.bag.size(), 3)
	t.assert_eq(restored.bag[2].item_id, "iron_ring")
	t.assert_eq(restored.sprite_id, rowan.sprite_id)
	t.assert_eq(restored.portrait_id, rowan.portrait_id)
	t.assert_eq(restored.model_id, rowan.model_id)
	t.assert_eq(restored.ai_profile, rowan.ai_profile)

	# Verify deep isolation (mutating restored does not affect original)
	restored.get_equipped_weapon().consume_use(10)
	restored.job_xp["vanguard"] = 5
	t.assert_eq(rowan.get_equipped_weapon().uses, 26)
	t.assert_eq(int(rowan.job_xp["vanguard"]), 100)


func _test_timed_status_effects(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var rowan: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "player_1",
		"character_id": "rowan",
		"faction": "player",
		"x": 2,
		"y": 2,
	}, reg)

	var base_stats: Dictionary = rowan.get_effective_stats(reg)
	var base_mov: int = rowan.get_effective_mov(reg)
	t.assert_empty(rowan.status_effects)
	t.assert_empty(rowan.get_status_ids())

	# Invalid status IDs/turns are ignored.
	rowan.add_status("", 3)
	rowan.add_status("poison", 0, 4)
	rowan.add_status("poison", -2, 4)
	t.assert_empty(rowan.status_effects)

	# Stat-modifying statuses: explicit guard_up potency, default power_up +3, default slow mov -2 / spd -3.
	rowan.add_status("guard_up", 2, 4)
	rowan.add_status("power_up", 2)
	rowan.add_status("slow", 2)
	var mod_stats: Dictionary = rowan.get_effective_stats(reg)
	t.assert_eq(int(mod_stats["def"]), int(base_stats["def"]) + 4, "guard_up potency adds def")
	t.assert_eq(int(mod_stats["res"]), int(base_stats["res"]) + 4, "guard_up potency adds res")
	t.assert_eq(int(mod_stats["str"]), int(base_stats["str"]) + 3, "power_up default +3 str")
	t.assert_eq(int(mod_stats["mag"]), int(base_stats["mag"]) + 3, "power_up default +3 mag")
	t.assert_eq(int(mod_stats["spd"]), maxi(1, int(base_stats["spd"]) - 3), "slow -3 spd")
	t.assert_eq(int(mod_stats["mov"]), maxi(1, int(base_stats["mov"]) - 2), "slow default -2 mov")
	t.assert_eq(rowan.get_effective_mov(reg), maxi(1, base_mov - 2), "get_effective_mov applies slow")

	# Refresh keeps max turns and max potency, never downgrades.
	rowan.add_status("poison", 2, 6)
	rowan.add_status("poison", 5, 3)
	rowan.add_status("poison", 1, 1)
	t.assert_true(rowan.has_status("poison"))
	t.assert_eq(rowan.get_status_ids().size(), 4)
	t.assert_true(rowan.get_status_ids().has("guard_up"))
	t.assert_true(rowan.get_status_ids().has("power_up"))
	t.assert_true(rowan.get_status_ids().has("slow"))
	var poison_effect: Dictionary = {}
	for effect: Dictionary in rowan.get_status_effects():
		if String(effect["id"]) == "poison":
			poison_effect = effect
	t.assert_eq(int(poison_effect["turns"]), 5, "refresh keeps max turns")
	t.assert_eq(int(poison_effect["potency"]), 6, "refresh keeps max potency")

	# get_status_effects returns shallow copies (mutation does not leak).
	var copied_effects: Array[Dictionary] = rowan.get_status_effects()
	copied_effects[0]["turns"] = 999
	t.assert_eq(int(rowan.status_effects[0]["turns"]), 2, "status effect copies must be isolated")

	# remove_status strips matching entry and its stat modifiers.
	rowan.remove_status("slow")
	t.assert_false(rowan.has_status("slow"))
	t.assert_eq(rowan.get_stat("mov", reg), int(base_stats["mov"]))
	t.assert_eq(rowan.get_stat("spd", reg), int(base_stats["spd"]))

	# Serialize/deserialize persists statuses cleanly.
	var serialized: Dictionary = rowan.serialize()
	t.assert_true(serialized.has("status_effects"))
	var restored: UnitInstance = UnitInstance.deserialize(serialized)
	t.assert_eq(restored.get_status_ids().size(), 3)
	t.assert_true(restored.has_status("guard_up"))
	t.assert_true(restored.has_status("power_up"))
	t.assert_true(restored.has_status("poison"))
	var restored_poison: Dictionary = {}
	for effect: Dictionary in restored.get_status_effects():
		if String(effect["id"]) == "poison":
			restored_poison = effect
	t.assert_eq(int(restored_poison["turns"]), 5)
	t.assert_eq(int(restored_poison["potency"]), 6)
	restored.status_effects[0]["turns"] = 1
	t.assert_eq(int(rowan.status_effects[0]["turns"]), 2, "deserialized statuses must be independent copies")

	# Legacy snapshots without status_effects default to [].
	var legacy: Dictionary = rowan.serialize()
	legacy.erase("status_effects")
	var legacy_restored: UnitInstance = UnitInstance.deserialize(legacy)
	t.assert_empty(legacy_restored.status_effects)
	t.assert_empty(legacy_restored.get_status_ids())

	# clear_statuses removes everything.
	rowan.clear_statuses()
	t.assert_false(rowan.has_status("guard_up"))
	t.assert_empty(rowan.get_status_ids())

	# Slow clamps mov and spd to at least 1.
	var slow_unit: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "slow_unit",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 1,
	}, reg)
	var slow_base_stats: Dictionary = slow_unit.get_effective_stats(reg)
	slow_unit.add_status("slow", 1, 99)
	t.assert_eq(slow_unit.get_stat("mov", reg), 1, "slow mov clamps to >= 1")
	t.assert_eq(slow_unit.get_stat("spd", reg), maxi(1, int(slow_base_stats["spd"]) - 3), "slow spd penalty is -3 clamped >= 1")
	t.assert_eq(slow_unit.get_effective_mov(reg), 1, "get_effective_mov clamps to >= 1")

	# Poison deals potency (default 4) non-lethal damage and expires after turns.
	var poisoned: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "poisoned_unit",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 2,
	}, reg)
	poisoned.hp = 3
	poisoned.add_status("poison", 2, 5)
	var tick1: Array[Dictionary] = poisoned.tick_statuses(reg)
	t.assert_eq(tick1.size(), 1)
	t.assert_eq(String(tick1[0]["id"]), "poison")
	t.assert_eq(int(tick1[0]["hp_before"]), 3)
	t.assert_eq(int(tick1[0]["hp_after"]), 1, "poison damage is non-lethal")
	t.assert_eq(int(tick1[0]["delta"]), -2)
	t.assert_eq(int(tick1[0]["turns_remaining"]), 1)
	t.assert_false(bool(tick1[0]["expired"]))
	t.assert_eq(poisoned.hp, 1)
	t.assert_true(poisoned.has_status("poison"))

	var tick2: Array[Dictionary] = poisoned.tick_statuses(reg)
	t.assert_eq(tick2.size(), 1)
	t.assert_eq(int(tick2[0]["hp_before"]), 1)
	t.assert_eq(int(tick2[0]["hp_after"]), 1, "poison cannot drop hp below 1")
	t.assert_eq(int(tick2[0]["delta"]), 0)
	t.assert_eq(int(tick2[0]["turns_remaining"]), 0)
	t.assert_true(bool(tick2[0]["expired"]))
	t.assert_false(poisoned.has_status("poison"), "expired status should be removed")

	# Default poison potency is 4.
	var default_poison: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "default_poison",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 3,
	}, reg)
	default_poison.hp = 20
	default_poison.add_status("poison", 1, 0)
	var tick_def_poison: Array[Dictionary] = default_poison.tick_statuses(reg)
	t.assert_eq(int(tick_def_poison[0]["hp_after"]), 16, "default poison potency is 4")
	t.assert_true(bool(tick_def_poison[0]["expired"]))

	# Regen heals potency (default 5), clamps at max HP, and expires.
	var regen_unit: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "regen_unit",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 4,
	}, reg)
	regen_unit.hp = 10
	regen_unit.add_status("regen", 2, 0)
	var regen_tick1: Array[Dictionary] = regen_unit.tick_statuses(reg)
	t.assert_eq(regen_tick1.size(), 1)
	t.assert_eq(String(regen_tick1[0]["id"]), "regen")
	t.assert_eq(int(regen_tick1[0]["hp_before"]), 10)
	t.assert_eq(int(regen_tick1[0]["hp_after"]), 15, "default regen heals 5")
	t.assert_eq(int(regen_tick1[0]["delta"]), 5)
	t.assert_eq(int(regen_tick1[0]["turns_remaining"]), 1)
	t.assert_false(bool(regen_tick1[0]["expired"]))

	var max_hp: int = regen_unit.get_max_hp(reg)
	regen_unit.hp = max_hp - 2
	regen_unit.add_status("regen", 1, 5)
	var regen_tick2: Array[Dictionary] = regen_unit.tick_statuses(reg)
	t.assert_eq(int(regen_tick2[0]["hp_after"]), max_hp, "regen clamps to max HP")
	t.assert_eq(int(regen_tick2[0]["delta"]), 2)
	t.assert_true(bool(regen_tick2[0]["expired"]))
	t.assert_false(regen_unit.has_status("regen"))

	# Multiple statuses tick in stored order.
	var multi_unit: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "multi_unit",
		"character_id": "rowan",
		"faction": "player",
		"x": 1,
		"y": 5,
	}, reg)
	multi_unit.hp = 10
	multi_unit.add_status("poison", 1, 4)
	multi_unit.add_status("regen", 1, 2)
	var multi_res: Array[Dictionary] = multi_unit.tick_statuses(reg)
	t.assert_eq(multi_res.size(), 2)
	t.assert_eq(String(multi_res[0]["id"]), "poison")
	t.assert_eq(String(multi_res[1]["id"]), "regen")
	t.assert_eq(multi_unit.hp, 8, "poison then regen applied sequentially")


func _test_phase_turn_scheduler(t: TestContext) -> void:
	var reg: DataRegistry = _load_base_registry(t)
	var p1: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1,
	}, reg)
	var p2: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "p2", "character_id": "lyra", "faction": "player", "x": 2, "y": 1,
	}, reg)
	var e1: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "e1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5,
	}, reg)
	var e2: UnitInstance = UnitInstance.create_from_spawn({
		"unit_id": "e2", "character_id": "archer_1", "faction": "enemy", "x": 6, "y": 5,
	}, reg)
	var units: Array[UnitInstance] = [p1, p2, e1, e2]

	# Pre-dirty flags to verify initialize resets them
	p1.has_acted = true
	p1.has_moved = true

	var scheduler: PhaseTurnScheduler = PhaseTurnScheduler.new()
	var factions: Array[String] = ["player", "enemy", "ally"]
	scheduler.initialize(units, factions)

	t.assert_eq(scheduler.get_turn_number(), 1)
	t.assert_eq(scheduler.get_current_faction(), "player")
	t.assert_false(p1.has_acted)
	t.assert_false(p1.has_moved)
	t.assert_true(scheduler.can_unit_act(p1))
	t.assert_true(scheduler.can_unit_act(p2))
	t.assert_false(scheduler.can_unit_act(e1), "Enemy cannot act during player phase")

	# Player 1 acts -> player 2 still pending, no phase advance
	p1.has_moved = true
	scheduler.on_unit_acted(p1)
	t.assert_false(scheduler.can_unit_act(p1))
	t.assert_empty(scheduler.advance_if_needed(units))
	t.assert_eq(scheduler.get_current_faction(), "player")

	# Player 2 acts -> auto-advances to enemy phase (turn 1)
	scheduler.on_unit_acted(p2)
	var events1: Array[Dictionary] = scheduler.advance_if_needed(units)
	t.assert_eq(events1.size(), 2)
	t.assert_eq(String(events1[0]["type"]), "phase_ended")
	t.assert_eq(String(events1[0]["faction"]), "player")
	t.assert_eq(int(events1[0]["turn"]), 1)
	t.assert_eq(String(events1[1]["type"]), "phase_started")
	t.assert_eq(String(events1[1]["faction"]), "enemy")
	t.assert_eq(int(events1[1]["turn"]), 1)
	t.assert_eq(scheduler.get_current_faction(), "enemy")
	t.assert_eq(scheduler.get_turn_number(), 1)
	t.assert_true(scheduler.can_unit_act(e1))
	t.assert_false(scheduler.can_unit_act(p1))

	# Serialize state during enemy phase before advancing
	var snap: Dictionary = scheduler.serialize()

	# Force end enemy phase -> skips empty "ally", wraps to "player" turn 2, resets player flags
	var events2: Array[Dictionary] = scheduler.force_end_phase(units)
	t.assert_eq(events2.size(), 2)
	t.assert_eq(String(events2[0]["type"]), "phase_ended")
	t.assert_eq(String(events2[0]["faction"]), "enemy")
	t.assert_eq(int(events2[0]["turn"]), 1)
	t.assert_eq(String(events2[1]["type"]), "phase_started")
	t.assert_eq(String(events2[1]["faction"]), "player")
	t.assert_eq(int(events2[1]["turn"]), 2)
	t.assert_eq(scheduler.get_current_faction(), "player")
	t.assert_eq(scheduler.get_turn_number(), 2)
	t.assert_false(p1.has_acted, "Player units reset on new player phase")
	t.assert_false(p1.has_moved, "Player movement reset on new player phase")
	t.assert_true(scheduler.can_unit_act(p1))

	# Dead unit cannot act and does not block phase auto-advance
	p2.alive = false
	t.assert_false(scheduler.can_unit_act(p2))
	scheduler.on_unit_acted(p1)
	var events3: Array[Dictionary] = scheduler.advance_if_needed(units)
	t.assert_eq(events3.size(), 2, "Only living player acted -> should auto-advance to enemy")
	t.assert_eq(scheduler.get_current_faction(), "enemy")
	t.assert_eq(scheduler.get_turn_number(), 2)

	# Restore earlier snapshot into a fresh scheduler and verify determinism
	var restored: PhaseTurnScheduler = PhaseTurnScheduler.new()
	restored.deserialize(snap)
	t.assert_eq(restored.get_current_faction(), "enemy")
	t.assert_eq(restored.get_turn_number(), 1)

	var replay_events: Array[Dictionary] = restored.force_end_phase(units)
	t.assert_eq(replay_events.size(), 2)
	t.assert_eq(restored.get_current_faction(), "player")
	t.assert_eq(restored.get_turn_number(), 2)
