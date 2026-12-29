extends RefCounted
## Unit tests for GameSettings, destructible/interactive TerrainDef, ItemDef weights
## & terrain tags, RulesetDef encumbrance config, and DataRegistry validation.


func run_tests(t: TestContext) -> void:
	t.run_case("game_settings_defaults_and_clamping", func() -> void: _test_game_settings_defaults_and_clamping(t))
	t.run_case("game_settings_disk_roundtrip_and_invalid_files", func() -> void: _test_game_settings_disk_roundtrip(t))
	t.run_case("terrain_def_destructible_and_transitions", func() -> void: _test_terrain_def_destructible_and_transitions(t))
	t.run_case("item_weights_and_terrain_tags_all_packs", func() -> void: _test_item_weights_and_terrain_tags(t))
	t.run_case("ruleset_encumbrance_config", func() -> void: _test_ruleset_encumbrance_config(t))
	t.run_case("ruleset_fog_sight_and_difficulty_presets", func() -> void: _test_ruleset_fog_sight_and_difficulty_presets(t))
	t.run_case("registry_rejects_invalid_terrain_and_weight", func() -> void: _test_registry_rejects_invalid_terrain_and_weight(t))
	t.run_case("frostspire_snow_and_ice_terrains", func() -> void: _test_frostspire_snow_and_ice_terrains(t))
	t.run_case("mod_loader_traversal_before_scheme_rejected", func() -> void: _test_mod_loader_traversal_before_scheme(t))
	t.run_case("ruleset_elevation_config", func() -> void: _test_ruleset_elevation_config(t))
	t.run_case("staff_and_status_items_and_cleric", func() -> void: _test_staff_and_status_items_and_cleric(t))
	t.run_case("game_settings_audio_display_and_volume_db", func() -> void: _test_game_settings_audio_display_and_volume_db(t))
	t.run_case("game_settings_skip_seen_cutscenes_default_roundtrip_legacy", func() -> void:
		_test_game_settings_skip_seen_cutscenes_default_roundtrip_legacy(t)
	)


func _test_game_settings_defaults_and_clamping(t: TestContext) -> void:
	var settings: GameSettings = GameSettings.new()
	t.assert_true(settings.combat_animations_enabled, "Default combat_animations_enabled should be true")
	t.assert_eq(settings.animation_speed, 1.0, "Default animation_speed should be 1.0")
	t.assert_false(settings.sfx_muted, "Default sfx_muted should be false")
	t.assert_eq(settings.difficulty_id, "normal", "Default difficulty_id should be normal")
	t.assert_true(settings.cutscenes_enabled, "Default cutscenes_enabled should be true")
	t.assert_true(settings.music_enabled, "Default music_enabled should be true")

	var serialized: Dictionary = settings.serialize()
	t.assert_eq(bool(serialized["combat_animations_enabled"]), true)
	t.assert_eq(float(serialized["animation_speed"]), 1.0)
	t.assert_eq(String(serialized["difficulty_id"]), "normal")
	t.assert_eq(bool(serialized["cutscenes_enabled"]), true)
	t.assert_eq(bool(serialized["music_enabled"]), true)

	settings.deserialize({
		"combat_animations_enabled": false,
		"animation_speed": 10.0,
		"difficulty_id": "trial",
		"cutscenes_enabled": false,
		"music_enabled": false,
	})
	t.assert_false(settings.combat_animations_enabled)
	t.assert_eq(settings.animation_speed, 3.0, "animation_speed should clamp to upper bound 3.0")
	t.assert_eq(settings.difficulty_id, "trial")
	t.assert_false(settings.cutscenes_enabled)
	t.assert_false(settings.music_enabled)

	settings.deserialize({
		"combat_animations_enabled": true,
		"animation_speed": 0.1,
		"difficulty_id": "story",
		"cutscenes_enabled": true,
		"music_enabled": true,
	})
	t.assert_true(settings.combat_animations_enabled)
	t.assert_eq(settings.animation_speed, 0.5, "animation_speed should clamp to lower bound 0.5")
	t.assert_eq(settings.difficulty_id, "story")

	settings.deserialize({
		"combat_animations_enabled": false,
		"animation_speed": 2.25,
	})
	t.assert_false(settings.combat_animations_enabled)
	t.assert_eq(settings.animation_speed, 2.25)
	t.assert_eq(settings.difficulty_id, "normal", "Missing difficulty_id should deserialize to normal")
	t.assert_true(settings.cutscenes_enabled, "Missing cutscenes_enabled should default true")
	t.assert_true(settings.music_enabled, "Missing music_enabled should default true")

	# Invalid difficulty values fall back to normal, and serialize always emits a valid value.
	settings.deserialize({ "difficulty_id": "nightmare" })
	t.assert_eq(settings.difficulty_id, "normal", "Unknown difficulty_id should fall back to normal")
	settings.deserialize({ "difficulty_id": 42 })
	t.assert_eq(settings.difficulty_id, "normal", "Non-string difficulty_id should fall back to normal")
	settings.difficulty_id = "bogus"
	t.assert_eq(String(settings.serialize()["difficulty_id"]), "normal", "serialize must always emit a valid difficulty")

	# Bool coercion supports bools, numbers, and true/false strings with safe fallbacks.
	settings.deserialize({
		"combat_animations_enabled": 0,
		"sfx_muted": 1,
		"cutscenes_enabled": 0.0,
		"music_enabled": "false",
	})
	t.assert_false(settings.combat_animations_enabled)
	t.assert_true(settings.sfx_muted)
	t.assert_false(settings.cutscenes_enabled)
	t.assert_false(settings.music_enabled)

	settings.deserialize({
		"combat_animations_enabled": "true",
		"sfx_muted": "false",
		"cutscenes_enabled": 1.0,
		"music_enabled": "true",
	})
	t.assert_true(settings.combat_animations_enabled)
	t.assert_false(settings.sfx_muted)
	t.assert_true(settings.cutscenes_enabled)
	t.assert_true(settings.music_enabled)

	settings.deserialize({
		"combat_animations_enabled": "not-a-bool",
		"sfx_muted": [],
		"cutscenes_enabled": {},
		"music_enabled": null,
	})
	t.assert_true(settings.combat_animations_enabled, "Invalid bool should use true default")
	t.assert_false(settings.sfx_muted, "Invalid bool should use false default")
	t.assert_true(settings.cutscenes_enabled, "Invalid bool should use true default")
	t.assert_true(settings.music_enabled, "Invalid bool should use true default")


