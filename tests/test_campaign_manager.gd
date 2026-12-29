extends RefCounted
## Headless unit tests for CampaignManager campaign carry-over, plus schema
## checks for ClassDef.assist_skills, ItemDef.price/get_shop_price, and dancer.

const TEST_DIR: String = "user://test_campaign_suite"
const TEST_ROUNDTRIP_PATH: String = "user://test_campaign_suite/nested/deep/campaign.json"
const TEST_CORRUPT_PATH: String = "user://test_campaign_suite/corrupt.json"
const TEST_WRONG_SCHEMA_PATH: String = "user://test_campaign_suite/wrong_schema.json"
const TEST_BAD_ROOT_PATH: String = "user://test_campaign_suite/bad_root.json"
const TEST_MALFORMED_PATH: String = "user://test_campaign_suite/malformed.json"
const TEST_MISSING_PATH: String = "user://test_campaign_suite/missing.json"
const TEST_BONDS_ROUNDTRIP_PATH: String = "user://test_campaign_suite/bonds/campaign_bonds.json"
const TEST_BONDS_LEGACY_PATH: String = "user://test_campaign_suite/bonds/legacy_no_bonds.json"
const TEST_BONDS_MALFORMED_PATH: String = "user://test_campaign_suite/bonds/malformed_bonds.json"


func run_tests(t: TestContext) -> void:
	_cleanup_test_files()
	t.run_case("schema_assist_skills_dancer_and_item_prices", func() -> void:
		_test_schema_assist_skills_dancer_and_item_prices(t)
	)
	t.run_case("defaults_reset_and_defeat_mode_clamp", func() -> void:
		_test_defaults_reset_and_defeat_mode_clamp(t)
	)
	t.run_case("convoy_add_remove_and_uses_resolution", func() -> void:
		_test_convoy_add_remove_and_uses_resolution(t)
	)
	t.run_case("shop_buy_sell_gold_checks", func() -> void:
		_test_shop_buy_sell_gold_checks(t)
	)
	t.run_case("roster_snapshot_casual_vs_permadeath", func() -> void:
		_test_roster_snapshot_casual_vs_permadeath(t)
	)
	t.run_case("map_clear_gold_and_completed_maps", func() -> void:
		_test_map_clear_gold_and_completed_maps(t)
	)
	t.run_case("disk_roundtrip_and_corrupt_resilience", func() -> void:
		_test_disk_roundtrip_and_corrupt_resilience(t)
	)
	t.run_case("ensure_roster_entry_from_registry", func() -> void:
		_test_ensure_roster_entry_from_registry(t)
	)
	t.run_case("convoy_withdraw_to_roster_rules", func() -> void:
		_test_convoy_withdraw_to_roster_rules(t)
	)
	t.run_case("roster_deposit_to_convoy_rules", func() -> void:
		_test_roster_deposit_to_convoy_rules(t)
	)
	t.run_case("equip_roster_bag_item_swap_rules", func() -> void:
		_test_equip_roster_bag_item_swap_rules(t)
	)
	t.run_case("transfers_save_reload_roundtrip", func() -> void:
		_test_transfers_save_reload_roundtrip(t)
	)
	t.run_case("support_bonds_keys_ranks_and_bonuses", func() -> void:
		_test_support_bonds_keys_ranks_and_bonuses(t)
	)
	t.run_case("support_bonds_points_clamp_rankup_and_sorting", func() -> void:
		_test_support_bonds_points_clamp_rankup_and_sorting(t)
	)
	t.run_case("support_bonds_disk_roundtrip_and_legacy", func() -> void:
		_test_support_bonds_disk_roundtrip_and_legacy(t)
	)
	_cleanup_test_files()


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data pack should load without errors")
	return reg


func _test_schema_assist_skills_dancer_and_item_prices(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)

	var vanguard: ClassDef = reg.get_class_def("vanguard")
	t.assert_not_null(vanguard)
	t.assert_eq(vanguard.assist_skills, PackedStringArray(["shove", "rally"]))
	var knight: ClassDef = reg.get_class_def("knight")
	t.assert_not_null(knight)
	t.assert_eq(knight.assist_skills, PackedStringArray(["shove"]))
	var cavalier: ClassDef = reg.get_class_def("cavalier")
	t.assert_not_null(cavalier)
	t.assert_eq(cavalier.assist_skills, PackedStringArray(["reposition"]))
	var brigand: ClassDef = reg.get_class_def("brigand")
	t.assert_not_null(brigand)
	t.assert_eq(brigand.assist_skills, PackedStringArray(["shove"]))
	var cleric: ClassDef = reg.get_class_def("cleric")
	t.assert_not_null(cleric)
	t.assert_eq(cleric.assist_skills, PackedStringArray(["rally"]))
	var archer: ClassDef = reg.get_class_def("archer")
	t.assert_not_null(archer)
	t.assert_true(archer.assist_skills.is_empty(), "Classes without assist_skills default to empty")

	var dancer: ClassDef = reg.get_class_def("dancer")
	t.assert_not_null(dancer, "Dancer class should be defined in base classes.json")
	if dancer != null:
		t.assert_eq(dancer.id, "dancer")
		t.assert_eq(dancer.name, "Dancer")
		t.assert_eq(dancer.movement_type, "infantry")
		t.assert_eq(dancer.weapon_categories, ["sword"])
		t.assert_true(dancer.can_use_weapon("sword"))
		t.assert_false(dancer.can_use_weapon("lance"))
		t.assert_eq(dancer.assist_skills, PackedStringArray(["dance"]))
		t.assert_eq(dancer.sprite_id, "class_dancer")
		t.assert_eq(dancer.mastery_xp, 80)
		t.assert_true(dancer.class_skills.is_empty())
		t.assert_eq(dancer.get_base_stat("hp"), 19)
		t.assert_eq(dancer.get_base_stat("str"), 5)
		t.assert_eq(dancer.get_base_stat("mag"), 6)
		t.assert_eq(dancer.get_base_stat("dex"), 10)
		t.assert_eq(dancer.get_base_stat("spd"), 12)
		t.assert_eq(dancer.get_base_stat("lck"), 12)
		t.assert_eq(dancer.get_base_stat("def"), 4)
		t.assert_eq(dancer.get_base_stat("res"), 7)
		t.assert_eq(dancer.get_base_stat("mov"), 5)
		t.assert_eq(dancer.get_base_stat("con"), 4)

	# Backward compatibility: missing assist_skills yields empty PackedStringArray.
	var legacy_class: ClassDef = ClassDef.from_dict({ "id": "legacy" })
	t.assert_true(legacy_class.assist_skills.is_empty())

	# ItemDef price and deterministic shop price formula.
	var default_item: ItemDef = ItemDef.from_dict({})
	t.assert_eq(default_item.price, 0)
	t.assert_eq(default_item.get_shop_price(), 150, "Empty item floors at 150 gold")

	var sword_def: ItemDef = ItemDef.from_dict({
		"id": "test_sword",
		"item_type": "weapon",
		"weapon_category": "sword",
		"might": 5,
		"max_uses": 30,
	})
	t.assert_eq(sword_def.price, 0)
	t.assert_eq(sword_def.get_shop_price(), 440, "5*40 + 30*8 = 440")

	var staff_def: ItemDef = ItemDef.from_dict({
		"id": "test_staff",
		"item_type": "weapon",
		"category": "staff",
		"might": 10,
		"max_uses": 15,
	})
	t.assert_true(staff_def.is_staff())
	t.assert_eq(staff_def.get_shop_price(), 720, "10*40 + 15*8 + 200 staff = 720")

	var accessory_def: ItemDef = ItemDef.from_dict({
		"id": "test_accessory",
		"item_type": "accessory",
		"might": 2,
		"max_uses": 1,
	})
	t.assert_true(accessory_def.is_accessory())
	t.assert_eq(accessory_def.get_shop_price(), 268, "2*40 + 1*8 + 180 accessory = 268")

	var cheap_def: ItemDef = ItemDef.from_dict({
		"id": "test_cheap",
		"item_type": "consumable",
		"might": 0,
		"max_uses": 2,
	})
	t.assert_eq(cheap_def.get_shop_price(), 150, "Formula floors at 150")

	var priced_def: ItemDef = ItemDef.from_dict({
		"id": "test_priced",
		"item_type": "weapon",
		"weapon_category": "sword",
		"might": 5,
		"max_uses": 30,
		"price": 999,
	})
	t.assert_eq(priced_def.price, 999)
	t.assert_eq(priced_def.get_shop_price(), 999, "Explicit positive price overrides formula")

	var base_sword: ItemDef = reg.get_item_def("iron_sword")
	t.assert_not_null(base_sword)
	if base_sword != null:
		t.assert_eq(base_sword.get_shop_price(), base_sword.might * 40 + base_sword.max_uses * 8)


