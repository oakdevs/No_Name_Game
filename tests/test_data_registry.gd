extends RefCounted
## Unit tests for DataRegistry, typed schema definitions, base data pack,
## mod overrides, cross-reference validation, and ModExtensionLoader.


func run_tests(t: TestContext) -> void:
	t.run_case("base_pack_loads_cleanly", func() -> void: _test_base_pack_loads_cleanly(t))
	t.run_case("typed_schema_helpers", func() -> void: _test_typed_schema_helpers(t))
	t.run_case("mod_pack_override_and_replace", func() -> void: _test_mod_pack_override_and_replace(t))
	t.run_case("cross_reference_validation_error", func() -> void: _test_cross_reference_validation_error(t))
	t.run_case("mod_extension_loader_opt_in", func() -> void: _test_mod_extension_loader_opt_in(t))
	t.run_case("map_def_optional_schema_fields", func() -> void: _test_map_def_optional_schema_fields(t))
	t.run_case("map_def_fog_of_war_parsing", func() -> void: _test_map_def_fog_of_war_parsing(t))
	t.run_case("character_sprite_ids_unique_across_packs", func() -> void: _test_character_sprite_ids_unique_across_packs(t))
	t.run_case("all_packs_and_frostspire_content_load", func() -> void: _test_all_packs_and_frostspire_content_load(t))
	t.run_case("sight_bonus_and_tactical_base_items", func() -> void: _test_sight_bonus_and_tactical_base_items(t))