func _test_game_settings_disk_roundtrip(t: TestContext) -> void:
	var tmp_path: String = "user://test_settings_tmp.json"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)

	# Missing file keeps defaults and returns false.
	var missing_settings: GameSettings = GameSettings.new()
	t.assert_false(missing_settings.load_from_disk(tmp_path), "Loading missing settings file should return false")
	t.assert_true(missing_settings.combat_animations_enabled)
	t.assert_eq(missing_settings.animation_speed, 1.0)

	# Save and reload round-trip.
	var saved: GameSettings = GameSettings.new()
	saved.combat_animations_enabled = false
	saved.animation_speed = 2.5
	saved.sfx_muted = true
	saved.difficulty_id = "trial"
	saved.cutscenes_enabled = false
	saved.music_enabled = false
	t.assert_true(saved.save_to_disk(tmp_path), "save_to_disk should succeed")
	t.assert_true(FileAccess.file_exists(tmp_path), "Saved settings file should exist")

	var loaded: GameSettings = GameSettings.new()
	t.assert_true(loaded.load_from_disk(tmp_path), "load_from_disk should succeed")
	t.assert_false(loaded.combat_animations_enabled, "combat_animations_enabled should round-trip")
	t.assert_eq(loaded.animation_speed, 2.5, "animation_speed should round-trip")
	t.assert_true(loaded.sfx_muted, "sfx_muted should round-trip")
	t.assert_eq(loaded.difficulty_id, "trial", "difficulty_id should round-trip")
	t.assert_false(loaded.cutscenes_enabled, "cutscenes_enabled should round-trip")
	t.assert_false(loaded.music_enabled, "music_enabled should round-trip")

	# Corrupt JSON keeps defaults and returns false.
	var corrupt_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	corrupt_file.store_string("{not valid json")
	corrupt_file.close()

	var corrupt_settings: GameSettings = GameSettings.new()
	t.assert_false(corrupt_settings.load_from_disk(tmp_path), "Corrupt JSON should fail load_from_disk")
	t.assert_true(corrupt_settings.combat_animations_enabled, "Defaults should be preserved on corrupt file")
	t.assert_eq(corrupt_settings.animation_speed, 1.0, "Defaults should be preserved on corrupt file")

	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)

	# Saving into a nested user:// subdirectory creates parent directories reliably.
	var nested_dir: String = "user://test_settings_dir"
	var nested_path: String = "user://test_settings_dir/nested/settings.json"
	_remove_dir_recursive(nested_dir)
	var nested_settings: GameSettings = GameSettings.new()
	nested_settings.difficulty_id = "story"
	nested_settings.animation_speed = 1.75
	t.assert_true(
		nested_settings.save_to_disk(nested_path),
		"save_to_disk should create nested user:// parent directories"
	)
	t.assert_true(FileAccess.file_exists(nested_path), "Nested settings file should exist")
	var nested_loaded: GameSettings = GameSettings.new()
	t.assert_true(nested_loaded.load_from_disk(nested_path), "Nested settings file should load")
	t.assert_eq(nested_loaded.difficulty_id, "story", "Nested settings difficulty should round-trip")
	t.assert_eq(nested_loaded.animation_speed, 1.75, "Nested settings animation speed should round-trip")
	_remove_dir_recursive(nested_dir)