func _test_defaults_reset_and_defeat_mode_clamp(t: TestContext) -> void:
	t.assert_eq(CampaignManager.DEFAULT_CAMPAIGN_PATH, "user://campaign.json")
	t.assert_eq(CampaignManager.SCHEMA_VERSION, 1)
	t.assert_eq(CampaignManager.DEFAULT_STARTING_GOLD, 1200)

	var campaign: CampaignManager = CampaignManager.new()
	t.assert_false(campaign.enabled)
	t.assert_eq(campaign.defeat_mode, "casual")
	t.assert_eq(campaign.gold, 1200)
	t.assert_empty(campaign.convoy)
	t.assert_empty(campaign.roster)
	t.assert_empty(campaign.completed_maps)

	campaign.set_defeat_mode("PERMADEATH")
	t.assert_eq(campaign.defeat_mode, "permadeath")
	campaign.set_defeat_mode("nightmare")
	t.assert_eq(campaign.defeat_mode, "casual", "Unknown defeat mode clamps to casual")
	campaign.set_defeat_mode(" permadeath ")
	t.assert_eq(campaign.defeat_mode, "permadeath")

	campaign.enabled = true
	campaign.gold = 55
	campaign.convoy.append({ "item_id": "iron_sword", "uses": 4 })
	campaign.roster["rowan"] = { "level": 4, "fallen": true }
	campaign.completed_maps.append("demo_skirmish")

	campaign.reset(true, "permadeath")
	t.assert_true(campaign.enabled)
	t.assert_eq(campaign.defeat_mode, "permadeath")
	t.assert_eq(campaign.gold, 1200)
	t.assert_empty(campaign.convoy)
	t.assert_empty(campaign.roster)
	t.assert_empty(campaign.completed_maps)

	campaign.reset()
	t.assert_false(campaign.enabled)
	t.assert_eq(campaign.defeat_mode, "casual")
	t.assert_eq(campaign.gold, 1200)


func _test_convoy_add_remove_and_uses_resolution(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()

	var sword_def: ItemDef = reg.get_item_def("iron_sword")
	var ring_def: ItemDef = reg.get_item_def("iron_ring")
	t.assert_not_null(sword_def)
	t.assert_not_null(ring_def)
	if sword_def == null or ring_def == null:
		return

	t.assert_true(campaign.add_to_convoy("iron_sword", -1, reg))
	t.assert_eq(campaign.convoy.size(), 1)
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "iron_sword")
	t.assert_eq(int(campaign.convoy[0].get("uses", -99)), sword_def.max_uses)

	# Infinite-use accessory keeps uses -1.
	t.assert_true(campaign.add_to_convoy("iron_ring", -1, reg))
	t.assert_eq(int(campaign.convoy[1].get("uses", -99)), -1)

	# Explicit uses are preserved when non-negative.
	t.assert_true(campaign.add_to_convoy("vulnerary", 2, reg))
	t.assert_eq(int(campaign.convoy[2].get("uses", -99)), 2)

	# Unknown/empty items fail and do not mutate convoy.
	t.assert_false(campaign.add_to_convoy("does_not_exist", -1, reg))
	t.assert_false(campaign.add_to_convoy("   ", -1, reg))
	t.assert_eq(campaign.convoy.size(), 3)

	# Without registry, items are accepted verbatim.
	t.assert_true(campaign.add_to_convoy("custom_relic"))
	t.assert_eq(String(campaign.convoy[3].get("item_id", "")), "custom_relic")
	t.assert_eq(int(campaign.convoy[3].get("uses", 0)), -1)
	t.assert_true(campaign.add_to_convoy("custom_consumable", 5))
	t.assert_eq(int(campaign.convoy[4].get("uses", 0)), 5)

	# Invalid removals return empty.
	t.assert_empty(campaign.remove_from_convoy(-1))
	t.assert_empty(campaign.remove_from_convoy(99))
	t.assert_eq(campaign.convoy.size(), 5)

	var removed: Dictionary = campaign.remove_from_convoy(0)
	t.assert_eq(String(removed.get("item_id", "")), "iron_sword")
	t.assert_eq(int(removed.get("uses", -99)), sword_def.max_uses)
	t.assert_eq(campaign.convoy.size(), 4)
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "iron_ring", "Removal preserves order")

	# Returned entry is a copy and does not alias internal state.
	removed["item_id"] = "mutated"
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "iron_ring")


func _test_shop_buy_sell_gold_checks(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var sword_def: ItemDef = reg.get_item_def("iron_sword")
	var ring_def: ItemDef = reg.get_item_def("iron_ring")
	t.assert_not_null(sword_def)
	t.assert_not_null(ring_def)
	if sword_def == null or ring_def == null:
		return

	var sword_price: int = sword_def.get_shop_price()
	t.assert_gt(float(sword_price), 0.0)
	t.assert_gte(float(CampaignManager.DEFAULT_STARTING_GOLD), float(sword_price))

	var campaign: CampaignManager = CampaignManager.new()

	# Unknown item fails with price 0 and no gold change.
	var unknown_res: Dictionary = campaign.buy_item("missing_item", reg)
	t.assert_false(bool(unknown_res.get("ok", true)))
	t.assert_true(String(unknown_res.get("error", "")) != "", "Unknown item should report an error")
	t.assert_eq(int(unknown_res.get("price", -1)), 0)
	t.assert_eq(campaign.gold, 1200)
	t.assert_empty(campaign.convoy)

	# Successful buy deducts gold and adds a fresh item with max_uses.
	var buy_res: Dictionary = campaign.buy_item("iron_sword", reg)
	t.assert_true(bool(buy_res.get("ok", false)))
	t.assert_eq(String(buy_res.get("error", "x")), "")
	t.assert_eq(int(buy_res.get("price", -1)), sword_price)
	t.assert_eq(campaign.gold, 1200 - sword_price)
	t.assert_eq(campaign.convoy.size(), 1)
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "iron_sword")
	t.assert_eq(int(campaign.convoy[0].get("uses", -99)), sword_def.max_uses)

	# Infinite-use accessory buy.
	var ring_price: int = ring_def.get_shop_price()
	var gold_before_ring: int = campaign.gold
	if gold_before_ring >= ring_price:
		var ring_res: Dictionary = campaign.buy_item("iron_ring", reg)
		t.assert_true(bool(ring_res.get("ok", false)))
		t.assert_eq(int(ring_res.get("price", -1)), ring_price)
		t.assert_eq(campaign.gold, gold_before_ring - ring_price)
		t.assert_eq(int(campaign.convoy[campaign.convoy.size() - 1].get("uses", 0)), -1)

	# Insufficient gold fails cleanly without adding item or deducting gold.
	campaign.reset()
	campaign.gold = sword_price - 1
	var poor_res: Dictionary = campaign.buy_item("iron_sword", reg)
	t.assert_false(bool(poor_res.get("ok", true)))
	t.assert_ne(String(poor_res.get("error", "")), "")
	t.assert_eq(int(poor_res.get("price", -1)), sword_price)
	t.assert_eq(campaign.gold, sword_price - 1)
	t.assert_empty(campaign.convoy)

	# Exact gold succeeds and reaches 0.
	campaign.gold = sword_price
	var exact_res: Dictionary = campaign.buy_item("iron_sword", reg)
	t.assert_true(bool(exact_res.get("ok", false)))
	t.assert_eq(campaign.gold, 0)
	t.assert_eq(campaign.convoy.size(), 1)

	# Sell refunds floor(50% of shop price) and removes the entry.
	var sell_res: Dictionary = campaign.sell_convoy_item(0, reg)
	var expected_refund: int = int(floor(float(sword_price) * 0.5))
	t.assert_true(bool(sell_res.get("ok", false)))
	t.assert_eq(String(sell_res.get("error", "x")), "")
	t.assert_eq(int(sell_res.get("price", -1)), expected_refund)
	t.assert_eq(campaign.gold, expected_refund)
	t.assert_empty(campaign.convoy)

	# Invalid index and unknown convoy item fail without changing gold/convoy.
	var invalid_sell: Dictionary = campaign.sell_convoy_item(0, reg)
	t.assert_false(bool(invalid_sell.get("ok", true)))
	t.assert_true(String(invalid_sell.get("error", "")) != "")
	t.assert_eq(int(invalid_sell.get("price", -1)), 0)
	var gold_snapshot: int = campaign.gold
	t.assert_true(campaign.add_to_convoy("ghost_item", 1, null))
	var ghost_sell: Dictionary = campaign.sell_convoy_item(0, reg)
	t.assert_false(bool(ghost_sell.get("ok", true)))
	t.assert_ne(String(ghost_sell.get("error", "")), "")
	t.assert_eq(campaign.gold, gold_snapshot)
	t.assert_eq(campaign.convoy.size(), 1, "Failed sell must not remove item")
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "ghost_item")