func _test_base_pack_loads_cleanly(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base pack should load with 0 errors")

	var manifests: Array[ManifestDef] = reg.get_manifests()
	t.assert_gte(manifests.size(), 1, "At least base manifest should be loaded")
	t.assert_eq(manifests[0].id, "base", "Base pack should load first")

	t.assert_gte(reg.list_ids("terrains").size(), 7, "Expected at least 7 base terrains")
	t.assert_gte(reg.list_ids("classes").size(), 6, "Expected at least 6 base classes")
	t.assert_gte(reg.list_ids("characters").size(), 7, "Expected at least 7 base characters")
	t.assert_gte(reg.list_ids("items").size(), 12, "Expected at least 12 base items")
	t.assert_gte(reg.list_ids("skills").size(), 7, "Expected at least 7 base skills")
	t.assert_gte(reg.list_ids("maps").size(), 1, "Expected at least 1 base map")
	t.assert_not_null(reg.get_map_def("demo_skirmish"), "Base demo_skirmish map should load")
	t.assert_empty(reg.list_ids("unknown_category"), "Unknown category should return empty")


func _test_typed_schema_helpers(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	# RulesetDef helpers
	var ruleset: RulesetDef = reg.get_ruleset()
	t.assert_not_null(ruleset)
	t.assert_eq(ruleset.doubling_speed_threshold, 4)
	t.assert_eq(ruleset.bag_capacity, 6)

	var weapon_rule: Dictionary = ruleset.get_slot_rule("weapon")
	t.assert_false(bool(weapon_rule.get("unequip_ends_turn", true)), "Weapon swap/unequip should be free")
	t.assert_true(bool(weapon_rule.get("auto_replace_on_break", false)), "Weapon should auto-replace on break")

	var acc_rule: Dictionary = ruleset.get_slot_rule("accessory")
	t.assert_true(bool(acc_rule.get("unequip_ends_turn", false)), "Accessory unequip should end turn")

	var adv: Dictionary = ruleset.get_triangle_bonus("sword", "axe")
	t.assert_eq(int(adv["advantage"]), 1)
	t.assert_eq(int(adv["hit"]), 15)
	t.assert_eq(int(adv["might"]), 1)

	var disadv: Dictionary = ruleset.get_triangle_bonus("axe", "sword")
	t.assert_eq(int(disadv["advantage"]), -1)
	t.assert_eq(int(disadv["hit"]), -15)
	t.assert_eq(int(disadv["might"]), -1)

	var neutral: Dictionary = ruleset.get_triangle_bonus("bow", "sword")
	t.assert_eq(int(neutral["advantage"]), 0)
	t.assert_eq(int(neutral["hit"]), 0)
	t.assert_eq(int(neutral["might"]), 0)

	# TerrainDef helpers
	var fort: TerrainDef = reg.get_terrain("fort")
	t.assert_not_null(fort)
	t.assert_eq(fort.heal_pct, 15)
	t.assert_eq(fort.def, 2)
	t.assert_eq(fort.avoid, 20)
	t.assert_eq(fort.get_move_cost("infantry"), 2)
	t.assert_ne(fort.get_color(), Color(0, 0, 0, 0))

	var mountain: TerrainDef = reg.get_terrain("mountain")
	t.assert_not_null(mountain)
	t.assert_eq(mountain.get_move_cost("cavalry"), -1, "Mountain impassable for cavalry")
	t.assert_eq(mountain.get_move_cost("armored"), -1, "Mountain impassable for armored")
	t.assert_eq(mountain.get_move_cost("infantry"), 4, "Mountain passable at cost 4 for infantry")

	var water: TerrainDef = reg.get_terrain("water")
	t.assert_not_null(water)
	t.assert_eq(water.get_move_cost("infantry"), -1)
	t.assert_eq(water.get_move_cost("flier"), 1)

	# ClassDef helpers
	var vanguard: ClassDef = reg.get_class_def("vanguard")
	t.assert_not_null(vanguard)
	t.assert_eq(vanguard.get_base_stat("hp"), 24)
	t.assert_true(vanguard.can_use_weapon("sword"))
	t.assert_true(vanguard.can_use_weapon("lance"))
	t.assert_false(vanguard.can_use_weapon("bow"))

	var skills_0: Array[String] = vanguard.get_unlocked_skills(0)
	t.assert_eq(skills_0.size(), 1)
	t.assert_true(skills_0.has("vanguard_stance"))

	var skills_100: Array[String] = vanguard.get_unlocked_skills(100)
	t.assert_eq(skills_100.size(), 2)
	t.assert_true(skills_100.has("resolve"))

	# CharacterDef helpers
	var rowan: CharacterDef = reg.get_character_def("rowan")
	t.assert_not_null(rowan)
	t.assert_eq(rowan.get_stat_mod("hp"), 2)
	t.assert_eq(rowan.get_stat_mod("str"), 0)
	t.assert_eq(String(rowan.starting_equipment.get("weapon", "")), "iron_sword")
	t.assert_eq(String(rowan.starting_equipment.get("accessory", "")), "iron_ring")

	# ItemDef helpers
	var armorslayer: ItemDef = reg.get_item_def("armorslayer")
	t.assert_not_null(armorslayer)
	t.assert_true(armorslayer.is_weapon())
	t.assert_false(armorslayer.is_accessory())
	t.assert_false(armorslayer.is_infinite_uses())
	t.assert_true(armorslayer.effective_against.has("armored"))

	var ring: ItemDef = reg.get_item_def("iron_ring")
	t.assert_not_null(ring)
	t.assert_true(ring.is_accessory())
	t.assert_true(ring.is_infinite_uses())
	t.assert_eq(ring.get_stat_bonus("def"), 2)
	t.assert_eq(ring.get_stat_bonus("res"), 1)

	var vuln: ItemDef = reg.get_item_def("vulnerary")
	t.assert_not_null(vuln)
	t.assert_true(vuln.is_consumable())
	t.assert_eq(int(vuln.effect.get("amount", 0)), 12)

	# SkillDef & MapDef helpers
	var pack_tactics: SkillDef = reg.get_skill_def("pack_tactics")
	t.assert_not_null(pack_tactics)
	t.assert_eq(pack_tactics.trigger, "on_forecast")
	t.assert_eq(pack_tactics.conditions.size(), 1)
	t.assert_eq(String(pack_tactics.conditions[0].get("type", "")), "adjacent_ally_count_gte")

	var skirmish: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(skirmish)
	t.assert_eq(skirmish.width, 20)
	t.assert_eq(skirmish.height, 16)
	t.assert_eq(skirmish.spawns.size(), 13)
	var tile_map: Dictionary = skirmish.get_tile_map()
	t.assert_true(tile_map.has(Vector2i(9, 2)), "Central fort tile expected at (9, 2)")
	t.assert_eq(String((tile_map[Vector2i(9, 2)] as Dictionary).get("terrain", "")), "fort")


func _test_mod_pack_override_and_replace(t: TestContext) -> void:
	var mod_dir: String = "user://test_mod_override"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir)

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_mod_override",
		"name": "Test Override Pack",
		"version": "0.1.0",
		"load_order": 10,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/skills.json", {
		"swift_strike": {
			"id": "swift_strike",
			"name": "Swift Strike",
			"description": "+2 Attack Speed when initiating.",
			"trigger": "on_attack",
			"conditions": [{ "type": "is_attacker" }],
			"effects": [{ "stat": "attack_speed", "op": "add", "value": 2 }],
		}
	})
	_write_json(mod_dir + "/items.json", {
		"iron_sword": {
			"might": 9,
		},
		"speed_charm": {
			"_replace": true,
			"id": "speed_charm",
			"name": "Lucky Charm",
			"item_type": "accessory",
			"max_uses": -1,
			"stat_bonuses": { "lck": 5 },
			"granted_skills": [],
		},
		"silver_sword": {
			"id": "silver_sword",
			"name": "Silver Sword",
			"item_type": "weapon",
			"weapon_category": "sword",
			"damage_type": "physical",
			"might": 12,
			"hit": 85,
			"crit": 5,
			"weight": 8,
			"min_range": 1,
			"max_range": 1,
			"max_uses": 20,
			"effective_against": [],
			"stat_bonuses": {},
			"granted_skills": ["swift_strike"],
		}
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])
	t.assert_empty(errors, "Mod override pack should load cleanly")

	# Shallow merge check
	var iron_sword: ItemDef = reg.get_item_def("iron_sword")
	t.assert_not_null(iron_sword)
	t.assert_eq(iron_sword.might, 9, "Shallow merge should override might")
	t.assert_eq(iron_sword.hit, 90, "Shallow merge should preserve unpatched hit")
	t.assert_eq(iron_sword.weapon_category, "sword", "Shallow merge should preserve weapon_category")

	# Full replacement check
	var charm: ItemDef = reg.get_item_def("speed_charm")
	t.assert_not_null(charm)
	t.assert_eq(charm.name, "Lucky Charm")
	t.assert_eq(charm.get_stat_bonus("lck"), 5)
	t.assert_eq(charm.get_stat_bonus("spd"), 0, "_replace: true should remove prior stat_bonuses")

	# Added item & skill check
	var silver: ItemDef = reg.get_item_def("silver_sword")
	t.assert_not_null(silver)
	t.assert_eq(silver.might, 12)
	t.assert_true(silver.granted_skills.has("swift_strike"))
	t.assert_not_null(reg.get_skill_def("swift_strike"))

	_remove_dir_recursive(mod_dir)