func _test_terrain_def_destructible_and_transitions(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs should load with 0 errors")

	# Verify 5 new base terrains exist.
	for tid: String in ["cracked_wall", "barricade", "rubble", "burning_forest", "scorched_earth"]:
		t.assert_not_null(reg.get_terrain(tid), "Expected base terrain '%s'" % tid)

	var plains: TerrainDef = reg.get_terrain("plains")
	t.assert_false(plains.is_destructible(), "Plains should not be destructible")
	t.assert_false(plains.can_be_impacted(), "Plains should not be impactable")
	t.assert_false(plains.has_destroyed_elevation)

	var forest: TerrainDef = reg.get_terrain("forest")
	t.assert_true(forest.is_destructible(), "Forest should be destructible")
	t.assert_true(forest.can_be_impacted())
	t.assert_eq(forest.max_hp, 15)
	t.assert_eq(forest.destroyed_terrain, "plains")

	var fire_tome: ItemDef = reg.get_item_def("fire_tome")
	var iron_axe: ItemDef = reg.get_item_def("iron_axe")
	var iron_sword: ItemDef = reg.get_item_def("iron_sword")

	var fire_trans: Dictionary = forest.get_transition_for_weapon(fire_tome)
	t.assert_eq(String(fire_trans.get("target_terrain", "")), "burning_forest")
	t.assert_true(bool(fire_trans.get("instant", false)), "Fire should ignite forest instantly")
	t.assert_eq(float(fire_trans.get("damage_mult", 0.0)), 1.0)
	# Mutating returned dictionary must not affect TerrainDef internals.
	fire_trans["target_terrain"] = "mutated"
	t.assert_eq(String(forest.get_transition_for_weapon(fire_tome).get("target_terrain", "")), "burning_forest")

	var axe_trans: Dictionary = forest.get_transition_for_weapon(iron_axe)
	t.assert_eq(String(axe_trans.get("target_terrain", "")), "plains")
	t.assert_false(bool(axe_trans.get("instant", true)))
	t.assert_eq(float(axe_trans.get("damage_mult", 0.0)), 1.5)

	t.assert_empty(forest.get_transition_for_weapon(iron_sword), "Iron sword should have no special forest transition")
	t.assert_empty(forest.get_transition_for_weapon(null), "Null weapon should return empty transition")

	# Category fallback when weapon has no terrain_tags.
	var bare_axe: ItemDef = ItemDef.from_dict({
		"id": "bare_axe",
		"item_type": "weapon",
		"weapon_category": "axe",
		"weight": 5,
	})
	var cat_trans: Dictionary = forest.get_transition_for_weapon(bare_axe)
	t.assert_eq(String(cat_trans.get("target_terrain", "")), "plains", "weapon_category fallback should match 'axe'")

	# Custom destroyed_elevation parsing & tag order priority.
	var custom_wall: TerrainDef = TerrainDef.from_dict({
		"id": "custom_wall",
		"name": "Custom Wall",
		"max_hp": 10,
		"destroyed_terrain": "rubble",
		"destroyed_elevation": 0.08,
		"terrain_transitions": {
			"axe": { "target_terrain": "plains", "instant": false, "damage_mult": 1.2 },
			"siege": { "target_terrain": "rubble", "instant": true, "damage_mult": 2.0 },
		},
	})
	t.assert_true(custom_wall.has_destroyed_elevation)
	t.assert_eq(custom_wall.destroyed_elevation, 0.08)
	# iron_axe has terrain_tags ["axe", "siege"], so "axe" must match first.
	var ordered_trans: Dictionary = custom_wall.get_transition_for_weapon(iron_axe)
	t.assert_eq(String(ordered_trans.get("target_terrain", "")), "plains", "terrain_tags should match in array order")

	# Verify new terrain stats.
	var burning: TerrainDef = reg.get_terrain("burning_forest")
	t.assert_eq(burning.heal_pct, -15, "Burning forest should deal 15% hazard damage")
	t.assert_true(burning.is_destructible())
	t.assert_eq(burning.destroyed_terrain, "scorched_earth")

	var cracked_wall: TerrainDef = reg.get_terrain("cracked_wall")
	t.assert_eq(cracked_wall.get_move_cost("infantry"), -1)
	t.assert_eq(cracked_wall.get_move_cost("flier"), 1)
	t.assert_eq(cracked_wall.max_hp, 15)
	t.assert_eq(cracked_wall.destroyed_terrain, "rubble")

	var barricade: TerrainDef = reg.get_terrain("barricade")
	t.assert_eq(barricade.max_hp, 12)
	t.assert_eq(barricade.destroyed_terrain, "plains")
	t.assert_eq(String(barricade.get_transition_for_weapon(fire_tome).get("target_terrain", "")), "scorched_earth")


func _test_item_weights_and_terrain_tags(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var item_ids: PackedStringArray = reg.list_ids("items")
	t.assert_gt(item_ids.size(), 12, "Expected base + mod items loaded")

	var weapon_count: int = 0
	var accessory_count: int = 0
	var consumable_count: int = 0
	for item_id: String in item_ids:
		var item: ItemDef = reg.get_item_def(item_id)
		t.assert_not_null(item)
		t.assert_gt(item.weight, 0, "Item '%s' (%s) must have non-zero positive weight" % [item.id, item.item_type])
		if item.is_weapon():
			weapon_count += 1
		elif item.is_accessory():
			accessory_count += 1
		elif item.is_consumable():
			consumable_count += 1

	t.assert_gt(weapon_count, 0)
	t.assert_gt(accessory_count, 0)
	t.assert_gt(consumable_count, 0)

	var armorslayer: ItemDef = reg.get_item_def("armorslayer")
	t.assert_true(armorslayer.terrain_tags.has("siege"))
	t.assert_eq(armorslayer.terrain_damage_bonus, 3)
	t.assert_true(armorslayer.can_target_terrain)

	var iron_axe: ItemDef = reg.get_item_def("iron_axe")
	t.assert_true(iron_axe.terrain_tags.has("axe"))
	t.assert_true(iron_axe.terrain_tags.has("siege"))
	t.assert_eq(iron_axe.terrain_damage_bonus, 2)

	var fire_tome: ItemDef = reg.get_item_def("fire_tome")
	t.assert_true(fire_tome.terrain_tags.has("fire"))

	var dark_tome: ItemDef = reg.get_item_def("dark_tome")
	t.assert_not_null(dark_tome)
	t.assert_true(dark_tome.terrain_tags.has("corrupt"))

	# Explicit can_target_terrain = false parsing check.
	var non_target: ItemDef = ItemDef.from_dict({
		"id": "training_stick",
		"item_type": "weapon",
		"weapon_category": "sword",
		"weight": 1,
		"can_target_terrain": false,
		"terrain_damage_bonus": 1,
	})
	t.assert_false(non_target.can_target_terrain)
	t.assert_eq(non_target.terrain_damage_bonus, 1)


func _test_ruleset_encumbrance_config(t: TestContext) -> void:
	var default_rules: RulesetDef = RulesetDef.new()
	t.assert_eq(default_rules.carry_capacity_base, 4)
	t.assert_eq(default_rules.carry_capacity_per_con, 2)
	t.assert_eq(default_rules.bag_weight_factor, 0.5)
	t.assert_eq(default_rules.encumbrance_mov_penalty, 1)

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var ruleset: RulesetDef = reg.get_ruleset()
	t.assert_eq(ruleset.carry_capacity_base, 4)
	t.assert_eq(ruleset.carry_capacity_per_con, 2)
	t.assert_eq(ruleset.bag_weight_factor, 0.5)
	t.assert_eq(ruleset.encumbrance_mov_penalty, 1)

	var custom_rules: RulesetDef = RulesetDef.from_dict({
		"carry_capacity_base": 6,
		"carry_capacity_per_con": 3,
		"bag_weight_factor": 0.25,
		"encumbrance_mov_penalty": 2,
	})
	t.assert_eq(custom_rules.carry_capacity_base, 6)
	t.assert_eq(custom_rules.carry_capacity_per_con, 3)
	t.assert_eq(custom_rules.bag_weight_factor, 0.25)
	t.assert_eq(custom_rules.encumbrance_mov_penalty, 2)


func _test_ruleset_fog_sight_and_difficulty_presets(t: TestContext) -> void:
	var default_rules: RulesetDef = RulesetDef.new()
	t.assert_eq(default_rules.fog_sight_default, 5)
	var default_fallback: Dictionary = default_rules.get_difficulty_preset("story")
	t.assert_eq(String(default_fallback.get("id", "")), "normal", "Unknown/missing preset should fall back to normal")
	t.assert_eq(String(default_fallback.get("name", "")), "normal")
	t.assert_eq(String(default_fallback.get("description", "")), "")
	t.assert_eq(float(default_fallback.get("enemy_stat_mult", 0.0)), 1.0)

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs should load with 0 errors")
	var ruleset: RulesetDef = reg.get_ruleset()
	t.assert_eq(ruleset.fog_sight_default, 5, "Base ruleset fog_sight_default should be 5")
	t.assert_eq(ruleset.difficulty_presets.size(), 3, "Base ruleset should define story/normal/trial presets")

	var story: Dictionary = ruleset.get_difficulty_preset("story")
	t.assert_eq(String(story.get("id", "")), "story")
	t.assert_eq(String(story.get("name", "")), "Story")
	t.assert_eq(String(story.get("description", "")), "Relaxed enemy stats for learning the tactics loop.")
	t.assert_eq(float(story.get("enemy_stat_mult", 0.0)), 0.85)
	var normal: Dictionary = ruleset.get_difficulty_preset("normal")
	t.assert_eq(String(normal.get("id", "")), "normal")
	t.assert_eq(String(normal.get("name", "")), "Normal")
	t.assert_eq(float(normal.get("enemy_stat_mult", 0.0)), 1.0)
	var trial: Dictionary = ruleset.get_difficulty_preset("trial")
	t.assert_eq(String(trial.get("id", "")), "trial")
	t.assert_eq(String(trial.get("name", "")), "Trial")
	t.assert_eq(float(trial.get("enemy_stat_mult", 0.0)), 1.15)

	var unknown: Dictionary = ruleset.get_difficulty_preset("nightmare")
	t.assert_eq(String(unknown.get("id", "")), "normal", "Unknown difficulty should fall back to normal preset")
	t.assert_eq(String(unknown.get("name", "")), "Normal")
	t.assert_eq(float(unknown.get("enemy_stat_mult", 0.0)), 1.0)
	var empty_id: Dictionary = ruleset.get_difficulty_preset("")
	t.assert_eq(String(empty_id.get("id", "")), "normal")

	# Clamp fog sight to >= 1 and tolerate malformed values.
	var zero_fog: RulesetDef = RulesetDef.from_dict({ "fog_sight_default": 0 })
	t.assert_eq(zero_fog.fog_sight_default, 1)
	var negative_fog: RulesetDef = RulesetDef.from_dict({ "fog_sight_default": -4 })
	t.assert_eq(negative_fog.fog_sight_default, 1)
	var custom_fog: RulesetDef = RulesetDef.from_dict({ "fog_sight_default": 7 })
	t.assert_eq(custom_fog.fog_sight_default, 7)
	var malformed_fog: RulesetDef = RulesetDef.from_dict({ "fog_sight_default": "abc" })
	t.assert_eq(malformed_fog.fog_sight_default, 5)

	# Malformed preset entries are ignored; valid custom presets normalize through get_difficulty_preset.
	var custom_presets: RulesetDef = RulesetDef.from_dict({
		"difficulty_presets": {
			"normal": { "name": "Normal", "description": "Baseline", "enemy_stat_mult": 1.0 },
			"brutal": { "name": "Brutal", "description": "Very hard", "enemy_stat_mult": 1.5 },
			"string_entry": "not a dictionary",
			"missing_fields": { "name": "Broken" },
			"wrong_types": { "name": 5, "description": "Bad", "enemy_stat_mult": "high" },
			"negative_mult": { "name": "Clamp", "description": "Clamp test", "enemy_stat_mult": -2.0 },
		},
	})
	t.assert_eq(custom_presets.difficulty_presets.size(), 3, "Malformed preset entries should be ignored")
	var brutal: Dictionary = custom_presets.get_difficulty_preset("brutal")
	t.assert_eq(String(brutal.get("id", "")), "brutal")
	t.assert_eq(String(brutal.get("name", "")), "Brutal")
	t.assert_eq(String(brutal.get("description", "")), "Very hard")
	t.assert_eq(float(brutal.get("enemy_stat_mult", 0.0)), 1.5)
	var clamped: Dictionary = custom_presets.get_difficulty_preset("negative_mult")
	t.assert_gt(float(clamped.get("enemy_stat_mult", 0.0)), 0.0, "Preset multiplier must clamp > 0")
	var missing_parsed: Dictionary = custom_presets.get_difficulty_preset("absent")
	t.assert_eq(String(missing_parsed.get("id", "")), "normal")
	var fallback_no_normal: RulesetDef = RulesetDef.from_dict({
		"difficulty_presets": {
			"story": { "name": "Story", "description": "Easy", "enemy_stat_mult": 0.5 },
		},
	})
	var missing_normal: Dictionary = fallback_no_normal.get_difficulty_preset("normal")
	t.assert_eq(String(missing_normal.get("id", "")), "normal")
	t.assert_eq(String(missing_normal.get("name", "")), "normal")
	t.assert_eq(String(missing_normal.get("description", "")), "")
	t.assert_eq(float(missing_normal.get("enemy_stat_mult", 0.0)), 1.0)


func _test_registry_rejects_invalid_terrain_and_weight(t: TestContext) -> void:
	var bad_dir: String = "user://test_mod_bad_terrain_weight"
	_remove_dir_recursive(bad_dir)
	DirAccess.make_dir_recursive_absolute(bad_dir)

	_write_json(bad_dir + "/manifest.json", {
		"id": "test_mod_bad_terrain_weight",
		"name": "Bad Terrain & Weight Pack",
		"version": "0.1.0",
		"load_order": 99,
		"dependencies": ["base"],
	})
	_write_json(bad_dir + "/terrains.json", {
		"bad_hp_wall": {
			"id": "bad_hp_wall",
			"name": "Bad HP Wall",
			"max_hp": -5,
			"destroyed_terrain": "plains",
			"move_cost": { "infantry": 1 },
		},
		"bad_destroyed_wall": {
			"id": "bad_destroyed_wall",
			"name": "Bad Destroyed Wall",
			"max_hp": 10,
			"destroyed_terrain": "nonexistent_rubble",
			"move_cost": { "infantry": 1 },
		},
		"bad_transition_forest": {
			"id": "bad_transition_forest",
			"name": "Bad Transition Forest",
			"max_hp": 10,
			"destroyed_terrain": "plains",
			"terrain_transitions": {
				"fire": {
					"target_terrain": "nonexistent_ash",
					"instant": true,
					"damage_mult": 1.0,
				}
			},
			"move_cost": { "infantry": 1 },
		},
	})
	_write_json(bad_dir + "/items.json", {
		"anti_gravity_orb": {
			"id": "anti_gravity_orb",
			"name": "Anti-Gravity Orb",
			"item_type": "accessory",
			"weight": -3,
			"max_uses": -1,
		}
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([bad_dir])
	t.assert_gte(errors.size(), 4, "Expected at least 4 validation errors")

	var found_neg_hp: bool = false
	var found_bad_destroyed: bool = false
	var found_bad_transition: bool = false
	var found_neg_weight: bool = false
	for err: String in errors:
		if err.contains("bad_hp_wall") and err.contains("max_hp"):
			found_neg_hp = true
		if err.contains("nonexistent_rubble"):
			found_bad_destroyed = true
		if err.contains("nonexistent_ash"):
			found_bad_transition = true
		if err.contains("anti_gravity_orb") and err.contains("weight"):
			found_neg_weight = true

	t.assert_true(found_neg_hp, "Should report negative terrain max_hp")
	t.assert_true(found_bad_destroyed, "Should report unknown destroyed_terrain")
	t.assert_true(found_bad_transition, "Should report unknown transition target_terrain")
	t.assert_true(found_neg_weight, "Should report negative item weight")

	_remove_dir_recursive(bad_dir)


func _test_frostspire_snow_and_ice_terrains(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs including frostspire_campaign should load cleanly")

	for tid: String in ["snow", "ice"]:
		var tdef: TerrainDef = reg.get_terrain(tid)
		t.assert_not_null(tdef, "Expected frostspire terrain '%s'" % tid)
		if tdef == null:
			continue
		for mv_type: String in ["infantry", "cavalry", "armored", "flier"]:
			t.assert_gt(float(tdef.get_move_cost(mv_type)), 0.0, "Terrain '%s' must be passable for %s" % [tid, mv_type])
		t.assert_false(tdef.is_destructible(), "Terrain '%s' should not be destructible" % tid)
		t.assert_false(tdef.can_be_impacted(), "Terrain '%s' should not be impactable" % tid)

	var snow: TerrainDef = reg.get_terrain("snow")
	if snow != null:
		t.assert_eq(snow.avoid, 5)
		t.assert_eq(snow.res, 0)
		t.assert_eq(snow.default_elevation, 0.12)
	var ice: TerrainDef = reg.get_terrain("ice")
	if ice != null:
		t.assert_eq(ice.avoid, 0)
		t.assert_eq(ice.res, 2)
		t.assert_eq(ice.default_elevation, 0.08)

	var eira: CharacterDef = reg.get_character_def("eira")
	var ice_king: CharacterDef = reg.get_character_def("ice_king")
	var warden: ClassDef = reg.get_class_def("frost_warden")
	var monarch: ClassDef = reg.get_class_def("frost_monarch")
	t.assert_not_null(eira)
	t.assert_not_null(ice_king)
	t.assert_not_null(warden)
	t.assert_not_null(monarch)
	if warden != null:
		t.assert_eq(warden.movement_type, "infantry")
		t.assert_eq(warden.weapon_categories.size(), 2)
		t.assert_true(warden.can_use_weapon("sword"))
		t.assert_true(warden.can_use_weapon("lance"))
	if monarch != null:
		t.assert_eq(monarch.mastery_xp, 100)
		t.assert_true(monarch.get_unlocked_skills(100).size() >= 2)
	for item_id: String in ["frost_spear", "ice_crown", "rime_greatsword", "frost_tome"]:
		var item: ItemDef = reg.get_item_def(item_id)
		t.assert_not_null(item, "Expected frostspire item '%s'" % item_id)
		if item != null:
			t.assert_gt(float(item.weight), 0.0, "Frostspire item '%s' should have positive weight" % item_id)


func _test_ruleset_elevation_config(t: TestContext) -> void:
	var defaults: RulesetDef = RulesetDef.new()
	t.assert_eq(defaults.elevation_threshold, 0.5, "Default elevation_threshold should be 0.5")
	t.assert_eq(defaults.elevation_hit_bonus, 10, "Default elevation_hit_bonus should be 10")
	t.assert_eq(defaults.elevation_dmg_bonus, 1, "Default elevation_dmg_bonus should be 1")

	var parsed_defaults: RulesetDef = RulesetDef.from_dict({})
	t.assert_eq(parsed_defaults.elevation_threshold, 0.5)
	t.assert_eq(parsed_defaults.elevation_hit_bonus, 10)
	t.assert_eq(parsed_defaults.elevation_dmg_bonus, 1)

	var custom: RulesetDef = RulesetDef.from_dict({
		"elevation_threshold": 0.75,
		"elevation_hit_bonus": 15,
		"elevation_dmg_bonus": 2,
	})
	t.assert_eq(custom.elevation_threshold, 0.75)
	t.assert_eq(custom.elevation_hit_bonus, 15)
	t.assert_eq(custom.elevation_dmg_bonus, 2)

	var clamped: RulesetDef = RulesetDef.from_dict({
		"elevation_threshold": 0.01,
		"elevation_hit_bonus": -5,
		"elevation_dmg_bonus": -2,
	})
	t.assert_eq(clamped.elevation_threshold, 0.1, "elevation_threshold should clamp to >= 0.1")
	t.assert_eq(clamped.elevation_hit_bonus, 0, "elevation_hit_bonus should clamp to >= 0")
	t.assert_eq(clamped.elevation_dmg_bonus, 0, "elevation_dmg_bonus should clamp to >= 0")

	var malformed: RulesetDef = RulesetDef.from_dict({
		"elevation_threshold": "bad",
		"elevation_hit_bonus": null,
		"elevation_dmg_bonus": [],
	})
	t.assert_eq(malformed.elevation_threshold, 0.5, "Malformed elevation_threshold should use default")
	t.assert_eq(malformed.elevation_hit_bonus, 10, "Malformed elevation_hit_bonus should use default")
	t.assert_eq(malformed.elevation_dmg_bonus, 1, "Malformed elevation_dmg_bonus should use default")

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs should load with 0 registry errors")
	var base_rules: RulesetDef = reg.get_ruleset()
	t.assert_eq(base_rules.elevation_threshold, 0.5, "Base ruleset elevation_threshold should be 0.5")
	t.assert_eq(base_rules.elevation_hit_bonus, 10, "Base ruleset elevation_hit_bonus should be 10")
	t.assert_eq(base_rules.elevation_dmg_bonus, 1, "Base ruleset elevation_dmg_bonus should be 1")


func _test_staff_and_status_items_and_cleric(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base + mod packs should load with 0 errors after staff/status additions")

	var heal_staff: ItemDef = reg.get_item_def("heal_staff")
	t.assert_not_null(heal_staff, "heal_staff should load")
	if heal_staff != null:
		t.assert_true(heal_staff.is_staff(), "heal_staff should report is_staff()")
		t.assert_true(heal_staff.is_weapon(), "heal_staff should be equippable as a weapon")
		t.assert_eq(heal_staff.category, "staff")
		t.assert_eq(heal_staff.weapon_category, "staff")
		t.assert_eq(String(heal_staff.effect.get("type", "")), "heal_ally")
		t.assert_eq(heal_staff.get_heal_amount(10), 15, "heal_staff should heal base 10 + 0.5 * mag")
		t.assert_eq(heal_staff.get_heal_amount(0), 10, "heal_staff should not drop below base heal")

	var mend_staff: ItemDef = reg.get_item_def("mend_staff")
	t.assert_not_null(mend_staff, "mend_staff should load")
	if mend_staff != null:
		t.assert_true(mend_staff.is_staff())
		t.assert_eq(mend_staff.max_range, 2)
		t.assert_eq(mend_staff.get_heal_amount(10), 22, "mend_staff should heal base 16 + 0.6 * mag")
		t.assert_eq(mend_staff.get_heal_amount(-100), 1, "Staff healing should clamp to at least 1")

	var ward_tonic: ItemDef = reg.get_item_def("ward_tonic")
	t.assert_not_null(ward_tonic, "ward_tonic should load")
	if ward_tonic != null:
		t.assert_true(ward_tonic.is_consumable())
		t.assert_eq(String(ward_tonic.effect.get("type", "")), "apply_status")
		var status: Variant = ward_tonic.effect.get("status", {})
		t.assert_true(status is Dictionary)
		if status is Dictionary:
			var status_dict: Dictionary = status as Dictionary
			t.assert_eq(String(status_dict.get("id", "")), "guard_up")
			t.assert_eq(int(status_dict.get("turns", 0)), 3)
			t.assert_eq(int(status_dict.get("potency", 0)), 3)

	var miasma: ItemDef = reg.get_item_def("miasma_tome")
	t.assert_not_null(miasma, "miasma_tome should load")
	if miasma != null:
		t.assert_eq(String(miasma.inflicts_status.get("id", "")), "poison")
		t.assert_eq(int(miasma.inflicts_status.get("turns", 0)), 3)
		t.assert_eq(int(miasma.inflicts_status.get("potency", 0)), 4)

	var dusk: ItemDef = reg.get_item_def("dusk_tome")
	t.assert_not_null(dusk, "dusk_tome should load")
	if dusk != null:
		t.assert_eq(String(dusk.inflicts_status.get("id", "")), "slow")
		t.assert_eq(int(dusk.inflicts_status.get("turns", 0)), 2)
		t.assert_eq(int(dusk.inflicts_status.get("potency", 0)), 2)

	var cleric: ClassDef = reg.get_class_def("cleric")
	t.assert_not_null(cleric, "cleric class should load")
	if cleric != null:
		t.assert_eq(cleric.name, "Cleric")
		t.assert_eq(cleric.movement_type, "infantry")
		t.assert_true(cleric.can_use_weapon("staff"))
		t.assert_true(cleric.can_use_weapon("tome"))
		t.assert_eq(cleric.mastery_xp, 80)
		t.assert_eq(cleric.get_base_stat("hp"), 20)
		t.assert_eq(cleric.get_base_stat("mag"), 9)
		t.assert_eq(cleric.get_base_stat("res"), 10)
		t.assert_false(cleric.class_skills.is_empty(), "Cleric should have class skills")
		for entry: Dictionary in cleric.class_skills:
			var skill_id: String = String(entry.get("skill_id", ""))
			t.assert_true(
				reg.get_skill_def(skill_id) != null,
				"Cleric class skill '%s' should exist" % skill_id
			)

	var mage: ClassDef = reg.get_class_def("mage")
	t.assert_not_null(mage)
	if mage != null:
		t.assert_true(mage.can_use_weapon("staff"), "Mage should be able to wield staffs")
		t.assert_true(mage.can_use_weapon("tome"))

	# Category-only staff items (no item_type) still parse cleanly.
	var category_only: ItemDef = ItemDef.from_dict({
		"id": "probe_staff",
		"name": "Probe Staff",
		"category": "staff",
		"weapon_category": "staff",
		"might": 8,
		"effect": { "type": "heal_ally" },
	})
	t.assert_true(category_only.is_staff())
	t.assert_eq(category_only.category, "staff")
	t.assert_eq(category_only.get_heal_amount(4), 10, "Default mag_scale should be 0.5")

	var plain: ItemDef = ItemDef.from_dict({
		"id": "plain_sword",
		"item_type": "weapon",
		"weapon_category": "sword",
		"might": 5,
	})
	t.assert_false(plain.is_staff())
	t.assert_true(plain.inflicts_status.is_empty(), "Missing inflicts_status should default to empty dict")


func _test_game_settings_audio_display_and_volume_db(t: TestContext) -> void:
	var settings: GameSettings = GameSettings.new()
	t.assert_eq(settings.master_volume, 1.0, "Default master_volume should be 1.0")
	t.assert_eq(settings.music_volume, 1.0, "Default music_volume should be 1.0")
	t.assert_eq(settings.sfx_volume, 1.0, "Default sfx_volume should be 1.0")
	t.assert_false(settings.fullscreen, "Default fullscreen should be false")

	var serialized: Dictionary = settings.serialize()
	t.assert_eq(float(serialized.get("master_volume", -1.0)), 1.0)
	t.assert_eq(float(serialized.get("music_volume", -1.0)), 1.0)
	t.assert_eq(float(serialized.get("sfx_volume", -1.0)), 1.0)
	t.assert_eq(bool(serialized.get("fullscreen", true)), false)

	settings.deserialize({
		"master_volume": 2.5,
		"music_volume": -1.0,
		"sfx_volume": 0.42,
		"fullscreen": true,
	})
	t.assert_eq(settings.master_volume, 1.0, "master_volume > 1 should clamp to 1.0")
	t.assert_eq(settings.music_volume, 0.0, "music_volume < 0 should clamp to 0.0")
	t.assert_eq(settings.sfx_volume, 0.42, "In-range sfx_volume should be preserved")
	t.assert_true(settings.fullscreen, "fullscreen true should parse")

	settings.deserialize({
		"master_volume": NAN,
		"music_volume": "not-a-number",
		"sfx_volume": null,
		"fullscreen": "false",
	})
	t.assert_false(is_nan(settings.master_volume), "NaN master_volume should be sanitized")
	t.assert_true(settings.master_volume >= 0.0 and settings.master_volume <= 1.0, "NaN volume should stay in 0..1")
	t.assert_eq(settings.music_volume, 1.0, "Invalid music_volume should fall back to 1.0")
	t.assert_eq(settings.sfx_volume, 1.0, "Invalid sfx_volume should fall back to 1.0")
	t.assert_false(settings.fullscreen, "String 'false' should parse as false")

	settings.master_volume = 3.0
	settings.music_volume = -2.0
	settings.sfx_volume = NAN
	t.assert_eq(float(settings.serialize()["master_volume"]), 1.0, "serialize should clamp master_volume")
	t.assert_eq(float(settings.serialize()["music_volume"]), 0.0, "serialize should clamp music_volume")
	var sfx_serialized: float = float(settings.serialize()["sfx_volume"])
	t.assert_false(is_nan(sfx_serialized), "serialize should sanitize NaN sfx_volume")
	t.assert_true(sfx_serialized >= 0.0 and sfx_serialized <= 1.0)

	# Backward compatibility: older settings files missing the new keys keep defaults.
	var legacy_path: String = "user://test_settings_legacy_audio_tmp.json"
	var legacy_file: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({
		"combat_animations_enabled": false,
		"animation_speed": 1.5,
		"difficulty_id": "story",
	}))
	legacy_file.close()
	var legacy_loaded: GameSettings = GameSettings.new()
	t.assert_true(legacy_loaded.load_from_disk(legacy_path), "Legacy settings file should still load")
	t.assert_eq(legacy_loaded.master_volume, 1.0)
	t.assert_eq(legacy_loaded.music_volume, 1.0)
	t.assert_eq(legacy_loaded.sfx_volume, 1.0)
	t.assert_false(legacy_loaded.fullscreen)
	if FileAccess.file_exists(legacy_path):
		DirAccess.remove_absolute(legacy_path)

	var tmp_path: String = "user://test_settings_audio_tmp.json"
	var saved: GameSettings = GameSettings.new()
	saved.master_volume = 0.35
	saved.music_volume = 0.8
	saved.sfx_volume = 0.0
	saved.fullscreen = true
	t.assert_true(saved.save_to_disk(tmp_path), "save_to_disk should succeed for audio/display settings")
	var loaded: GameSettings = GameSettings.new()
	t.assert_true(loaded.load_from_disk(tmp_path), "load_from_disk should succeed for audio/display settings")
	t.assert_eq(loaded.master_volume, 0.35)
	t.assert_eq(loaded.music_volume, 0.8)
	t.assert_eq(loaded.sfx_volume, 0.0)
	t.assert_true(loaded.fullscreen)
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)

	t.assert_eq(GameSettings.volume_to_db(0.0), -80.0, "Zero volume should map to -80 dB")
	t.assert_eq(GameSettings.volume_to_db(0.001), -80.0, "Near-zero volume should map to -80 dB")
	t.assert_eq(GameSettings.volume_to_db(NAN), -80.0, "NaN volume should map to -80 dB")
	t.assert_eq(GameSettings.volume_to_db(0.5), linear_to_db(0.5), "Half volume should convert via linear_to_db")
	t.assert_eq(GameSettings.volume_to_db(2.0), linear_to_db(1.0), "Volume above 1 should clamp to 1.0")


func _test_game_settings_skip_seen_cutscenes_default_roundtrip_legacy(t: TestContext) -> void:
	var settings: GameSettings = GameSettings.new()
	t.assert_false(settings.skip_seen_cutscenes, "Default skip_seen_cutscenes should be false")
	t.assert_false(bool(settings.serialize().get("skip_seen_cutscenes", true)), "serialize should emit false by default")

	# Explicit deserialization and bool coercion.
	settings.deserialize({ "skip_seen_cutscenes": true })
	t.assert_true(settings.skip_seen_cutscenes)
	settings.deserialize({ "skip_seen_cutscenes": 1 })
	t.assert_true(settings.skip_seen_cutscenes)
	settings.deserialize({ "skip_seen_cutscenes": "true" })
	t.assert_true(settings.skip_seen_cutscenes)
	settings.deserialize({ "skip_seen_cutscenes": "false" })
	t.assert_false(settings.skip_seen_cutscenes)
	settings.deserialize({ "skip_seen_cutscenes": 0 })
	t.assert_false(settings.skip_seen_cutscenes)
	settings.deserialize({ "skip_seen_cutscenes": [] })
	t.assert_false(settings.skip_seen_cutscenes, "Invalid bool should fall back to false")
	settings.deserialize({ "skip_seen_cutscenes": {} })
	t.assert_false(settings.skip_seen_cutscenes, "Invalid bool should fall back to false")
	settings.deserialize({ "skip_seen_cutscenes": null })
	t.assert_false(settings.skip_seen_cutscenes, "Null bool should fall back to false")

	# Missing key in legacy data falls back to false even if previously true.
	settings.skip_seen_cutscenes = true
	settings.deserialize({ "difficulty_id": "story" })
	t.assert_false(settings.skip_seen_cutscenes, "Legacy missing skip_seen_cutscenes should default false")

	# Disk save/load roundtrip.
	var tmp_path: String = "user://test_settings_skip_seen_tmp.json"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)
	var saved: GameSettings = GameSettings.new()
	saved.skip_seen_cutscenes = true
	t.assert_true(saved.save_to_disk(tmp_path), "save_to_disk should succeed with skip_seen_cutscenes")
	var loaded: GameSettings = GameSettings.new()
	t.assert_true(loaded.load_from_disk(tmp_path), "load_from_disk should succeed with skip_seen_cutscenes")
	t.assert_true(loaded.skip_seen_cutscenes, "skip_seen_cutscenes true should round-trip")

	# Legacy file missing skip_seen_cutscenes loads cleanly and stays false.
	var legacy_path: String = "user://test_settings_skip_seen_legacy.json"
	var legacy_file: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify({
		"combat_animations_enabled": true,
		"animation_speed": 1.25,
		"difficulty_id": "normal",
		"cutscenes_enabled": true,
	}))
	legacy_file.close()
	var legacy_loaded: GameSettings = GameSettings.new()
	legacy_loaded.skip_seen_cutscenes = true
	t.assert_true(legacy_loaded.load_from_disk(legacy_path), "Legacy settings without skip_seen_cutscenes should load")
	t.assert_false(legacy_loaded.skip_seen_cutscenes, "Legacy settings should fall back to skip_seen_cutscenes false")
	t.assert_eq(legacy_loaded.animation_speed, 1.25)

	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)
	if FileAccess.file_exists(legacy_path):
		DirAccess.remove_absolute(legacy_path)


func _test_mod_loader_traversal_before_scheme(t: TestContext) -> void:
	var loader: ModExtensionLoader = ModExtensionLoader.new()
	loader.set_enabled(true)
	var res: Dictionary = loader.load_script_from_path("../fake://escape.gd")
	t.assert_false(bool(res["ok"]), "Path with '..' before '://' must be rejected")
	t.assert_true(String(res["error"]).contains("traversal"), "Rejection should identify '..' traversal")


func _write_json(path: String, data: Variant) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()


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