func _test_roster_snapshot_casual_vs_permadeath(t: TestContext) -> void:
	var campaign: CampaignManager = CampaignManager.new()
	var dead_snap: Dictionary = _make_snapshot("rowan", false, 5, 42, "knight")
	var alive_snap: Dictionary = _make_snapshot("rowan", true, 6, 7, "knight")
	var other_snap: Dictionary = _make_snapshot("mira", false, 3, 10, "cleric")

	# Casual mode never marks units as fallen.
	campaign.record_unit_snapshot(dead_snap)
	var casual_entry: Dictionary = campaign.get_roster_entry("rowan")
	t.assert_false(bool(casual_entry.get("fallen", true)))
	t.assert_false(campaign.is_character_fallen("rowan"))
	t.assert_eq(int(casual_entry.get("level", 0)), 5)
	t.assert_eq(int(casual_entry.get("xp", -1)), 42)
	t.assert_eq(String(casual_entry.get("active_class_id", "")), "knight")
	t.assert_eq(int((casual_entry.get("job_xp", {}) as Dictionary).get("knight", 0)), 50)
	t.assert_eq(int((casual_entry.get("job_xp", {}) as Dictionary).get("vanguard", 0)), 100)
	t.assert_true((casual_entry.get("mastered_classes", []) as Array).has("vanguard"))
	t.assert_eq(int((casual_entry.get("level_bonus_stats", {}) as Dictionary).get("hp", 0)), 2)
	var equip: Dictionary = casual_entry.get("equipment", {}) as Dictionary
	var weapon_inst: Dictionary = equip.get("weapon", {}) as Dictionary
	t.assert_eq(String(weapon_inst.get("item_id", "")), "iron_sword")
	t.assert_eq(int(weapon_inst.get("uses", -1)), 12)
	t.assert_true(equip.has("accessory"))
	t.assert_null(equip.get("accessory"))
	var bag: Array = casual_entry.get("bag", []) as Array
	t.assert_eq(bag.size(), 1)
	t.assert_eq(String((bag[0] as Dictionary).get("item_id", "")), "vulnerary")

	# Returned roster entry is a deep copy.
	casual_entry["level"] = 99
	((casual_entry.get("job_xp", {}) as Dictionary))["knight"] = 999
	t.assert_eq(int(campaign.get_roster_entry("rowan").get("level", 0)), 5)
	t.assert_eq(
		int((campaign.get_roster_entry("rowan").get("job_xp", {}) as Dictionary).get("knight", 0)),
		50
	)
	t.assert_empty(campaign.get_roster_entry("unknown"))
	t.assert_false(campaign.is_character_fallen("unknown"))

	# Permadeath marks an alive=false snapshot as fallen and records it.
	campaign.set_defeat_mode("permadeath")
	campaign.record_unit_snapshot(dead_snap)
	t.assert_true(bool(campaign.get_roster_entry("rowan").get("fallen", false)))
	t.assert_true(campaign.is_character_fallen("rowan"))

	# An alive snapshot clears fallen for that character.
	campaign.record_unit_snapshot(alive_snap)
	t.assert_false(bool(campaign.get_roster_entry("rowan").get("fallen", true)))
	t.assert_false(campaign.is_character_fallen("rowan"))
	t.assert_eq(int(campaign.get_roster_entry("rowan").get("level", 0)), 6)
	t.assert_eq(int(campaign.get_roster_entry("rowan").get("xp", -1)), 7)

	# Fallen tracking is per character.
	campaign.record_unit_snapshot(other_snap)
	t.assert_true(campaign.is_character_fallen("mira"))
	t.assert_false(campaign.is_character_fallen("rowan"))

	# Switching back to casual reports nobody fallen without mutating flags.
	campaign.set_defeat_mode("casual")
	t.assert_false(campaign.is_character_fallen("mira"))
	t.assert_true(bool(campaign.get_roster_entry("mira").get("fallen", false)))

	# Empty character_id snapshots are ignored.
	var before_size: int = campaign.roster.size()
	campaign.record_unit_snapshot({ "character_id": "   ", "alive": false })
	t.assert_eq(campaign.roster.size(), before_size)


func _test_map_clear_gold_and_completed_maps(t: TestContext) -> void:
	var campaign: CampaignManager = CampaignManager.new()

	campaign.record_map_clear("demo_skirmish", true, 400)
	t.assert_eq(campaign.gold, 1600)
	t.assert_eq(campaign.completed_maps, ["demo_skirmish"])

	# Re-clearing does not duplicate completed_maps entries.
	campaign.record_map_clear("demo_skirmish", true, 400)
	t.assert_eq(campaign.gold, 2000)
	t.assert_eq(campaign.completed_maps.size(), 1)

	# Defeat grants 25% consolation and does not mark map completed.
	campaign.record_map_clear("ember_vale", false, 400)
	t.assert_eq(campaign.gold, 2100)
	t.assert_eq(campaign.completed_maps.size(), 1)
	t.assert_false(campaign.completed_maps.has("ember_vale"))

	# Custom and negative rewards are handled safely.
	campaign.record_map_clear("frostspire_pass", true, 250)
	t.assert_eq(campaign.gold, 2350)
	t.assert_true(campaign.completed_maps.has("frostspire_pass"))
	campaign.record_map_clear("odd_map", false, -100)
	t.assert_eq(campaign.gold, 2350)
	campaign.record_map_clear("  ", true, 500)
	t.assert_eq(campaign.gold, 2350, "Empty map id should not award gold")
	t.assert_eq(campaign.completed_maps.size(), 2)