func _test_cross_reference_validation_error(t: TestContext) -> void:
	var bad_dir: String = "user://test_mod_bad_ref"
	_remove_dir_recursive(bad_dir)
	DirAccess.make_dir_recursive_absolute(bad_dir)

	_write_json(bad_dir + "/manifest.json", {
		"id": "test_mod_bad_ref",
		"name": "Bad Reference Mod",
		"version": "0.1.0",
		"load_order": 20,
		"dependencies": ["base"],
	})
	_write_json(bad_dir + "/characters.json", {
		"broken_hero": {
			"id": "broken_hero",
			"name": "Broken Hero",
			"faction": "player",
			"starting_class_id": "nonexistent_class",
			"stat_mods": {},
			"personal_skills": [],
			"starting_equipment": {},
			"starting_bag": [],
		}
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([bad_dir])
	t.assert_gt(errors.size(), 0, "Broken starting_class_id should yield validation error")

	var found_class_error: bool = false
	for err: String in errors:
		if err.contains("nonexistent_class"):
			found_class_error = true
			break
	t.assert_true(found_class_error, "Error list should mention 'nonexistent_class'")

	_remove_dir_recursive(bad_dir)


func _test_mod_extension_loader_opt_in(t: TestContext) -> void:
	var hook_dir: String = "user://test_mod_hook"
	_remove_dir_recursive(hook_dir)
	DirAccess.make_dir_recursive_absolute(hook_dir)

	var hook_script_path: String = hook_dir + "/dummy_scheduler.gd"
	var f: FileAccess = FileAccess.open(hook_script_path, FileAccess.WRITE)
	f.store_string("extends RefCounted\nfunc ping() -> String:\n\treturn 'pong'\n")
	f.close()

	var manifest: ManifestDef = ManifestDef.from_dict({
		"id": "hook_mod",
		"name": "Hook Mod",
		"pack_dir": hook_dir,
		"script_hooks": {
			"turn_schedulers": {
				"dummy": "dummy_scheduler.gd",
			}
		}
	})
	var manifests: Array[ManifestDef] = [manifest]

	var loader: ModExtensionLoader = ModExtensionLoader.new()
	t.assert_false(loader.is_enabled(), "ModExtensionLoader must default to disabled")

	var denied: Dictionary = loader.load_hook_script(manifests, "turn_schedulers", "dummy")
	t.assert_false(bool(denied["ok"]), "Disabled loader must refuse external script hooks")
	t.assert_null(denied["script"])

	loader.set_enabled(true)
	var allowed: Dictionary = loader.instantiate_hook(manifests, "turn_schedulers", "dummy", "RefCounted")
	t.assert_true(bool(allowed["ok"]), "Enabled loader should instantiate valid RefCounted hook")
	t.assert_not_null(allowed["instance"])
	if allowed["instance"] != null:
		t.assert_eq(allowed["instance"].call("ping"), "pong")

	var missing: Dictionary = loader.load_hook_script(manifests, "turn_schedulers", "missing_hook")
	t.assert_false(bool(missing["ok"]), "Missing hook ID should fail cleanly")

	_remove_dir_recursive(hook_dir)


func _test_map_def_optional_schema_fields(t: TestContext) -> void:
	var parsed: MapDef = MapDef.from_dict({
		"id": "schema_probe",
		"name": "Schema Probe",
		"width": 8,
		"height": 8,
		"default_terrain": "plains",
		"backdrop_id": "custom_backdrop",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{
				"unit_id": "hero_1",
				"character_id": "rowan",
				"faction": "player",
				"x": 1,
				"y": 1,
				"display_name": "Hero",
				"ai_profile": "aggressive",
			}
		],
		"objective": {
			"type": "defeat_boss",
			"boss_id": "boss_1",
			"turns": 4,
			"tile_x": 2,
			"tile_y": 3,
			"label": "Defeat the boss",
		},
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_1",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 5,
						"y": 4,
						"display_name": "Reinforcement",
						"class_id": "brigand",
						"active_class_id": "brigand",
						"sprite_id": "unit_brigand",
						"portrait_id": "portrait_brigand",
						"ai_profile": "guard",
					}
				],
			}
		],
		"intro_cutscene": [
			{ "kind": "narration", "text": "A cold wind rises.", "unknown_key": "ignored" },
			{
				"speaker": "Rowan",
				"portrait_id": "portrait_rowan",
				"side": "right",
				"text": "Hold the line.",
				"sfx": "confirm",
			},
			{
				"kind": "title_card",
				"title": "Chapter One",
				"subtitle": "The Border",
				"side": "sideways",
				"background": "custom_backdrop",
			},
		],
		"outro_victory": [
			{ "kind": "dialogue", "speaker": "Rowan", "text": "Victory." }
		],
		"outro_defeat": [
			{ "kind": "narration", "text": "Defeat." }
		],
	})

	t.assert_eq(parsed.backdrop_id, "custom_backdrop", "Explicit backdrop_id should parse")
	t.assert_eq(String(parsed.objective.get("type", "")), "defeat_boss")
	t.assert_eq(String(parsed.objective.get("boss_id", "")), "boss_1")
	t.assert_eq(int(parsed.objective.get("turns", 0)), 4)
	t.assert_eq(int(parsed.objective.get("tile_x", 0)), 2)
	t.assert_eq(int(parsed.objective.get("tile_y", 0)), 3)
	t.assert_eq(String(parsed.objective.get("label", "")), "Defeat the boss")

	t.assert_eq(parsed.reinforcements.size(), 1)
	var rein: Dictionary = parsed.reinforcements[0]
	t.assert_eq(int(rein.get("turn", 0)), 2)
	t.assert_eq(String(rein.get("phase", "")), "enemy")
	t.assert_eq(String(rein.get("faction", "")), "enemy")
	var rein_spawns: Variant = rein.get("spawns", [])
	t.assert_true(rein_spawns is Array, "Reinforcement spawns should be an array")
	if rein_spawns is Array:
		var rein_spawns_arr: Array = rein_spawns as Array
		t.assert_eq(rein_spawns_arr.size(), 1)
		if rein_spawns_arr.size() == 1:
			var rs: Dictionary = rein_spawns_arr[0] as Dictionary
			t.assert_eq(String(rs.get("unit_id", "")), "rein_1")
			t.assert_eq(String(rs.get("character_id", "")), "brigand_1")
			t.assert_eq(String(rs.get("faction", "")), "enemy")
			t.assert_eq(int(rs.get("x", 0)), 5)
			t.assert_eq(int(rs.get("y", 0)), 4)
			t.assert_eq(String(rs.get("display_name", "")), "Reinforcement")
			t.assert_eq(String(rs.get("class_id", "")), "brigand")
			t.assert_eq(String(rs.get("active_class_id", "")), "brigand")
			t.assert_eq(String(rs.get("sprite_id", "")), "unit_brigand")
			t.assert_eq(String(rs.get("portrait_id", "")), "portrait_brigand")
			t.assert_eq(String(rs.get("ai_profile", "")), "guard")

	# Cutscene normalization: documented keys only, string coercion, safe defaults.
	t.assert_eq(parsed.intro_cutscene.size(), 3)
	var narration: Dictionary = parsed.intro_cutscene[0]
	t.assert_false(narration.has("unknown_key"), "Unknown beat keys must be stripped")
	t.assert_eq(String(narration.get("kind", "")), "narration")
	t.assert_eq(String(narration.get("speaker", "")), "Narrator", "Narration default speaker should be Narrator")
	t.assert_eq(String(narration.get("side", "")), "left")
	for key: String in ["kind", "speaker", "portrait_id", "side", "text", "title", "subtitle", "background", "sfx"]:
		t.assert_true(narration.has(key), "Normalized beat should contain '%s'" % key)
		t.assert_true(narration[key] is String, "Beat field '%s' should be String" % key)

	var dialogue: Dictionary = parsed.intro_cutscene[1]
	t.assert_eq(String(dialogue.get("kind", "")), "dialogue", "Missing kind should default to dialogue")
	t.assert_eq(String(dialogue.get("side", "")), "right", "Right side should be preserved")
	t.assert_eq(String(dialogue.get("speaker", "")), "Rowan")
	t.assert_eq(String(dialogue.get("sfx", "")), "confirm")

	var title_card: Dictionary = parsed.intro_cutscene[2]
	t.assert_eq(String(title_card.get("kind", "")), "title_card")
	t.assert_eq(String(title_card.get("side", "")), "left", "Non-right side should normalize to left")
	t.assert_eq(String(title_card.get("title", "")), "Chapter One")
	t.assert_eq(String(title_card.get("subtitle", "")), "The Border")
	t.assert_eq(String(title_card.get("background", "")), "custom_backdrop")

	t.assert_eq(parsed.outro_victory.size(), 1)
	t.assert_eq(parsed.outro_defeat.size(), 1)
	t.assert_eq(String(parsed.outro_defeat[0].get("speaker", "")), "Narrator")

	# Legacy map defaults preserve behavior.
	var legacy: MapDef = MapDef.from_dict({
		"id": "legacy_map",
		"width": 4,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": [],
	})
	t.assert_eq(legacy.backdrop_id, "legacy_map", "backdrop_id should default to map id")
	t.assert_eq(String(legacy.objective.get("type", "")), "rout")
	t.assert_eq(String(legacy.objective.get("boss_id", "")), "")
	t.assert_eq(int(legacy.objective.get("turns", 0)), 0)
	t.assert_eq(int(legacy.objective.get("tile_x", 0)), -1)
	t.assert_eq(int(legacy.objective.get("tile_y", 0)), -1)
	t.assert_eq(String(legacy.objective.get("label", "")), "")
	t.assert_empty(legacy.reinforcements)
	t.assert_empty(legacy.intro_cutscene)
	t.assert_empty(legacy.outro_victory)
	t.assert_empty(legacy.outro_defeat)