func _test_disk_roundtrip_and_corrupt_resilience(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "permadeath")
	campaign.record_map_clear("demo_skirmish", true, 300)
	campaign.gold = 777
	campaign.add_to_convoy("iron_sword", 9, reg)
	campaign.add_to_convoy("iron_ring", -1, reg)
	campaign.record_unit_snapshot(_make_snapshot("rowan", false, 5, 42, "knight"))
	campaign.record_unit_snapshot(_make_snapshot("mira", true, 4, 15, "cleric"))

	# serialize() must return deep copies.
	var snapshot: Dictionary = campaign.serialize()
	t.assert_eq(int(snapshot.get("schema_version", 0)), 1)
	(snapshot.get("convoy", []) as Array).clear()
	(snapshot.get("roster", {}) as Dictionary).clear()
	(snapshot.get("completed_maps", []) as Array).clear()
	t.assert_eq(campaign.convoy.size(), 2, "serialize should deep-copy convoy")
	t.assert_eq(campaign.roster.size(), 2, "serialize should deep-copy roster")
	t.assert_eq(campaign.completed_maps.size(), 1, "serialize should deep-copy completed_maps")

	# Disk save creates nested directories and pretty JSON.
	t.assert_true(campaign.save_to_disk(TEST_ROUNDTRIP_PATH), "save_to_disk should create nested dirs")
	t.assert_true(FileAccess.file_exists(TEST_ROUNDTRIP_PATH), "Saved campaign file should exist")
	var raw_text: String = FileAccess.get_file_as_string(TEST_ROUNDTRIP_PATH)
	t.assert_true(raw_text.contains("\n"), "Campaign JSON should be pretty-printed")
	var parsed: JSON = JSON.new()
	t.assert_eq(parsed.parse(raw_text), OK, "Saved campaign should be valid JSON")
	if parsed.data is Dictionary:
		t.assert_eq(int((parsed.data as Dictionary).get("schema_version", 0)), 1)

	var loaded: CampaignManager = CampaignManager.new()
	t.assert_true(loaded.load_from_disk(TEST_ROUNDTRIP_PATH), "load_from_disk should succeed")
	t.assert_true(loaded.enabled)
	t.assert_eq(loaded.defeat_mode, "permadeath")
	t.assert_eq(loaded.gold, 777)
	t.assert_eq(loaded.completed_maps, ["demo_skirmish"])
	t.assert_eq(loaded.convoy.size(), 2)
	t.assert_eq(String(loaded.convoy[0].get("item_id", "")), "iron_sword")
	t.assert_eq(int(loaded.convoy[0].get("uses", -1)), 9)
	t.assert_eq(int(loaded.convoy[1].get("uses", -99)), -1)

	var rowan_loaded: Dictionary = loaded.get_roster_entry("rowan")
	t.assert_eq(int(rowan_loaded.get("level", 0)), 5)
	t.assert_eq(int(rowan_loaded.get("xp", -1)), 42)
	t.assert_eq(String(rowan_loaded.get("active_class_id", "")), "knight")
	t.assert_eq(int((rowan_loaded.get("job_xp", {}) as Dictionary).get("knight", 0)), 50)
	t.assert_true((rowan_loaded.get("mastered_classes", []) as Array).has("vanguard"))
	t.assert_eq(int((rowan_loaded.get("level_bonus_stats", {}) as Dictionary).get("str", 0)), 1)
	t.assert_true(bool(rowan_loaded.get("fallen", false)))
	t.assert_true(loaded.is_character_fallen("rowan"))
	t.assert_false(loaded.is_character_fallen("mira"))
	t.assert_false(bool(loaded.get_roster_entry("mira").get("fallen", true)))
	var rowan_bag: Array = rowan_loaded.get("bag", []) as Array
	t.assert_eq(rowan_bag.size(), 1)
	t.assert_eq(String((rowan_bag[0] as Dictionary).get("item_id", "")), "vulnerary")
	var rowan_equip: Dictionary = rowan_loaded.get("equipment", {}) as Dictionary
	t.assert_eq(
		int((rowan_equip.get("weapon", {}) as Dictionary).get("uses", -1)),
		12
	)

	# In-memory deserialize roundtrip.
	var restored: CampaignManager = CampaignManager.new()
	restored.deserialize(campaign.serialize())
	t.assert_true(restored.enabled)
	t.assert_eq(restored.defeat_mode, "permadeath")
	t.assert_eq(restored.gold, 777)
	t.assert_eq(restored.convoy.size(), 2)
	t.assert_eq(restored.roster.size(), 2)
	t.assert_true(restored.is_character_fallen("rowan"))

	# Invalid schema deserialize clears state safely.
	restored.deserialize({ "schema_version": 99, "gold": 5000 })
	t.assert_false(restored.enabled)
	t.assert_eq(restored.defeat_mode, "casual")
	t.assert_eq(restored.gold, 1200)
	t.assert_empty(restored.convoy)
	t.assert_empty(restored.roster)
	t.assert_empty(restored.completed_maps)

	# Corrupt file resets to defaults and returns false.
	_write_text(TEST_CORRUPT_PATH, "{not valid json")
	loaded.record_map_clear("some_map", true, 100)
	t.assert_false(loaded.load_from_disk(TEST_CORRUPT_PATH), "Corrupt campaign file should return false")
	t.assert_false(loaded.enabled)
	t.assert_eq(loaded.defeat_mode, "casual")
	t.assert_eq(loaded.gold, 1200)
	t.assert_empty(loaded.convoy)
	t.assert_empty(loaded.roster)
	t.assert_empty(loaded.completed_maps)

	# Missing file resets to defaults and returns false.
	loaded.record_map_clear("some_map", true, 100)
	t.assert_false(loaded.load_from_disk(TEST_MISSING_PATH), "Missing campaign file should return false")
	t.assert_eq(loaded.gold, 1200)
	t.assert_empty(loaded.completed_maps)

	# Wrong schema version returns false and resets.
	_write_json(TEST_WRONG_SCHEMA_PATH, { "schema_version": 42, "gold": 999 })
	loaded.record_map_clear("some_map", true, 100)
	t.assert_false(loaded.load_from_disk(TEST_WRONG_SCHEMA_PATH), "Wrong schema version should return false")
	t.assert_eq(loaded.gold, 1200)
	t.assert_empty(loaded.completed_maps)

	# Non-object JSON root returns false and resets.
	_write_text(TEST_BAD_ROOT_PATH, "[]")
	t.assert_false(loaded.load_from_disk(TEST_BAD_ROOT_PATH), "Non-object root should return false")
	t.assert_eq(loaded.gold, 1200)

	# Malformed fields are sanitized without crashing.
	_write_json(TEST_MALFORMED_PATH, {
		"schema_version": 1,
		"enabled": "true",
		"defeat_mode": "PERMADEATH",
		"gold": -50,
		"convoy": [
			"not an object",
			{ "item_id": "" },
			{ "item_id": "iron_sword", "uses": "12" },
			{ "item_id": "odd_item", "uses": -99 },
		],
		"roster": {
			"": { "level": 3 },
			"broken_entry": "nope",
			"rowan": {
				"level": -4.0,
				"xp": -9.0,
				"active_class_id": 123,
				"job_xp": { "knight": "45", "bad": "x" },
				"mastered_classes": ["vanguard", "", 7],
				"level_bonus_stats": { "hp": 2.0 },
				"equipment": "bad",
				"bag": "bad",
				"fallen": 1,
			},
		},
		"completed_maps": ["a", "a", "", 7, "b"],
	})
	var loaded_malformed: CampaignManager = CampaignManager.new()
	t.assert_true(loaded_malformed.load_from_disk(TEST_MALFORMED_PATH), "Malformed fields should be sanitized and loaded")
	t.assert_true(loaded_malformed.enabled)
	t.assert_eq(loaded_malformed.defeat_mode, "permadeath")
	t.assert_eq(loaded_malformed.gold, 0)
	t.assert_eq(loaded_malformed.convoy.size(), 2)
	t.assert_eq(int(loaded_malformed.convoy[0].get("uses", -99)), 12)
	t.assert_eq(int(loaded_malformed.convoy[1].get("uses", -99)), -1)
	t.assert_eq(loaded_malformed.roster.size(), 1, "Invalid roster entries should be skipped")
	var weird_rowan: Dictionary = loaded_malformed.get_roster_entry("rowan")
	t.assert_eq(int(weird_rowan.get("level", 0)), 1)
	t.assert_eq(int(weird_rowan.get("xp", -1)), 0)
	t.assert_eq(String(weird_rowan.get("active_class_id", "")), "")
	t.assert_eq(int((weird_rowan.get("job_xp", {}) as Dictionary).get("knight", 0)), 45)
	t.assert_eq(int((weird_rowan.get("job_xp", {}) as Dictionary).get("bad", 0)), 0)
	t.assert_eq(int((weird_rowan.get("level_bonus_stats", {}) as Dictionary).get("hp", 0)), 2)
	t.assert_true(weird_rowan.get("equipment", null) is Dictionary)
	t.assert_true(weird_rowan.get("bag", null) is Array)
	t.assert_true(bool(weird_rowan.get("fallen", false)))
	t.assert_eq(loaded_malformed.completed_maps, ["a", "b"])

	# Empty paths fail safely.
	t.assert_false(campaign.save_to_disk("   "), "Empty save path should fail")
	t.assert_false(campaign.load_from_disk(""), "Empty load path should fail")


func _test_ensure_roster_entry_from_registry(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()

	t.assert_empty(campaign.ensure_roster_entry("", reg), "Empty character id should return {}")
	t.assert_empty(campaign.ensure_roster_entry("rowan", null), "Null registry should return {}")
	t.assert_empty(campaign.ensure_roster_entry("nobody", reg), "Unknown character should return {}")
	t.assert_false(campaign.roster.has("rowan"), "Failed ensure calls must not create roster entries")

	var entry: Dictionary = campaign.ensure_roster_entry(" rowan ", reg)
	t.assert_true(campaign.roster.has("rowan"), "ensure_roster_entry should seed roster from CharacterDef")
	t.assert_eq(int(entry.get("level", 0)), 1)
	t.assert_eq(int(entry.get("xp", -1)), 0)
	t.assert_eq(String(entry.get("active_class_id", "")), "vanguard")
	t.assert_true((entry.get("job_xp", {}) as Dictionary).is_empty())
	t.assert_true((entry.get("mastered_classes", []) as Array).is_empty())
	t.assert_true((entry.get("level_bonus_stats", {}) as Dictionary).is_empty())
	t.assert_false(bool(entry.get("fallen", true)))

	var equipment: Dictionary = entry.get("equipment", {}) as Dictionary
	var weapon_inst: Dictionary = equipment.get("weapon", {}) as Dictionary
	var accessory_inst: Dictionary = equipment.get("accessory", {}) as Dictionary
	t.assert_eq(String(weapon_inst.get("item_id", "")), "iron_sword")
	t.assert_eq(int(weapon_inst.get("uses", -99)), 30)
	t.assert_eq(String(accessory_inst.get("item_id", "")), "iron_ring")
	t.assert_eq(int(accessory_inst.get("uses", 0)), -1)

	var bag: Array = entry.get("bag", []) as Array
	t.assert_eq(bag.size(), 2)
	t.assert_eq(String((bag[0] as Dictionary).get("item_id", "")), "steel_sword")
	t.assert_eq(int((bag[0] as Dictionary).get("uses", -99)), 25)
	t.assert_eq(String((bag[1] as Dictionary).get("item_id", "")), "vulnerary")
	t.assert_eq(int((bag[1] as Dictionary).get("uses", -99)), 3)

	# Returned entry is a deep copy.
	entry["level"] = 99
	weapon_inst["uses"] = 1
	(bag[0] as Dictionary)["uses"] = 1
	var stored: Dictionary = campaign.get_roster_entry("rowan")
	t.assert_eq(int(stored.get("level", 0)), 1)
	t.assert_eq(
		int((stored.get("equipment", {}) as Dictionary).get("weapon", {}).get("uses", -1)),
		30
	)
	t.assert_eq(
		int((stored.get("bag", []) as Array)[0].get("uses", -1)),
		25
	)

	# Existing entries are returned without being reset.
	var raw_entry: Dictionary = campaign.roster["rowan"] as Dictionary
	raw_entry["level"] = 5
	campaign.roster["rowan"] = raw_entry
	var again: Dictionary = campaign.ensure_roster_entry("rowan", reg)
	t.assert_eq(int(again.get("level", 0)), 5, "Existing roster entry should be preserved")


func _test_convoy_withdraw_to_roster_rules(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()

	var invalid_empty: Dictionary = campaign.withdraw_from_convoy("rowan", 0, reg)
	t.assert_false(bool(invalid_empty.get("ok", true)))
	t.assert_eq(String(invalid_empty.get("error", "")), "invalid_index")
	t.assert_eq(String(invalid_empty.get("item_id", "x")), "")

	t.assert_true(campaign.add_to_convoy("steel_sword", -1, reg))
	var invalid_high: Dictionary = campaign.withdraw_from_convoy("rowan", 1, reg)
	t.assert_false(bool(invalid_high.get("ok", true)))
	t.assert_eq(String(invalid_high.get("error", "")), "invalid_index")
	t.assert_eq(campaign.convoy.size(), 1, "Invalid index must not change convoy")

	var ok_res: Dictionary = campaign.withdraw_from_convoy("rowan", 0, reg)
	t.assert_true(bool(ok_res.get("ok", false)))
	t.assert_eq(String(ok_res.get("error", "x")), "")
	t.assert_eq(String(ok_res.get("item_id", "")), "steel_sword")
	t.assert_empty(campaign.convoy, "Withdrawn item should be removed from convoy")
	var entry: Dictionary = campaign.get_roster_entry("rowan")
	var bag: Array = entry.get("bag", []) as Array
	t.assert_eq(bag.size(), 3, "Withdraw should seed Rowan and append to bag")
	t.assert_eq(String((bag[2] as Dictionary).get("item_id", "")), "steel_sword")
	t.assert_eq(int((bag[2] as Dictionary).get("uses", -99)), 25)

	t.assert_true(campaign.add_to_convoy("vulnerary", 3, reg))
	var unknown_res: Dictionary = campaign.withdraw_from_convoy("ghost", 0, reg)
	t.assert_false(bool(unknown_res.get("ok", true)))
	t.assert_eq(String(unknown_res.get("error", "")), "unknown_character")
	t.assert_eq(String(unknown_res.get("item_id", "x")), "")
	t.assert_eq(campaign.convoy.size(), 1, "Unknown character must not remove convoy item")

	var empty_char_res: Dictionary = campaign.withdraw_from_convoy("   ", 0, reg)
	t.assert_false(bool(empty_char_res.get("ok", true)))
	t.assert_eq(String(empty_char_res.get("error", "")), "unknown_character")

	# Fallen characters cannot withdraw under permadeath.
	campaign.reset(true, "permadeath")
	campaign.ensure_roster_entry("rowan", reg)
	var rw: Dictionary = campaign.roster["rowan"] as Dictionary
	rw["fallen"] = true
	campaign.roster["rowan"] = rw
	t.assert_true(campaign.add_to_convoy("torch", -1, reg))
	var fallen_res: Dictionary = campaign.withdraw_from_convoy("rowan", 0, reg)
	t.assert_false(bool(fallen_res.get("ok", true)))
	t.assert_eq(String(fallen_res.get("error", "")), "character_fallen")
	t.assert_eq(campaign.convoy.size(), 1)

	# Full bag blocks withdrawal without mutating convoy.
	campaign.reset(false, "casual")
	campaign.ensure_roster_entry("rowan", reg)
	var full_entry: Dictionary = campaign.roster["rowan"] as Dictionary
	var full_bag: Array = full_entry.get("bag", []) as Array
	while full_bag.size() < 6:
		full_bag.append({ "item_id": "vulnerary", "uses": 3 })
	full_entry["bag"] = full_bag
	campaign.roster["rowan"] = full_entry
	t.assert_true(campaign.add_to_convoy("torch", -1, reg))
	var full_res: Dictionary = campaign.withdraw_from_convoy("rowan", 0, reg)
	t.assert_false(bool(full_res.get("ok", true)))
	t.assert_eq(String(full_res.get("error", "")), "bag_full")
	t.assert_eq(String(full_res.get("item_id", "x")), "")
	t.assert_eq(campaign.convoy.size(), 1)
	t.assert_eq((campaign.get_roster_entry("rowan").get("bag", []) as Array).size(), 6)


func _test_roster_deposit_to_convoy_rules(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()

	var no_reg_missing: Dictionary = campaign.deposit_to_convoy("rowan", 0, null)
	t.assert_false(bool(no_reg_missing.get("ok", true)))
	t.assert_eq(String(no_reg_missing.get("error", "")), "unknown_character")

	var invalid_idx: Dictionary = campaign.deposit_to_convoy("rowan", 99, reg)
	t.assert_false(bool(invalid_idx.get("ok", true)))
	t.assert_eq(String(invalid_idx.get("error", "")), "invalid_bag_index")
	t.assert_eq(String(invalid_idx.get("item_id", "x")), "")

	var unknown_res: Dictionary = campaign.deposit_to_convoy("ghost", 0, reg)
	t.assert_false(bool(unknown_res.get("ok", true)))
	t.assert_eq(String(unknown_res.get("error", "")), "unknown_character")

	var ok_res: Dictionary = campaign.deposit_to_convoy("rowan", 0, reg)
	t.assert_true(bool(ok_res.get("ok", false)))
	t.assert_eq(String(ok_res.get("error", "x")), "")
	t.assert_eq(String(ok_res.get("item_id", "")), "steel_sword")
	t.assert_eq(campaign.convoy.size(), 1)
	t.assert_eq(String(campaign.convoy[0].get("item_id", "")), "steel_sword")
	t.assert_eq(int(campaign.convoy[0].get("uses", -99)), 25)
	var entry: Dictionary = campaign.get_roster_entry("rowan")
	var bag: Array = entry.get("bag", []) as Array
	t.assert_eq(bag.size(), 1)
	t.assert_eq(String((bag[0] as Dictionary).get("item_id", "")), "vulnerary")

	var neg_idx: Dictionary = campaign.deposit_to_convoy("rowan", -1, reg)
	t.assert_false(bool(neg_idx.get("ok", true)))
	t.assert_eq(String(neg_idx.get("error", "")), "invalid_bag_index")
	t.assert_eq(campaign.convoy.size(), 1)

	# Existing roster entry works with registry == null.
	var no_reg_existing: Dictionary = campaign.deposit_to_convoy("rowan", 0, null)
	t.assert_true(bool(no_reg_existing.get("ok", false)))
	t.assert_eq(String(no_reg_existing.get("item_id", "")), "vulnerary")
	t.assert_eq(campaign.convoy.size(), 2)

	# Fallen characters cannot deposit under permadeath.
	campaign.reset(true, "permadeath")
	campaign.ensure_roster_entry("rowan", reg)
	var rw: Dictionary = campaign.roster["rowan"] as Dictionary
	rw["fallen"] = true
	campaign.roster["rowan"] = rw
	var fallen_res: Dictionary = campaign.deposit_to_convoy("rowan", 0, reg)
	t.assert_false(bool(fallen_res.get("ok", true)))
	t.assert_eq(String(fallen_res.get("error", "")), "character_fallen")
	t.assert_empty(campaign.convoy)


func _test_equip_roster_bag_item_swap_rules(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()

	var unknown_char: Dictionary = campaign.equip_roster_bag_item("ghost", 0, reg)
	t.assert_false(bool(unknown_char.get("ok", true)))
	t.assert_eq(String(unknown_char.get("error", "")), "unknown_character")

	var invalid_idx: Dictionary = campaign.equip_roster_bag_item("rowan", 99, reg)
	t.assert_false(bool(invalid_idx.get("ok", true)))
	t.assert_eq(String(invalid_idx.get("error", "")), "invalid_bag_index")
	t.assert_eq(String(invalid_idx.get("slot_id", "x")), "")

	# Weapon swap: steel_sword moves from bag to weapon slot; iron_sword returns to bag.
	var weapon_res: Dictionary = campaign.equip_roster_bag_item("rowan", 0, reg)
	t.assert_true(bool(weapon_res.get("ok", false)))
	t.assert_eq(String(weapon_res.get("error", "x")), "")
	t.assert_eq(String(weapon_res.get("slot_id", "")), "weapon")
	var entry: Dictionary = campaign.get_roster_entry("rowan")
	var equipment: Dictionary = entry.get("equipment", {}) as Dictionary
	var weapon_inst: Dictionary = equipment.get("weapon", {}) as Dictionary
	t.assert_eq(String(weapon_inst.get("item_id", "")), "steel_sword")
	t.assert_eq(int(weapon_inst.get("uses", -99)), 25)
	t.assert_eq(
		String((equipment.get("accessory", {}) as Dictionary).get("item_id", "")),
		"iron_ring",
		"Weapon swap must leave accessory slot untouched"
	)
	var bag: Array = entry.get("bag", []) as Array
	t.assert_eq(bag.size(), 2)
	t.assert_eq(String((bag[0] as Dictionary).get("item_id", "")), "vulnerary")
	t.assert_eq(String((bag[1] as Dictionary).get("item_id", "")), "iron_sword")
	t.assert_eq(int((bag[1] as Dictionary).get("uses", -99)), 30)

	# Consumables cannot be equipped.
	var consumable_res: Dictionary = campaign.equip_roster_bag_item("rowan", 0, reg)
	t.assert_false(bool(consumable_res.get("ok", true)))
	t.assert_eq(String(consumable_res.get("error", "")), "not_equippable")
	t.assert_eq(String(consumable_res.get("slot_id", "x")), "")

	# Incompatible weapon for vanguard is rejected without changing inventory.
	var rw: Dictionary = campaign.roster["rowan"] as Dictionary
	var rw_bag: Array = rw.get("bag", []) as Array
	rw_bag.append({ "item_id": "iron_bow", "uses": 30 })
	rw["bag"] = rw_bag
	campaign.roster["rowan"] = rw
	var bow_index: int = (campaign.get_roster_entry("rowan").get("bag", []) as Array).size() - 1
	var bow_res: Dictionary = campaign.equip_roster_bag_item("rowan", bow_index, reg)
	t.assert_false(bool(bow_res.get("ok", true)))
	t.assert_eq(String(bow_res.get("error", "")), "incompatible_weapon")
	var after_bow: Dictionary = campaign.get_roster_entry("rowan")
	t.assert_eq(
		String((after_bow.get("equipment", {}) as Dictionary).get("weapon", {}).get("item_id", "")),
		"steel_sword",
		"Rejected weapon must leave equipped weapon unchanged"
	)
	t.assert_eq((after_bow.get("bag", []) as Array).size(), 3)

	# Accessory swap: speed_charm equips and iron_ring returns to bag.
	var rw_acc: Dictionary = campaign.roster["rowan"] as Dictionary
	var acc_bag: Array = rw_acc.get("bag", []) as Array
	acc_bag.append({ "item_id": "speed_charm", "uses": -1 })
	rw_acc["bag"] = acc_bag
	campaign.roster["rowan"] = rw_acc
	var acc_index: int = (campaign.get_roster_entry("rowan").get("bag", []) as Array).size() - 1
	var acc_res: Dictionary = campaign.equip_roster_bag_item("rowan", acc_index, reg)
	t.assert_true(bool(acc_res.get("ok", false)))
	t.assert_eq(String(acc_res.get("error", "x")), "")
	t.assert_eq(String(acc_res.get("slot_id", "")), "accessory")
	var after_acc: Dictionary = campaign.get_roster_entry("rowan")
	var acc_equip: Dictionary = after_acc.get("equipment", {}) as Dictionary
	var new_acc: Dictionary = acc_equip.get("accessory", {}) as Dictionary
	t.assert_eq(String(new_acc.get("item_id", "")), "speed_charm")
	t.assert_eq(int(new_acc.get("uses", 0)), -1)
	t.assert_eq(
		String((acc_equip.get("weapon", {}) as Dictionary).get("item_id", "")),
		"steel_sword",
		"Accessory swap must leave weapon slot untouched"
	)
	var after_acc_bag: Array = after_acc.get("bag", []) as Array
	t.assert_eq(after_acc_bag.size(), 4, "Accessory swap should exchange one bag item for the old accessory")
	var last_item: Dictionary = after_acc_bag[after_acc_bag.size() - 1] as Dictionary
	t.assert_eq(String(last_item.get("item_id", "")), "iron_ring")
	t.assert_eq(int(last_item.get("uses", 0)), -1)

	# Unknown item entry is rejected.
	var rw_unknown: Dictionary = campaign.roster["rowan"] as Dictionary
	var unknown_bag: Array = rw_unknown.get("bag", []) as Array
	unknown_bag.append({ "item_id": "mystery_relic", "uses": 1 })
	rw_unknown["bag"] = unknown_bag
	campaign.roster["rowan"] = rw_unknown
	var unknown_index: int = (campaign.get_roster_entry("rowan").get("bag", []) as Array).size() - 1
	var unknown_item_res: Dictionary = campaign.equip_roster_bag_item("rowan", unknown_index, reg)
	t.assert_false(bool(unknown_item_res.get("ok", true)))
	t.assert_eq(String(unknown_item_res.get("error", "")), "unknown_item")

	# Fallen characters cannot equip under permadeath.
	campaign.set_defeat_mode("permadeath")
	var fallen_rw: Dictionary = campaign.roster["rowan"] as Dictionary
	fallen_rw["fallen"] = true
	campaign.roster["rowan"] = fallen_rw
	var fallen_res: Dictionary = campaign.equip_roster_bag_item("rowan", 0, reg)
	t.assert_false(bool(fallen_res.get("ok", true)))
	t.assert_eq(String(fallen_res.get("error", "")), "character_fallen")
	t.assert_eq(String(fallen_res.get("slot_id", "x")), "")


func _test_transfers_save_reload_roundtrip(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.gold = 777

	t.assert_true(campaign.add_to_convoy("torch", -1, reg))
	var withdraw_res: Dictionary = campaign.withdraw_from_convoy("rowan", 0, reg)
	t.assert_true(bool(withdraw_res.get("ok", false)))
	t.assert_eq(String(withdraw_res.get("item_id", "")), "torch")

	t.assert_true(campaign.add_to_convoy("antidote", -1, reg))
	var equip_res: Dictionary = campaign.equip_roster_bag_item("rowan", 0, reg)
	t.assert_true(bool(equip_res.get("ok", false)))
	t.assert_eq(String(equip_res.get("slot_id", "")), "weapon")

	var deposit_res: Dictionary = campaign.deposit_to_convoy("rowan", 0, reg)
	t.assert_true(bool(deposit_res.get("ok", false)))
	t.assert_eq(String(deposit_res.get("item_id", "")), "vulnerary")

	var path: String = TEST_DIR + "/transfers/campaign.json"
	t.assert_true(campaign.save_to_disk(path), "Campaign with transfers should save to disk")

	var loaded: CampaignManager = CampaignManager.new()
	t.assert_true(loaded.load_from_disk(path), "Campaign with transfers should load from disk")
	t.assert_true(loaded.enabled)
	t.assert_eq(loaded.defeat_mode, "casual")
	t.assert_eq(loaded.gold, 777)
	t.assert_eq(loaded.convoy.size(), 2)
	t.assert_eq(String(loaded.convoy[0].get("item_id", "")), "antidote")
	t.assert_eq(int(loaded.convoy[0].get("uses", -99)), 3)
	t.assert_eq(String(loaded.convoy[1].get("item_id", "")), "vulnerary")
	t.assert_eq(int(loaded.convoy[1].get("uses", -99)), 3)

	var rowan: Dictionary = loaded.get_roster_entry("rowan")
	t.assert_false(rowan.is_empty())
	t.assert_eq(int(rowan.get("level", 0)), 1)
	t.assert_eq(String(rowan.get("active_class_id", "")), "vanguard")
	var equipment: Dictionary = rowan.get("equipment", {}) as Dictionary
	t.assert_eq(
		String((equipment.get("weapon", {}) as Dictionary).get("item_id", "")),
		"steel_sword"
	)
	t.assert_eq(
		int((equipment.get("weapon", {}) as Dictionary).get("uses", -99)),
		25
	)
	t.assert_eq(
		String((equipment.get("accessory", {}) as Dictionary).get("item_id", "")),
		"iron_ring"
	)
	t.assert_eq(
		int((equipment.get("accessory", {}) as Dictionary).get("uses", 0)),
		-1
	)
	var bag: Array = rowan.get("bag", []) as Array
	t.assert_eq(bag.size(), 2)
	t.assert_eq(String((bag[0] as Dictionary).get("item_id", "")), "torch")
	t.assert_eq(int((bag[0] as Dictionary).get("uses", -99)), 3)
	t.assert_eq(String((bag[1] as Dictionary).get("item_id", "")), "iron_sword")
	t.assert_eq(int((bag[1] as Dictionary).get("uses", -99)), 30)

	# In-memory serialize/deserialize preserves the same transfers.
	var restored: CampaignManager = CampaignManager.new()
	restored.deserialize(campaign.serialize())
	var restored_rowan: Dictionary = restored.get_roster_entry("rowan")
	t.assert_eq(
		String(
			(restored_rowan.get("equipment", {}) as Dictionary)
			.get("weapon", {}).get("item_id", "")
		),
		"steel_sword"
	)
	t.assert_eq(restored.convoy.size(), 2)
	t.assert_eq(
		String((restored_rowan.get("bag", []) as Array)[0].get("item_id", "")),
		"torch"
	)


func _test_support_bonds_keys_ranks_and_bonuses(t: TestContext) -> void:
	t.assert_eq(CampaignManager.make_bond_key("rowan", "lyra"), "lyra|rowan")
	t.assert_eq(CampaignManager.make_bond_key("lyra", "rowan"), "lyra|rowan", "Key order must be canonical")
	t.assert_eq(CampaignManager.make_bond_key("  zed  ", " amy "), "amy|zed", "Key halves should be trimmed")
	t.assert_eq(CampaignManager.make_bond_key("rowan", "rowan"), "", "Identical characters should have no bond key")
	t.assert_eq(CampaignManager.make_bond_key(" rowan ", " rowan "), "", "Identical trimmed characters should have no bond key")
	t.assert_eq(CampaignManager.make_bond_key("", "lyra"), "", "Empty character should have no bond key")
	t.assert_eq(CampaignManager.make_bond_key("rowan", "   "), "", "Whitespace character should have no bond key")

	t.assert_eq(CampaignManager.rank_for_points(-5), "")
	t.assert_eq(CampaignManager.rank_for_points(0), "")
	t.assert_eq(CampaignManager.rank_for_points(19), "")
	t.assert_eq(CampaignManager.rank_for_points(20), "C")
	t.assert_eq(CampaignManager.rank_for_points(49), "C")
	t.assert_eq(CampaignManager.rank_for_points(50), "B")
	t.assert_eq(CampaignManager.rank_for_points(79), "B")
	t.assert_eq(CampaignManager.rank_for_points(80), "A")
	t.assert_eq(CampaignManager.rank_for_points(100), "A")
	t.assert_eq(CampaignManager.rank_for_points(150), "A")

	t.assert_eq(CampaignManager.get_bonuses_for_rank("A"), { "hit": 15, "avoid": 15, "crit": 10 })
	t.assert_eq(CampaignManager.get_bonuses_for_rank("B"), { "hit": 10, "avoid": 10, "crit": 5 })
	t.assert_eq(CampaignManager.get_bonuses_for_rank("C"), { "hit": 5, "avoid": 5, "crit": 0 })
	t.assert_eq(CampaignManager.get_bonuses_for_rank(""), { "hit": 0, "avoid": 0, "crit": 0 })
	t.assert_eq(CampaignManager.get_bonuses_for_rank("S"), { "hit": 0, "avoid": 0, "crit": 0 })


func _test_support_bonds_points_clamp_rankup_and_sorting(t: TestContext) -> void:
	var campaign: CampaignManager = CampaignManager.new()
	t.assert_true(campaign.bonds.is_empty(), "Default bonds should be empty")
	t.assert_eq(campaign.get_bond_points("rowan", "lyra"), 0)
	t.assert_eq(campaign.get_bond_rank("rowan", "lyra"), "")

	var invalid: Dictionary = campaign.add_bond_points("rowan", "rowan", 15)
	t.assert_eq(String(invalid.get("key", "x")), "")
	t.assert_eq(int(invalid.get("old_points", -1)), 0)
	t.assert_eq(int(invalid.get("new_points", -1)), 0)
	t.assert_eq(String(invalid.get("old_rank", "x")), "")
	t.assert_eq(String(invalid.get("new_rank", "x")), "")
	t.assert_false(bool(invalid.get("ranked_up", true)))
	t.assert_true(campaign.bonds.is_empty(), "Invalid bond key must not mutate bonds")

	# First points below C threshold do not rank up.
	var below_c: Dictionary = campaign.add_bond_points("lyra", "rowan", 10)
	t.assert_eq(String(below_c.get("key", "")), "lyra|rowan")
	t.assert_eq(int(below_c.get("old_points", -1)), 0)
	t.assert_eq(int(below_c.get("new_points", -1)), 10)
	t.assert_eq(String(below_c.get("old_rank", "x")), "")
	t.assert_eq(String(below_c.get("new_rank", "x")), "")
	t.assert_false(bool(below_c.get("ranked_up", true)))
	t.assert_eq(campaign.get_bond_points("rowan", "lyra"), 10)
	t.assert_eq(campaign.get_bond_rank("rowan", "lyra"), "")

	# Crossing 20 ranks up to C.
	var to_c: Dictionary = campaign.add_bond_points("rowan", "lyra", 10)
	t.assert_eq(int(to_c.get("old_points", -1)), 10)
	t.assert_eq(int(to_c.get("new_points", -1)), 20)
	t.assert_eq(String(to_c.get("old_rank", "x")), "")
	t.assert_eq(String(to_c.get("new_rank", "")), "C")
	t.assert_true(bool(to_c.get("ranked_up", false)), "Crossing 20 should rank up to C")
	t.assert_eq(campaign.get_bond_rank("lyra", "rowan"), "C")

	# Crossing 50 ranks up to B.
	var to_b: Dictionary = campaign.add_bond_points("lyra", "rowan", 30)
	t.assert_eq(int(to_b.get("new_points", -1)), 50)
	t.assert_eq(String(to_b.get("old_rank", "")), "C")
	t.assert_eq(String(to_b.get("new_rank", "")), "B")
	t.assert_true(bool(to_b.get("ranked_up", false)), "Crossing 50 should rank up to B")

	# Crossing 80 ranks up to A.
	var to_a: Dictionary = campaign.add_bond_points("rowan", "lyra", 30)
	t.assert_eq(int(to_a.get("new_points", -1)), 80)
	t.assert_eq(String(to_a.get("old_rank", "")), "B")
	t.assert_eq(String(to_a.get("new_rank", "")), "A")
	t.assert_true(bool(to_a.get("ranked_up", false)), "Crossing 80 should rank up to A")

	# Clamping at 100 and no rank-up when already A.
	var capped: Dictionary = campaign.add_bond_points("rowan", "lyra", 50)
	t.assert_eq(int(capped.get("old_points", -1)), 80)
	t.assert_eq(int(capped.get("new_points", -1)), 100, "Bonds should clamp at 100")
	t.assert_eq(String(capped.get("new_rank", "")), "A")
	t.assert_false(bool(capped.get("ranked_up", true)))

	# Clamping at 0 erases entry; rank-down does not count as ranked_up.
	var down: Dictionary = campaign.add_bond_points("rowan", "lyra", -60)
	t.assert_eq(int(down.get("old_points", -1)), 100)
	t.assert_eq(int(down.get("new_points", -1)), 40)
	t.assert_eq(String(down.get("old_rank", "")), "A")
	t.assert_eq(String(down.get("new_rank", "")), "C")
	t.assert_false(bool(down.get("ranked_up", true)), "Ranking down must not report ranked_up")
	var erased: Dictionary = campaign.add_bond_points("rowan", "lyra", -999)
	t.assert_eq(int(erased.get("new_points", -1)), 0, "Bonds should clamp at 0")
	t.assert_eq(String(erased.get("old_rank", "")), "C")
	t.assert_eq(String(erased.get("new_rank", "x")), "")
	t.assert_false(bool(erased.get("ranked_up", true)))
	t.assert_false(campaign.bonds.has("lyra|rowan"), "Zero-point bonds should be dropped")
	t.assert_eq(campaign.get_bond_points("rowan", "lyra"), 0)

	# get_character_bonds sorting: points descending, then partner_id ascending.
	campaign.add_bond_points("rowan", "lyra", 30)
	campaign.add_bond_points("rowan", "mira", 80)
	campaign.add_bond_points("rowan", "aldric", 30)
	campaign.add_bond_points("rowan", "maren", 50)
	campaign.add_bond_points("mira", "lyra", 100)
	var rowan_bonds: Array[Dictionary] = campaign.get_character_bonds(" rowan ")
	t.assert_eq(rowan_bonds.size(), 4)
	if rowan_bonds.size() == 4:
		t.assert_eq(String(rowan_bonds[0].get("partner_id", "")), "mira")
		t.assert_eq(int(rowan_bonds[0].get("points", 0)), 80)
		t.assert_eq(String(rowan_bonds[0].get("rank", "")), "A")
		t.assert_eq(String(rowan_bonds[1].get("partner_id", "")), "maren")
		t.assert_eq(int(rowan_bonds[1].get("points", 0)), 50)
		t.assert_eq(String(rowan_bonds[1].get("rank", "")), "B")
		t.assert_eq(String(rowan_bonds[2].get("partner_id", "")), "aldric")
		t.assert_eq(int(rowan_bonds[2].get("points", 0)), 30)
		t.assert_eq(String(rowan_bonds[2].get("rank", "")), "C")
		t.assert_eq(String(rowan_bonds[3].get("partner_id", "")), "lyra")
		t.assert_eq(int(rowan_bonds[3].get("points", 0)), 30)
		t.assert_eq(String(rowan_bonds[3].get("rank", "")), "C")

	var lyra_bonds: Array[Dictionary] = campaign.get_character_bonds("lyra")
	t.assert_eq(lyra_bonds.size(), 2)
	if lyra_bonds.size() == 2:
		t.assert_eq(String(lyra_bonds[0].get("partner_id", "")), "mira")
		t.assert_eq(int(lyra_bonds[0].get("points", 0)), 100)
		t.assert_eq(String(lyra_bonds[1].get("partner_id", "")), "rowan")
		t.assert_eq(int(lyra_bonds[1].get("points", 0)), 30)
	t.assert_empty(campaign.get_character_bonds("unknown"))
	t.assert_empty(campaign.get_character_bonds("   "))

	# serialize includes a deep-copied bonds dictionary.
	var serialized: Dictionary = campaign.serialize()
	t.assert_true(serialized.get("bonds", null) is Dictionary)
	var serialized_bonds: Dictionary = serialized.get("bonds", {}) as Dictionary
	t.assert_eq(int(serialized_bonds.get("mira|rowan", 0)), 80)
	serialized_bonds.clear()
	t.assert_eq(campaign.get_bond_points("rowan", "mira"), 80, "serialize should deep-copy bonds")

	campaign.reset()
	t.assert_true(campaign.bonds.is_empty(), "reset should clear bonds")
	t.assert_eq(campaign.get_bond_points("rowan", "mira"), 0)


func _test_support_bonds_disk_roundtrip_and_legacy(t: TestContext) -> void:
	var campaign: CampaignManager = CampaignManager.new()
	campaign.reset(true, "casual")
	campaign.add_bond_points("rowan", "lyra", 25)
	campaign.add_bond_points("mira", "rowan", 85)
	campaign.add_bond_points("aldric", "rowan", 50)

	t.assert_true(campaign.save_to_disk(TEST_BONDS_ROUNDTRIP_PATH), "Campaign with bonds should save")
	var raw_text: String = FileAccess.get_file_as_string(TEST_BONDS_ROUNDTRIP_PATH)
	var parsed: JSON = JSON.new()
	t.assert_eq(parsed.parse(raw_text), OK)
	if parsed.data is Dictionary:
		var root: Dictionary = parsed.data as Dictionary
		t.assert_true(root.get("bonds", null) is Dictionary, "Saved JSON should contain bonds")

	var loaded: CampaignManager = CampaignManager.new()
	t.assert_true(loaded.load_from_disk(TEST_BONDS_ROUNDTRIP_PATH), "Campaign with bonds should load")
	t.assert_eq(loaded.get_bond_points("lyra", "rowan"), 25)
	t.assert_eq(loaded.get_bond_rank("rowan", "lyra"), "C")
	t.assert_eq(loaded.get_bond_points("rowan", "mira"), 85)
	t.assert_eq(loaded.get_bond_rank("mira", "rowan"), "A")
	t.assert_eq(loaded.get_bond_points("rowan", "aldric"), 50)
	t.assert_eq(loaded.get_bond_rank("aldric", "rowan"), "B")

	# In-memory deserialize roundtrip preserves bonds.
	var roundtrip: CampaignManager = CampaignManager.new()
	roundtrip.deserialize(campaign.serialize())
	t.assert_eq(roundtrip.get_bond_points("rowan", "mira"), 85)
	t.assert_eq(roundtrip.get_character_bonds("rowan").size(), 3)

	# Legacy save without a "bonds" field loads cleanly with empty bonds.
	_write_json(TEST_BONDS_LEGACY_PATH, {
		"schema_version": 1,
		"enabled": true,
		"defeat_mode": "casual",
		"gold": 650,
		"convoy": [{ "item_id": "iron_sword", "uses": 12 }],
		"roster": {},
		"completed_maps": ["demo_skirmish"],
	})
	var legacy: CampaignManager = CampaignManager.new()
	t.assert_true(legacy.load_from_disk(TEST_BONDS_LEGACY_PATH), "Legacy campaign without bonds should load")
	t.assert_eq(legacy.gold, 650)
	t.assert_true(legacy.enabled)
	t.assert_true(legacy.bonds.is_empty(), "Legacy campaign should default bonds to empty")
	t.assert_eq(legacy.get_bond_points("rowan", "lyra"), 0)

	# Malformed bond entries are ignored, clamped, canonicalized, and zeroes dropped.
	_write_json(TEST_BONDS_MALFORMED_PATH, {
		"schema_version": 1,
		"bonds": {
			" rowan | lyra ": 25,
			"mira|rowan": 85,
			"aldric|rowan": 150,
			"maren|rowan": -10,
			"rowan|rowan": 40,
			"|rowan": 30,
			"rowan|": 30,
			"no_separator": 30,
			"a|b|c": 30,
			"string_points|rowan": "35",
			"bad_points|rowan": "oops",
		},
	})
	var malformed: CampaignManager = CampaignManager.new()
	t.assert_true(malformed.load_from_disk(TEST_BONDS_MALFORMED_PATH), "Malformed bonds should load safely")
	t.assert_eq(malformed.get_bond_points("rowan", "lyra"), 25)
	t.assert_eq(malformed.get_bond_points("rowan", "mira"), 85)
	t.assert_eq(malformed.get_bond_points("rowan", "aldric"), 100, "Bond points should clamp to 100")
	t.assert_eq(malformed.get_bond_points("rowan", "maren"), 0, "Zero/negative bond points should be dropped")
	t.assert_eq(malformed.get_bond_points("rowan", "string_points"), 35)
	t.assert_false(malformed.bonds.has("bad_points|rowan"), "Invalid point values should be dropped")
	t.assert_eq(malformed.bonds.size(), 4)
	t.assert_false(malformed.bonds.has("a|b"), "Malformed bond keys should be ignored")

	# Non-dictionary bonds field falls back to empty; non-string keys are ignored.
	var odd_memory: CampaignManager = CampaignManager.new()
	odd_memory.deserialize({
		"schema_version": 1,
		"bonds": {
			42: 50,
			"rowan|lyra": "not-a-number",
		},
	})
	t.assert_true(odd_memory.bonds.is_empty())
	odd_memory.deserialize({ "schema_version": 1, "bonds": ["not", "a", "dictionary"] })
	t.assert_true(odd_memory.bonds.is_empty())


func _make_snapshot(
	character_id: String,
	alive: bool,
	level: int,
	xp: int,
	active_class_id: String
) -> Dictionary:
	return {
		"unit_id": character_id + "_unit",
		"character_id": character_id,
		"alive": alive,
		"level": level,
		"xp": xp,
		"active_class_id": active_class_id,
		"job_xp": { "knight": 50, "vanguard": 100 },
		"mastered_classes": ["vanguard"],
		"level_bonus_stats": { "hp": 2, "str": 1 },
		"equipment": {
			"weapon": { "instance_id": "inst_sword", "item_id": "iron_sword", "uses": 12 },
			"accessory": null,
		},
		"bag": [
			{ "instance_id": "inst_vuln", "item_id": "vulnerary", "uses": 2 },
		],
	}


func _write_json(path: String, data: Variant) -> void:
	_write_text(path, JSON.stringify(data, "  "))


func _write_text(path: String, content: String) -> void:
	var parent_dir: String = path.get_base_dir()
	if parent_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(parent_dir))
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _cleanup_test_files() -> void:
	for path: String in [
		TEST_CORRUPT_PATH,
		TEST_WRONG_SCHEMA_PATH,
		TEST_BAD_ROOT_PATH,
		TEST_MALFORMED_PATH,
		TEST_MISSING_PATH,
		TEST_BONDS_ROUNDTRIP_PATH,
		TEST_BONDS_LEGACY_PATH,
		TEST_BONDS_MALFORMED_PATH,
	]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	_remove_dir_recursive(TEST_DIR)


func _remove_dir_recursive(dir_path: String) -> void:
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full: String = abs_dir + "/" + entry
			if dir.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