func _test_map_def_fog_of_war_parsing(t: TestContext) -> void:
	var base_raw: Dictionary = {
		"id": "fog_probe",
		"width": 6,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": [],
	}
	var legacy: MapDef = MapDef.from_dict(base_raw)
	t.assert_false(legacy.fog_of_war, "fog_of_war should default to false when omitted")

	var true_raw: Dictionary = base_raw.duplicate(true)
	true_raw["fog_of_war"] = true
	t.assert_true(MapDef.from_dict(true_raw).fog_of_war, "bool true should parse")

	var false_raw: Dictionary = base_raw.duplicate(true)
	false_raw["fog_of_war"] = false
	t.assert_false(MapDef.from_dict(false_raw).fog_of_war, "bool false should parse")

	for raw_true_value: Variant in [1, 1.0, "true", "TRUE", " true "]:
		var raw_dict: Dictionary = base_raw.duplicate(true)
		raw_dict["fog_of_war"] = raw_true_value
		t.assert_true(MapDef.from_dict(raw_dict).fog_of_war, "fog_of_war '%s' should parse true" % str(raw_true_value))

	for raw_false_value: Variant in [0, 0.0, "false", "FALSE", " false "]:
		var raw_dict_f: Dictionary = base_raw.duplicate(true)
		raw_dict_f["fog_of_war"] = raw_false_value
		t.assert_false(MapDef.from_dict(raw_dict_f).fog_of_war, "fog_of_war '%s' should parse false" % str(raw_false_value))

	for invalid_value: Variant in ["not-bool", "", null, [], {}]:
		var invalid_dict: Dictionary = base_raw.duplicate(true)
		invalid_dict["fog_of_war"] = invalid_value
		t.assert_false(MapDef.from_dict(invalid_dict).fog_of_war, "Invalid fog_of_war should fall back to false")

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)
	for map_id: String in [
		"demo_skirmish", "ember_vale", "desert_canyon", "highland_fortress",
		"border_citadel", "frostspire_pass", "glacier_keep",
	]:
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def)
		if map_def != null:
			t.assert_false(map_def.fog_of_war, "Existing legacy map '%s' should default fog_of_war to false" % map_id)


func _test_character_sprite_ids_unique_across_packs(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs should load with 0 errors")

	var seen_sprites: Dictionary = {}
	for char_id: String in reg.list_ids("characters"):
		var char_def: CharacterDef = reg.get_character_def(char_id)
		t.assert_not_null(char_def)
		if char_def == null:
			continue
		var sprite_id: String = char_def.sprite_id.strip_edges()
		t.assert_true(sprite_id != "", "Character '%s' must have a non-empty sprite_id" % char_id)
		if sprite_id == "":
			continue
		if seen_sprites.has(sprite_id):
			t.assert_true(
				false,
				"Duplicate sprite_id '%s' shared by characters '%s' and '%s'" % [
					sprite_id, String(seen_sprites[sprite_id]), char_id
				]
			)
		else:
			seen_sprites[sprite_id] = char_id

	# Primary characters retain their existing shared-art avatars.
	var expected_primaries: Dictionary = {
		"brigand_1": "unit_brigand",
		"citadel_warden": "unit_dwarf_tank",
		"archer_1": "unit_enemy_archer",
		"zogzog": "unit_goblin_shaman",
		"knight_boss": "unit_knight_boss",
		"lyra": "unit_lyra",
		"maren": "unit_maren",
		"aldric": "unit_paladin",
		"rowan": "unit_rowan",
		"rattlebones": "unit_skeleton",
	}
	for primary_id: String in expected_primaries.keys():
		var primary_def: CharacterDef = reg.get_character_def(primary_id)
		t.assert_not_null(primary_def, "Primary character '%s' should exist" % primary_id)
		if primary_def != null:
			t.assert_eq(primary_def.sprite_id, String(expected_primaries[primary_id]),
				"Primary character '%s' should keep its existing sprite" % primary_id)

	# Duplicate characters receive unique unit_<character_id> sprite IDs.
	var expected_new_sprites: Dictionary = {
		"orc_warlord": "unit_orc_warlord",
		"crag": "unit_crag",
		"trial_reaver": "unit_trial_reaver",
		"thrain": "unit_thrain",
		"goblin_raider": "unit_goblin_raider",
		"frost_caster": "unit_frost_caster",
		"trial_commander": "unit_trial_commander",
		"wall_archer": "unit_wall_archer",
		"faye": "unit_faye",
		"wren": "unit_wren",
		"garrison_captain": "unit_garrison_captain",
		"cedric": "unit_cedric",
		"trial_sentinel": "unit_trial_sentinel",
	}
	for new_char_id: String in expected_new_sprites.keys():
		var new_def: CharacterDef = reg.get_character_def(new_char_id)
		t.assert_not_null(new_def, "Character '%s' should exist" % new_char_id)
		if new_def == null:
			continue
		var expected_sprite: String = String(expected_new_sprites[new_char_id])
		t.assert_eq(expected_sprite, "unit_" + new_char_id, "New sprite ID should follow unit_<character_id> convention")
		t.assert_eq(new_def.sprite_id, expected_sprite, "Character '%s' sprite_id mismatch" % new_char_id)

	# Boneguard was also in the unit_skeleton duplicate group and must be unique.
	var boneguard_def: CharacterDef = reg.get_character_def("boneguard")
	var rattlebones_def: CharacterDef = reg.get_character_def("rattlebones")
	t.assert_not_null(boneguard_def)
	if boneguard_def != null and rattlebones_def != null:
		t.assert_ne(boneguard_def.sprite_id, rattlebones_def.sprite_id,
			"Boneguard must not share rattlebones' sprite")


func _test_all_packs_and_frostspire_content_load(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + all mod packs including frostspire_campaign should load with 0 errors")

	var manifest_ids: PackedStringArray = PackedStringArray()
	for m: ManifestDef in reg.get_manifests():
		manifest_ids.append(m.id)
	for expected_pack: String in ["base", "desert_frontier", "fantasy_bestiary", "border_citadel", "frostspire_campaign"]:
		t.assert_true(manifest_ids.has(expected_pack), "Expected manifest '%s'" % expected_pack)

	var map_ids: PackedStringArray = reg.list_ids("maps")
	for expected_map: String in [
		"demo_skirmish", "ember_vale", "desert_canyon",
		"highland_fortress", "border_citadel", "frostspire_pass", "glacier_keep",
	]:
		t.assert_true(map_ids.has(expected_map), "Expected map '%s' in registry" % expected_map)

	# Existing maps carry presentation, objective, and cutscene content.
	var expected_backdrops: Dictionary = {
		"demo_skirmish": "border_crossing",
		"ember_vale": "ember_vale",
		"desert_canyon": "desert_canyon",
		"highland_fortress": "highland_fortress",
		"border_citadel": "border_citadel",
		"frostspire_pass": "frostspire_pass",
		"glacier_keep": "glacier_keep",
	}
	for map_id: String in expected_backdrops.keys():
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def, "Map '%s' should load" % map_id)
		if map_def == null:
			continue
		t.assert_eq(map_def.backdrop_id, String(expected_backdrops[map_id]), "Map '%s' backdrop_id" % map_id)
		t.assert_gte(map_def.intro_cutscene.size(), 2.0, "Map '%s' should have intro cutscene beats" % map_id)
		t.assert_gte(map_def.outro_victory.size(), 2.0, "Map '%s' should have victory outro beats" % map_id)
		t.assert_gte(map_def.outro_defeat.size(), 2.0, "Map '%s' should have defeat outro beats" % map_id)

	var skirmish: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_eq(String(skirmish.objective.get("type", "")), "rout")
	var ember: MapDef = reg.get_map_def("ember_vale")
	t.assert_eq(String(ember.objective.get("type", "")), "defeat_boss")
	t.assert_eq(String(ember.objective.get("boss_id", "")), "enemy_10")
	t.assert_gte(ember.reinforcements.size(), 1.0, "Ember Vale should have turn 3 reinforcements")
	var highland: MapDef = reg.get_map_def("highland_fortress")
	t.assert_eq(String(highland.objective.get("type", "")), "survive_turns")
	t.assert_eq(int(highland.objective.get("turns", 0)), 6)
	var citadel: MapDef = reg.get_map_def("border_citadel")
	t.assert_eq(String(citadel.objective.get("type", "")), "rout")

	# Frostspire terrains, classes, characters, items, and skills.
	var snow: TerrainDef = reg.get_terrain("snow")
	var ice: TerrainDef = reg.get_terrain("ice")
	t.assert_not_null(snow)
	t.assert_not_null(ice)
	if snow != null:
		t.assert_eq(snow.name, "Snowfield")
		t.assert_eq(snow.avoid, 5)
		t.assert_eq(snow.def, 0)
		t.assert_eq(snow.res, 0)
		t.assert_eq(snow.heal_pct, 0)
		t.assert_eq(snow.get_move_cost("infantry"), 2)
		t.assert_eq(snow.get_move_cost("cavalry"), 3)
		t.assert_eq(snow.get_move_cost("armored"), 2)
		t.assert_eq(snow.get_move_cost("flier"), 1)
		t.assert_eq(snow.color, "#dbe9f5")
		t.assert_eq(snow.default_elevation, 0.12)
	if ice != null:
		t.assert_eq(ice.name, "Ice Sheet")
		t.assert_eq(ice.avoid, 0)
		t.assert_eq(ice.def, 0)
		t.assert_eq(ice.res, 2)
		t.assert_eq(ice.heal_pct, 0)
		t.assert_eq(ice.get_move_cost("infantry"), 2)
		t.assert_eq(ice.get_move_cost("cavalry"), 3)
		t.assert_eq(ice.get_move_cost("armored"), 2)
		t.assert_eq(ice.get_move_cost("flier"), 1)
		t.assert_eq(ice.color, "#a9d6ee")
		t.assert_eq(ice.default_elevation, 0.08)

	var warden: ClassDef = reg.get_class_def("frost_warden")
	var monarch: ClassDef = reg.get_class_def("frost_monarch")
	t.assert_not_null(warden)
	t.assert_not_null(monarch)
	if warden != null:
		t.assert_eq(warden.movement_type, "infantry")
		t.assert_true(warden.can_use_weapon("sword"))
		t.assert_true(warden.can_use_weapon("lance"))
		t.assert_false(warden.can_use_weapon("axe"))
		t.assert_gte(warden.class_skills.size(), 1.0)
	if monarch != null:
		t.assert_true(monarch.can_use_weapon("sword"))
		t.assert_gte(monarch.class_skills.size(), 2.0)
		t.assert_gt(float(monarch.get_base_stat("hp")), float(warden.get_base_stat("hp") if warden != null else 0))

	var eira: CharacterDef = reg.get_character_def("eira")
	var ice_king: CharacterDef = reg.get_character_def("ice_king")
	var frost_caster: CharacterDef = reg.get_character_def("frost_caster")
	t.assert_not_null(eira)
	t.assert_not_null(ice_king)
	t.assert_not_null(frost_caster)
	if eira != null:
		t.assert_eq(eira.starting_class_id, "frost_warden")
		t.assert_eq(eira.portrait_id, "portrait_eira")
		t.assert_eq(eira.sprite_id, "unit_eira")
		t.assert_eq(String(eira.starting_equipment.get("weapon", "")), "frost_spear")
		t.assert_eq(String(eira.starting_equipment.get("accessory", "")), "ice_crown")
		t.assert_true(eira.starting_bag.has("vulnerary"))
	if ice_king != null:
		t.assert_eq(ice_king.starting_class_id, "frost_monarch")
		t.assert_eq(ice_king.portrait_id, "portrait_ice_king")
		t.assert_eq(ice_king.sprite_id, "unit_ice_king")
		t.assert_eq(String(ice_king.starting_equipment.get("weapon", "")), "rime_greatsword")
		t.assert_eq(ice_king.ai_profile, "aggressive")
	if frost_caster != null:
		t.assert_eq(frost_caster.sprite_id, "unit_frost_caster")

	var frost_spear: ItemDef = reg.get_item_def("frost_spear")
	var ice_crown: ItemDef = reg.get_item_def("ice_crown")
	var rime_blade: ItemDef = reg.get_item_def("rime_greatsword")
	var frost_tome: ItemDef = reg.get_item_def("frost_tome")
	t.assert_not_null(frost_spear)
	t.assert_not_null(ice_crown)
	t.assert_not_null(rime_blade)
	t.assert_not_null(frost_tome)
	if frost_spear != null:
		t.assert_eq(frost_spear.weapon_category, "lance")
		t.assert_eq(frost_spear.max_uses, 35)
	if ice_crown != null:
		t.assert_true(ice_crown.is_accessory())
		t.assert_eq(ice_crown.get_stat_bonus("def"), 2)
		t.assert_eq(ice_crown.get_stat_bonus("res"), 2)
	if rime_blade != null:
		t.assert_eq(rime_blade.weapon_category, "sword")
		t.assert_true(rime_blade.is_infinite_uses())
	if frost_tome != null:
		t.assert_eq(frost_tome.weapon_category, "tome")

	for skill_id: String in ["frost_oath", "frostbite_edge", "glacier_aegis"]:
		var skill_def: SkillDef = reg.get_skill_def(skill_id)
		t.assert_not_null(skill_def, "Expected frostspire skill '%s'" % skill_id)
		if skill_def != null:
			t.assert_true(DataRegistry.SUPPORTED_SKILL_TRIGGERS.has(skill_def.trigger))
			t.assert_false(skill_def.description.is_empty())

	# Frostspire maps.
	var pass_map: MapDef = reg.get_map_def("frostspire_pass")
	t.assert_not_null(pass_map)
	if pass_map != null:
		t.assert_eq(pass_map.width, 22)
		t.assert_eq(pass_map.height, 18)
		t.assert_eq(pass_map.default_terrain, "snow")
		t.assert_eq(String(pass_map.objective.get("type", "")), "defeat_boss")
		t.assert_eq(String(pass_map.objective.get("boss_id", "")), "ice_king_1")
		var boss_found: bool = false
		var player_count: int = 0
		var enemy_count: int = 0
		for sp: Dictionary in pass_map.spawns:
			if String(sp.get("unit_id", "")) == "ice_king_1":
				boss_found = true
			if String(sp.get("faction", "")) == "player":
				player_count += 1
			if String(sp.get("faction", "")) == "enemy":
				enemy_count += 1
		t.assert_true(boss_found, "frostspire_pass should contain boss ice_king_1")
		t.assert_eq(player_count, 4, "frostspire_pass should have 4 player units (Eira, Rowan, Lyra, Maren)")
		t.assert_true(enemy_count >= 6 and enemy_count <= 10, "frostspire_pass should have 6-10 enemies")
		t.assert_eq(pass_map.reinforcements.size(), 2)
		t.assert_true(pass_map.tiles.size() >= 250 and pass_map.tiles.size() <= 340, "frostspire_pass tile count reasonable")
		t.assert_gte(pass_map.intro_cutscene.size(), 3.0)

	var keep_map: MapDef = reg.get_map_def("glacier_keep")
	t.assert_not_null(keep_map)
	if keep_map != null:
		t.assert_eq(keep_map.width, 24)
		t.assert_eq(keep_map.height, 18)
		t.assert_eq(keep_map.default_terrain, "snow")
		t.assert_eq(String(keep_map.objective.get("type", "")), "seize")
		var seize_x: int = int(keep_map.objective.get("tile_x", -1))
		var seize_y: int = int(keep_map.objective.get("tile_y", -1))
		t.assert_true(seize_x >= 0 and seize_x < keep_map.width and seize_y >= 0 and seize_y < keep_map.height)
		var occupied_seize: bool = false
		for sp: Dictionary in keep_map.spawns:
			if int(sp.get("x", -1)) == seize_x and int(sp.get("y", -1)) == seize_y:
				occupied_seize = true
		t.assert_false(occupied_seize, "glacier_keep seize tile must not be occupied by a spawn")
		var keep_players: int = 0
		for sp2: Dictionary in keep_map.spawns:
			if String(sp2.get("faction", "")) == "player":
				keep_players += 1
		t.assert_eq(keep_players, 5, "glacier_keep should have 5 player units (Eira, Rowan, Lyra, Maren, Sigrun)")
		t.assert_gte(keep_map.reinforcements.size(), 1.0)
		t.assert_true(keep_map.tiles.size() >= 250 and keep_map.tiles.size() <= 340, "glacier_keep tile count reasonable")


func _test_sight_bonus_and_tactical_base_items(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base pack with tactical items and sight bonus should load with 0 errors")

	# ClassDef.sight_bonus on base classes.
	var cavalier: ClassDef = reg.get_class_def("cavalier")
	var archer: ClassDef = reg.get_class_def("archer")
	var vanguard: ClassDef = reg.get_class_def("vanguard")
	t.assert_not_null(cavalier)
	t.assert_not_null(archer)
	t.assert_not_null(vanguard)
	if cavalier != null:
		t.assert_eq(cavalier.sight_bonus, 1, "Cavalier should have +1 sight")
	if archer != null:
		t.assert_eq(archer.sight_bonus, 0, "Archer should default to 0 sight bonus")
	if vanguard != null:
		t.assert_eq(vanguard.sight_bonus, 0, "Vanguard should default to 0 sight bonus")

	# ClassDef.sight_bonus parsing, invalid fallback, and clamping.
	t.assert_eq(ClassDef.from_dict({ "id": "default_vision" }).sight_bonus, 0)
	t.assert_eq(ClassDef.from_dict({ "id": "int_vision", "sight_bonus": 3 }).sight_bonus, 3)
	t.assert_eq(ClassDef.from_dict({ "id": "float_vision", "sight_bonus": 2.0 }).sight_bonus, 2)
	t.assert_eq(ClassDef.from_dict({ "id": "string_vision", "sight_bonus": " 4 " }).sight_bonus, 4)
	t.assert_eq(ClassDef.from_dict({ "id": "negative_string_vision", "sight_bonus": "-1" }).sight_bonus, -1)
	t.assert_eq(ClassDef.from_dict({ "id": "clamp_low", "sight_bonus": -99 }).sight_bonus, -2)
	t.assert_eq(ClassDef.from_dict({ "id": "clamp_high", "sight_bonus": 99 }).sight_bonus, 4)
	t.assert_eq(ClassDef.from_dict({ "id": "clamp_low_string", "sight_bonus": "-99" }).sight_bonus, -2)
	t.assert_eq(ClassDef.from_dict({ "id": "clamp_high_float", "sight_bonus": 7.5 }).sight_bonus, 4)
	t.assert_eq(ClassDef.from_dict({ "id": "invalid_string", "sight_bonus": "far" }).sight_bonus, 0)
	t.assert_eq(ClassDef.from_dict({ "id": "invalid_array", "sight_bonus": [] }).sight_bonus, 0)

	# Torch consumable.
	var torch: ItemDef = reg.get_item_def("torch")
	t.assert_not_null(torch, "torch item should load")
	if torch != null:
		t.assert_eq(torch.id, "torch")
		t.assert_eq(torch.name, "Torch")
		t.assert_eq(torch.item_type, "consumable")
		t.assert_eq(torch.category, "consumable")
		t.assert_true(torch.is_consumable())
		t.assert_eq(torch.weight, 1)
		t.assert_eq(torch.max_uses, 3)
		t.assert_eq(torch.price, 220)
		t.assert_eq(String(torch.effect.get("type", "")), "apply_status")
		var torch_status: Dictionary = torch.effect.get("status", {}) as Dictionary
		t.assert_eq(String(torch_status.get("id", "")), "torch")
		t.assert_eq(int(torch_status.get("turns", 0)), 3)
		t.assert_eq(int(torch_status.get("potency", 0)), 3)

	# Antidote consumable uses cure_status effect.
	var antidote: ItemDef = reg.get_item_def("antidote")
	t.assert_not_null(antidote, "antidote item should load")
	if antidote != null:
		t.assert_eq(antidote.id, "antidote")
		t.assert_eq(antidote.name, "Antidote")
		t.assert_eq(antidote.item_type, "consumable")
		t.assert_eq(antidote.category, "consumable")
		t.assert_true(antidote.is_consumable())
		t.assert_eq(antidote.weight, 1)
		t.assert_eq(antidote.max_uses, 3)
		t.assert_eq(antidote.price, 180)
		t.assert_eq(String(antidote.effect.get("type", "")), "cure_status")
		var cure_statuses: Array = antidote.effect.get("statuses", []) as Array
		t.assert_eq(cure_statuses.size(), 2)
		t.assert_true(cure_statuses.has("poison"))
		t.assert_true(cure_statuses.has("slow"))
		t.assert_true(
			DataRegistry.SUPPORTED_CONSUMABLE_EFFECT_TYPES.has("cure_status"),
			"DataRegistry should accept cure_status consumable effects"
		)

	# Horseslayer anti-cavalry lance.
	var horseslayer: ItemDef = reg.get_item_def("horseslayer")
	t.assert_not_null(horseslayer, "horseslayer item should load")
	if horseslayer != null:
		t.assert_eq(horseslayer.id, "horseslayer")
		t.assert_eq(horseslayer.name, "Horseslayer")
		t.assert_eq(horseslayer.item_type, "weapon")
		t.assert_true(horseslayer.is_weapon())
		t.assert_eq(horseslayer.weapon_category, "lance")
		t.assert_eq(horseslayer.damage_type, "physical")
		t.assert_eq(horseslayer.might, 7)
		t.assert_eq(horseslayer.hit, 75)
		t.assert_eq(horseslayer.crit, 0)
		t.assert_eq(horseslayer.weight, 10)
		t.assert_eq(horseslayer.min_range, 1)
		t.assert_eq(horseslayer.max_range, 1)
		t.assert_eq(horseslayer.max_uses, 18)
		t.assert_eq(horseslayer.price, 580)
		t.assert_eq(horseslayer.effective_against, ["cavalry"])
		t.assert_true(horseslayer.stat_bonuses.is_empty())
		t.assert_true(horseslayer.granted_skills.is_empty())

	# Venom Blade poison-inflicting sword.
	var venom_blade: ItemDef = reg.get_item_def("venom_blade")
	t.assert_not_null(venom_blade, "venom_blade item should load")
	if venom_blade != null:
		t.assert_eq(venom_blade.id, "venom_blade")
		t.assert_eq(venom_blade.name, "Venom Blade")
		t.assert_eq(venom_blade.item_type, "weapon")
		t.assert_true(venom_blade.is_weapon())
		t.assert_eq(venom_blade.weapon_category, "sword")
		t.assert_eq(venom_blade.damage_type, "physical")
		t.assert_eq(venom_blade.might, 5)
		t.assert_eq(venom_blade.hit, 85)
		t.assert_eq(venom_blade.crit, 5)
		t.assert_eq(venom_blade.weight, 6)
		t.assert_eq(venom_blade.min_range, 1)
		t.assert_eq(venom_blade.max_range, 1)
		t.assert_eq(venom_blade.max_uses, 20)
		t.assert_eq(venom_blade.price, 540)
		t.assert_true(venom_blade.effective_against.is_empty())
		t.assert_true(venom_blade.stat_bonuses.is_empty())
		t.assert_true(venom_blade.granted_skills.is_empty())
		t.assert_eq(String(venom_blade.inflicts_status.get("id", "")), "poison")
		t.assert_eq(int(venom_blade.inflicts_status.get("turns", 0)), 3)
		t.assert_eq(int(venom_blade.inflicts_status.get("potency", 0)), 4)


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
