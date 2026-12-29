extends RefCounted
## Edge-case validation & security hardening tests for DataRegistry and ModExtensionLoader.


func run_tests(t: TestContext) -> void:
	t.run_case("incompatible_starting_weapon_error", func() -> void: _test_incompatible_starting_weapon_error(t))
	t.run_case("unknown_skill_trigger_error", func() -> void: _test_unknown_skill_trigger_error(t))
	t.run_case(
		"mod_extension_loader_rejects_traversal_and_absolute_paths",
		func() -> void: _test_mod_extension_loader_rejects_traversal_and_absolute_paths(t)
	)
	t.run_case(
		"discover_maps_and_mods_via_dir_access_open",
		func() -> void: _test_discover_maps_and_mods_via_dir_access_open(t)
	)
	t.run_case("map_objective_validation_errors", func() -> void: _test_map_objective_validation_errors(t))
	t.run_case("map_reinforcement_and_cutscene_validation_errors", func() -> void: _test_map_reinforcement_and_cutscene_validation_errors(t))
	t.run_case("duplicate_spawn_coords_and_reinforcement_phase_errors", func() -> void: _test_duplicate_spawn_coords_and_reinforcement_phase_errors(t))
	t.run_case("seize_objective_impassable_tile_error", func() -> void: _test_seize_objective_impassable_tile_error(t))
	t.run_case("reinforcement_spawn_passability_validation", func() -> void: _test_reinforcement_spawn_passability_validation(t))
	t.run_case("consumable_effect_type_validation_errors", func() -> void: _test_consumable_effect_type_validation_errors(t))
	t.run_case("skill_conditions_and_effects_sanity_errors", func() -> void: _test_skill_conditions_and_effects_sanity_errors(t))


func _test_incompatible_starting_weapon_error(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_bad_weapon"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir)

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_bad_weapon",
		"name": "Incompatible Weapon Test Mod",
		"version": "0.1.0",
		"load_order": 50,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/characters.json", {
		"clumsy_archer": {
			"id": "clumsy_archer",
			"name": "Clumsy Archer",
			"faction": "player",
			"starting_class_id": "archer",
			"stat_mods": {},
			"personal_skills": [],
			"starting_equipment": {
				"weapon": "iron_axe",
			},
			"starting_bag": [],
		},
		"valid_archer": {
			"id": "valid_archer",
			"name": "Valid Archer",
			"faction": "player",
			"starting_class_id": "archer",
			"stat_mods": {},
			"personal_skills": [],
			"starting_equipment": {
				"weapon": "iron_bow",
			},
			"starting_bag": [],
		},
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])
	t.assert_gt(errors.size(), 0, "Archer equipping iron_axe should produce a validation error")

	var found_weapon_error: bool = false
	var false_positive_valid: bool = false
	for err: String in errors:
		if err.contains("clumsy_archer") and err.contains("archer") and err.contains("iron_axe") and err.contains("axe"):
			found_weapon_error = true
		if err.contains("valid_archer"):
			false_positive_valid = true

	t.assert_true(found_weapon_error, "Error should clearly identify character, class, weapon, and category")
	t.assert_false(false_positive_valid, "Compatible archer equipping iron_bow should not produce an error")

	_remove_dir_recursive(mod_dir)


func _test_unknown_skill_trigger_error(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_bad_trigger"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir)

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_bad_trigger",
		"name": "Unknown Skill Trigger Test Mod",
		"version": "0.1.0",
		"load_order": 51,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/skills.json", {
		"allergy_strike": {
			"id": "allergy_strike",
			"name": "Allergy Strike",
			"description": "Triggers on an invalid typo trigger.",
			"trigger": "on_sneezing",
			"conditions": [],
			"effects": [{ "stat": "hit", "op": "add", "value": 5 }],
		},
		"empty_trigger_skill": {
			"id": "empty_trigger_skill",
			"name": "Empty Trigger Skill",
			"description": "Missing trigger field.",
			"trigger": "",
			"conditions": [],
			"effects": [],
		},
		"valid_kill_skill": {
			"id": "valid_kill_skill",
			"name": "Victory Surge",
			"description": "Valid on_kill trigger.",
			"trigger": "on_kill",
			"conditions": [],
			"effects": [{ "stat": "atk", "op": "add", "value": 2 }],
		},
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])
	t.assert_gte(errors.size(), 2, "Unknown and empty skill triggers should produce validation errors")

	var found_sneezing: bool = false
	var found_empty: bool = false
	var false_positive_valid: bool = false
	for err: String in errors:
		if err.contains("allergy_strike") and err.contains("on_sneezing"):
			found_sneezing = true
		if err.contains("empty_trigger_skill"):
			found_empty = true
		if err.contains("valid_kill_skill"):
			false_positive_valid = true

	t.assert_true(found_sneezing, "Error list should mention skill 'allergy_strike' and trigger 'on_sneezing'")
	t.assert_true(found_empty, "Error list should flag skill with empty trigger")
	t.assert_false(false_positive_valid, "Supported trigger 'on_kill' should not produce an error")

	_remove_dir_recursive(mod_dir)


func _test_mod_extension_loader_rejects_traversal_and_absolute_paths(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_mod_hooks"
	var outside_script: String = "user://test_edge_outside_hook.gd"
	_remove_dir_recursive(mod_dir)
	if FileAccess.file_exists(outside_script):
		DirAccess.remove_absolute(outside_script)

	DirAccess.make_dir_recursive_absolute(mod_dir + "/hooks")
	_write_text(
		outside_script,
		"extends RefCounted\nfunc ping() -> String:\n\treturn 'escaped'\n"
	)
	_write_text(
		mod_dir + "/hooks/valid_hook.gd",
		"extends RefCounted\nfunc ping() -> String:\n\treturn 'safe'\n"
	)

	var manifest: ManifestDef = ManifestDef.from_dict({
		"id": "test_edge_mod_hooks",
		"name": "Path Hardening Test Mod",
		"pack_dir": mod_dir,
		"script_hooks": {
			"turn_schedulers": {
				"valid_rel": "hooks/valid_hook.gd",
				"valid_virtual": mod_dir + "/hooks/valid_hook.gd",
				"traversal_up": "../test_edge_outside_hook.gd",
				"traversal_nested": "hooks/../../test_edge_outside_hook.gd",
				"traversal_backslash": "..\\test_edge_outside_hook.gd",
				"abs_unix": "/etc/passwd.gd",
				"abs_win": "C:/Windows/evil.gd",
				"res_escape": "res://src/data/data_registry.gd",
				"prefix_escape": mod_dir + "_evil/hook.gd",
			}
		}
	})
	var manifests: Array[ManifestDef] = [manifest]

	var loader: ModExtensionLoader = ModExtensionLoader.new()
	loader.set_enabled(true)

	var unsafe_keys: PackedStringArray = [
		"traversal_up",
		"traversal_nested",
		"traversal_backslash",
		"abs_unix",
		"abs_win",
		"res_escape",
		"prefix_escape",
	]

	var collected: Dictionary = loader.collect_hook_paths(manifests, "turn_schedulers")
	t.assert_true(collected.has("valid_rel"), "Valid relative hook path should be collected")
	t.assert_true(collected.has("valid_virtual"), "Valid in-pack virtual hook path should be collected")
	for bad_key: String in unsafe_keys:
		t.assert_false(collected.has(bad_key), "Unsafe hook '%s' must not appear in collected paths" % bad_key)

	for bad_key: String in unsafe_keys:
		var res: Dictionary = loader.load_hook_script(manifests, "turn_schedulers", bad_key, "RefCounted")
		t.assert_false(bool(res["ok"]), "Enabled loader must reject unsafe hook '%s'" % bad_key)
		t.assert_null(res["script"], "Rejected hook '%s' must return null script" % bad_key)
		t.assert_ne(String(res["error"]), "", "Rejected hook '%s' must provide a clear error message" % bad_key)

	# Direct load_script_from_path guards as well.
	var direct_abs: Dictionary = loader.load_script_from_path("/etc/evil.gd")
	t.assert_false(bool(direct_abs["ok"]), "load_script_from_path must reject absolute OS path")
	t.assert_ne(String(direct_abs["error"]), "")

	var direct_trav: Dictionary = loader.load_script_from_path(mod_dir + "/../test_edge_outside_hook.gd")
	t.assert_false(bool(direct_trav["ok"]), "load_script_from_path must reject '..' traversal path")
	t.assert_ne(String(direct_trav["error"]), "")

	# Valid in-pack scripts still instantiate cleanly.
	var good_rel: Dictionary = loader.instantiate_hook(manifests, "turn_schedulers", "valid_rel", "RefCounted")
	t.assert_true(bool(good_rel["ok"]), "Valid relative hook inside pack dir should instantiate")
	if good_rel["instance"] != null:
		t.assert_eq(good_rel["instance"].call("ping"), "safe")

	var good_virt: Dictionary = loader.instantiate_hook(manifests, "turn_schedulers", "valid_virtual", "RefCounted")
	t.assert_true(bool(good_virt["ok"]), "Valid virtual hook inside pack dir should instantiate")

	_remove_dir_recursive(mod_dir)
	if FileAccess.file_exists(outside_script):
		DirAccess.remove_absolute(outside_script)


func _test_discover_maps_and_mods_via_dir_access_open(t: TestContext) -> void:
	var extra_pack: String = "user://test_edge_discover_pack"
	var no_maps_pack: String = "user://test_edge_no_maps_pack"
	_remove_dir_recursive(extra_pack)
	_remove_dir_recursive(no_maps_pack)
	DirAccess.make_dir_recursive_absolute(extra_pack + "/maps")
	DirAccess.make_dir_recursive_absolute(no_maps_pack)

	_write_json(extra_pack + "/manifest.json", {
		"id": "test_edge_discover_pack",
		"name": "Discover Map Pack",
		"version": "0.1.0",
		"load_order": 60,
		"dependencies": ["base"],
	})
	_write_json(extra_pack + "/maps/edge_glade.json", {
		"id": "edge_glade",
		"name": "Edge Glade",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [],
	})
	_write_json(no_maps_pack + "/manifest.json", {
		"id": "test_edge_no_maps_pack",
		"name": "Pack Without Maps Dir",
		"version": "0.1.0",
		"load_order": 61,
		"dependencies": ["base"],
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([extra_pack, no_maps_pack])
	t.assert_empty(errors, "Base pack, res://mods, and extra packs should discover and load with 0 errors")

	var manifest_ids: PackedStringArray = PackedStringArray()
	for m: ManifestDef in reg.get_manifests():
		manifest_ids.append(m.id)
	t.assert_true(manifest_ids.has("base"), "Base manifest should be loaded")
	t.assert_true(manifest_ids.has("desert_frontier"), "res://mods/desert_frontier should be discovered")
	t.assert_true(manifest_ids.has("fantasy_bestiary"), "res://mods/fantasy_bestiary should be discovered")
	t.assert_true(manifest_ids.has("test_edge_discover_pack"), "Extra pack with maps should be loaded")
	t.assert_true(manifest_ids.has("test_edge_no_maps_pack"), "Extra pack without maps dir should load cleanly")

	t.assert_not_null(reg.get_map_def("demo_skirmish"), "Base map demo_skirmish should be discovered")
	t.assert_not_null(reg.get_map_def("desert_canyon"), "Mod map desert_canyon should be discovered")
	t.assert_not_null(reg.get_map_def("highland_fortress"), "Mod map highland_fortress should be discovered")
	t.assert_not_null(reg.get_map_def("edge_glade"), "Extra pack map edge_glade should be discovered")

	_remove_dir_recursive(extra_pack)
	_remove_dir_recursive(no_maps_pack)


func _test_map_objective_validation_errors(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_bad_objectives"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir + "/maps")

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_bad_objectives",
		"name": "Bad Map Objectives Mod",
		"version": "0.1.0",
		"load_order": 72,
		"dependencies": ["base"],
	})
	var base_spawns: Array[Dictionary] = [
		{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
	]

	_write_json(mod_dir + "/maps/bad_obj_type.json", {
		"id": "bad_obj_type",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "escort" },
	})
	_write_json(mod_dir + "/maps/bad_obj_boss_missing.json", {
		"id": "bad_obj_boss_missing",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "defeat_boss", "boss_id": "" },
	})
	_write_json(mod_dir + "/maps/bad_obj_boss_unknown.json", {
		"id": "bad_obj_boss_unknown",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "defeat_boss", "boss_id": "missing_boss" },
	})
	_write_json(mod_dir + "/maps/bad_obj_turns.json", {
		"id": "bad_obj_turns",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "survive_turns", "turns": 0 },
	})
	_write_json(mod_dir + "/maps/bad_obj_seize.json", {
		"id": "bad_obj_seize",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "seize", "tile_x": 5, "tile_y": 1 },
	})
	_write_json(mod_dir + "/maps/bad_obj_seize_neg.json", {
		"id": "bad_obj_seize_neg",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "seize", "tile_x": 1, "tile_y": -1 },
	})
	_write_json(mod_dir + "/maps/boss_in_reinforcement.json", {
		"id": "boss_in_reinforcement",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"objective": { "type": "defeat_boss", "boss_id": "rein_boss" },
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "rein_boss",
						"character_id": "knight_boss",
						"faction": "enemy",
						"x": 4,
						"y": 2,
					},
				],
			},
		],
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])
	t.assert_gte(errors.size(), 5.0, "Expected validation errors for each bad objective config")

	var found_type: bool = false
	var found_boss_empty: bool = false
	var found_boss_unknown: bool = false
	var found_turns: bool = false
	var found_seize_x: bool = false
	var found_seize_y: bool = false
	var found_false_positive_reinf_boss: bool = false
	for err: String in errors:
		if err.contains("bad_obj_type") and err.contains("invalid objective type") and err.contains("escort"):
			found_type = true
		if err.contains("bad_obj_boss_missing") and err.contains("boss_id"):
			found_boss_empty = true
		if err.contains("bad_obj_boss_unknown") and err.contains("missing_boss"):
			found_boss_unknown = true
		if err.contains("bad_obj_turns") and err.contains("turns >= 1"):
			found_turns = true
		if err.contains("bad_obj_seize") and err.contains("out of bounds"):
			found_seize_x = true
		if err.contains("bad_obj_seize_neg") and err.contains("out of bounds"):
			found_seize_y = true
		if err.contains("boss_in_reinforcement"):
			found_false_positive_reinf_boss = true

	t.assert_true(found_type, "Should report invalid objective type")
	t.assert_true(found_boss_empty, "defeat_boss with empty boss_id should fail")
	t.assert_true(found_boss_unknown, "defeat_boss with unknown boss_id should fail")
	t.assert_true(found_turns, "survive_turns with turns < 1 should fail")
	t.assert_true(found_seize_x, "seize with tile_x out of bounds should fail")
	t.assert_true(found_seize_y, "seize with negative tile_y should fail")
	t.assert_false(found_false_positive_reinf_boss, "defeat_boss boss_id matching a reinforcement spawn should be valid")

	_remove_dir_recursive(mod_dir)


func _test_map_reinforcement_and_cutscene_validation_errors(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_bad_reinf_cutscene"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir + "/maps")

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_bad_reinf_cutscene",
		"name": "Bad Reinforcements & Cutscenes Mod",
		"version": "0.1.0",
		"load_order": 73,
		"dependencies": ["base"],
	})
	var base_spawns: Array[Dictionary] = [
		{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
	]

	_write_json(mod_dir + "/maps/bad_reinforcements.json", {
		"id": "bad_reinforcements",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"tiles": [
			{ "x": 5, "y": 5, "terrain": "water" },
		],
		"spawns": base_spawns,
		"reinforcements": [
			{
				"turn": 0,
				"phase": "enemy",
				"faction": "",
				"spawns": [],
			},
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 2 },
					{ "unit_id": "", "character_id": "brigand_1", "faction": "enemy", "x": 2, "y": 3 },
					{ "unit_id": "r_oob", "character_id": "brigand_1", "faction": "enemy", "x": 9, "y": 9 },
					{ "unit_id": "r_bad_char", "character_id": "no_such_char", "faction": "enemy", "x": 1, "y": 4 },
					{ "unit_id": "r_impassable", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5 },
				],
			},
			{
				"turn": 3,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r_dup", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 2 },
					{ "unit_id": "r_dup", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 3 },
				],
			},
		],
	})

	_write_json(mod_dir + "/maps/bad_cutscene.json", {
		"id": "bad_cutscene",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"intro_cutscene": [
			{ "kind": "dance", "text": "Not a documented kind." },
		],
		"outro_victory": [
			{ "kind": "narration", "text": "Valid beat." },
			{ "kind": "", "text": "Empty kind is invalid." },
		],
		"outro_defeat": [
			{ "kind": "title_card", "title": "Defeat", "subtitle": "Try again" },
		],
	})

	_write_json(mod_dir + "/maps/malformed_cutscene.json", {
		"id": "malformed_cutscene",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"intro_cutscene": [
			{ "kind": "narration", "text": "Valid beat." },
			"not an object beat",
			42,
		],
		"outro_victory": [
			{ "kind": "dialogue", "speaker": "Rowan", "text": "Valid." },
		],
		"outro_defeat": [
			{ "kind": "narration", "text": "Valid." },
		],
	})

	_write_json(mod_dir + "/maps/duplicate_tiles.json", {
		"id": "duplicate_tiles",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [
			{ "x": 2, "y": 2, "terrain": "forest" },
			{ "x": 2, "y": 2, "terrain": "plains" },
			{ "x": 0, "y": 0, "terrain": "road" },
		],
		"spawns": base_spawns,
	})

	_write_json(mod_dir + "/maps/valid_presentation_map.json", {
		"id": "valid_presentation_map",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [],
		"spawns": base_spawns,
		"backdrop_id": "missing_asset_backdrop_ok",
		"objective": { "type": "rout" },
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "valid_reinf_1",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 4,
						"y": 2,
					},
				],
			},
		],
		"intro_cutscene": [
			{
				"kind": "dialogue",
				"speaker": "Rowan",
				"portrait_id": "portrait_missing_ok",
				"side": "left",
				"text": "Missing assets must not fail validation.",
				"background": "missing_asset_backdrop_ok",
				"unknown_extra_key": "ignored",
			},
			{ "kind": "narration", "text": "Narration with default speaker." },
		],
		"outro_victory": [
			{ "kind": "title_card", "title": "Victory", "subtitle": "The crossing holds" },
		],
		"outro_defeat": [
			{ "kind": "dialogue", "speaker": "Captain Vael", "text": "Too late." },
		],
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])
	t.assert_gt(float(errors.size()), 0.0, "Bad reinforcements and cutscenes should produce validation errors")

	var found_turn: bool = false
	var found_faction: bool = false
	var found_empty_spawns: bool = false
	var found_dup_top: bool = false
	var found_empty_uid: bool = false
	var found_oob: bool = false
	var found_dup_reinf: bool = false
	var found_bad_char: bool = false
	var found_impassable: bool = false
	var found_bad_kind: bool = false
	var found_empty_kind: bool = false
	var found_malformed_string: bool = false
	var found_malformed_number: bool = false
	var found_dup_tile: bool = false
	var found_false_positive_valid: bool = false
	for err: String in errors:
		if err.contains("bad_reinforcements") and err.contains("entry 0") and err.contains("turn"):
			found_turn = true
		if err.contains("bad_reinforcements") and err.contains("entry 0") and err.contains("faction"):
			found_faction = true
		if err.contains("bad_reinforcements") and err.contains("entry 0") and err.contains("at least one spawn"):
			found_empty_spawns = true
		if err.contains("bad_reinforcements") and err.contains("duplicate unit_id 'e_1'"):
			found_dup_top = true
		if err.contains("bad_reinforcements") and err.contains("empty unit_id"):
			found_empty_uid = true
		if err.contains("bad_reinforcements") and err.contains("r_oob") and err.contains("out of bounds"):
			found_oob = true
		if err.contains("bad_reinforcements") and err.contains("duplicate unit_id 'r_dup'"):
			found_dup_reinf = true
		if err.contains("bad_reinforcements") and err.contains("r_bad_char") and err.contains("unknown character_id"):
			found_bad_char = true
		if err.contains("bad_reinforcements") and err.contains("r_impassable") and err.contains("impassable terrain") and err.contains("water"):
			found_impassable = true
		if err.contains("bad_cutscene") and err.contains("invalid kind 'dance'"):
			found_bad_kind = true
		if err.contains("bad_cutscene") and err.contains("invalid kind ''"):
			found_empty_kind = true
		if err.contains("malformed_cutscene") and err.contains("intro_cutscene beat 1") and err.contains("must be an object"):
			found_malformed_string = true
		if err.contains("malformed_cutscene") and err.contains("intro_cutscene beat 2") and err.contains("must be an object"):
			found_malformed_number = true
		if err.contains("duplicate_tiles") and err.contains("duplicate tile coordinate (2, 2)"):
			found_dup_tile = true
		if err.contains("valid_presentation_map"):
			found_false_positive_valid = true

	t.assert_true(found_turn, "Reinforcement turn < 1 should be reported")
	t.assert_true(found_faction, "Reinforcement empty faction should be reported")
	t.assert_true(found_empty_spawns, "Reinforcement with empty spawns should be reported")
	t.assert_true(found_dup_top, "Reinforcement unit_id colliding with top-level spawn should be reported")
	t.assert_true(found_empty_uid, "Empty reinforcement unit_id should be reported")
	t.assert_true(found_oob, "Out-of-bounds reinforcement spawn should be reported")
	t.assert_true(found_dup_reinf, "Duplicate reinforcement unit_id should be reported")
	t.assert_true(found_bad_char, "Unknown reinforcement character_id should be reported")
	t.assert_true(found_impassable, "Reinforcement on impassable terrain should be reported")
	t.assert_true(found_bad_kind, "Unknown cutscene kind should be reported")
	t.assert_true(found_empty_kind, "Empty cutscene kind should be reported")
	t.assert_true(found_malformed_string, "String cutscene beat should be reported")
	t.assert_true(found_malformed_number, "Numeric cutscene beat should be reported")
	t.assert_true(found_dup_tile, "Duplicate map tile coordinates should be reported")
	t.assert_false(found_false_positive_valid, "Valid map with missing assets and unknown beat keys must not error")

	_remove_dir_recursive(mod_dir)


func _test_duplicate_spawn_coords_and_reinforcement_phase_errors(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_dup_spawn_and_phase"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir + "/maps")

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_dup_spawn_and_phase",
		"name": "Duplicate Spawn Coords & Reinforcement Phase Mod",
		"version": "0.1.0",
		"load_order": 74,
		"dependencies": ["base"],
	})

	_write_json(mod_dir + "/maps/dup_spawn_coords.json", {
		"id": "dup_spawn_coords",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "p_2", "character_id": "lyra", "faction": "player", "x": 2, "y": 2 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
		],
	})

	_write_json(mod_dir + "/maps/bad_rein_phase.json", {
		"id": "bad_rein_phase",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
		],
		"reinforcements": [
			{
				"turn": 2,
				"phase": "rogue_faction",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r_1", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5 },
				],
			},
		],
	})

	_write_json(mod_dir + "/maps/valid_rein_phase.json", {
		"id": "valid_rein_phase",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
			{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 4, "y": 4 },
		],
		"reinforcements": [
			{
				"turn": 2,
				"phase": "",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r_any_phase", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5 },
				],
			},
			{
				"turn": 3,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r_enemy_phase", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 4 },
				],
			},
		],
	})

	_write_json(mod_dir + "/maps/empty_factions_phase_ok.json", {
		"id": "empty_factions_phase_ok",
		"width": 6,
		"height": 6,
		"default_terrain": "plains",
		"factions": [],
		"tiles": [],
		"spawns": [
			{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		],
		"reinforcements": [
			{
				"turn": 2,
				"phase": "custom_phase",
				"faction": "enemy",
				"spawns": [
					{ "unit_id": "r_custom", "character_id": "brigand_1", "faction": "enemy", "x": 5, "y": 5 },
				],
			},
		],
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])

	var found_dup_spawn: bool = false
	var found_bad_phase: bool = false
	var false_positive_valid: bool = false
	var false_positive_empty_factions: bool = false
	for err: String in errors:
		if err.contains("dup_spawn_coords") and err.contains("duplicate spawn coordinate (2, 2)"):
			found_dup_spawn = true
		if err.contains("bad_rein_phase") and err.contains("unknown phase 'rogue_faction'"):
			found_bad_phase = true
		if err.contains("valid_rein_phase"):
			false_positive_valid = true
		if err.contains("empty_factions_phase_ok"):
			false_positive_empty_factions = true

	t.assert_true(found_dup_spawn, "Duplicate top-level spawn coordinates should fail validation")
	t.assert_true(found_bad_phase, "Reinforcement phase not in map factions should fail validation")
	t.assert_false(false_positive_valid, "Empty or valid faction reinforcement phases should pass validation")
	t.assert_false(false_positive_empty_factions, "Empty map factions list should skip reinforcement phase membership check")

	_remove_dir_recursive(mod_dir)


func _test_seize_objective_impassable_tile_error(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_seize_impassable"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir + "/maps")

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_seize_impassable",
		"name": "Seize Impassable Tile Mod",
		"version": "0.1.0",
		"load_order": 75,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/terrains.json", {
		"void_chasm": {
			"id": "void_chasm",
			"name": "Void Chasm",
			"avoid": 0,
			"def": 0,
			"res": 0,
			"heal_pct": 0,
			"move_cost": {
				"infantry": -1,
				"cavalry": -1,
				"armored": -1,
				"flier": -1,
			},
			"color": "#111111",
		},
	})
	var base_spawns: Array[Dictionary] = [
		{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
	]

	_write_json(mod_dir + "/maps/seize_on_void.json", {
		"id": "seize_on_void",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [
			{ "x": 4, "y": 2, "terrain": "void_chasm" },
		],
		"spawns": base_spawns,
		"objective": { "type": "seize", "tile_x": 4, "tile_y": 2 },
	})
	_write_json(mod_dir + "/maps/seize_on_water_ok.json", {
		"id": "seize_on_water_ok",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [
			{ "x": 4, "y": 2, "terrain": "water" },
		],
		"spawns": base_spawns,
		"objective": { "type": "seize", "tile_x": 4, "tile_y": 2 },
	})
	_write_json(mod_dir + "/maps/seize_on_fort_ok.json", {
		"id": "seize_on_fort_ok",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"tiles": [
			{ "x": 4, "y": 2, "terrain": "fort" },
		],
		"spawns": base_spawns,
		"objective": { "type": "seize", "tile_x": 4, "tile_y": 2 },
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])

	var found_void_error: bool = false
	var false_positive_water: bool = false
	var false_positive_fort: bool = false
	for err: String in errors:
		if err.contains("seize_on_void") and err.contains("impassable terrain") and err.contains("void_chasm"):
			found_void_error = true
		if err.contains("seize_on_water_ok"):
			false_positive_water = true
		if err.contains("seize_on_fort_ok"):
			false_positive_fort = true

	t.assert_true(found_void_error, "Seize tile on completely impassable terrain should fail validation")
	t.assert_false(false_positive_water, "Seize tile passable by fliers (water) should remain valid")
	t.assert_false(false_positive_fort, "Seize tile on fort should remain valid")

	_remove_dir_recursive(mod_dir)


func _test_reinforcement_spawn_passability_validation(t: TestContext) -> void:
	var bad_dir: String = "user://test_edge_rein_impassable"
	var good_dir: String = "user://test_edge_rein_passable"
	_remove_dir_recursive(bad_dir)
	_remove_dir_recursive(good_dir)
	DirAccess.make_dir_recursive_absolute(bad_dir + "/maps")
	DirAccess.make_dir_recursive_absolute(good_dir + "/maps")

	_write_json(bad_dir + "/manifest.json", {
		"id": "test_edge_rein_impassable",
		"name": "Impassable Reinforcement Spawn Mod",
		"version": "0.1.0",
		"load_order": 78,
		"dependencies": ["base"],
	})
	var base_spawns: Array[Dictionary] = [
		{ "unit_id": "p_1", "character_id": "rowan", "faction": "player", "x": 1, "y": 1 },
		{ "unit_id": "e_1", "character_id": "brigand_1", "faction": "enemy", "x": 3, "y": 1 },
	]
	_write_json(bad_dir + "/maps/bad_rein_water.json", {
		"id": "bad_rein_water",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [
			{ "x": 4, "y": 2, "terrain": "water" },
		],
		"spawns": base_spawns,
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "r_water_inf",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 4,
						"y": 2,
					},
				],
			},
		],
	})

	var bad_reg: DataRegistry = DataRegistry.new()
	var bad_errors: Array[String] = bad_reg.load_all([bad_dir])
	t.assert_gt(float(bad_errors.size()), 0.0, "Reinforcement on water for infantry should fail validation")
	var found_impassable_reinforcement: bool = false
	for err: String in bad_errors:
		if (
			err.contains("bad_rein_water")
			and err.contains("reinforcement spawn")
			and err.contains("r_water_inf")
			and err.contains("impassable terrain")
			and err.contains("water")
			and err.contains("infantry")
		):
			found_impassable_reinforcement = true
	t.assert_true(
		found_impassable_reinforcement,
		"Error should clearly identify map, reinforcement spawn, movement type, and impassable terrain"
	)

	_write_json(good_dir + "/manifest.json", {
		"id": "test_edge_rein_passable",
		"name": "Passable Reinforcement Spawn Mod",
		"version": "0.1.0",
		"load_order": 79,
		"dependencies": ["base"],
	})
	_write_json(good_dir + "/maps/good_rein_passable.json", {
		"id": "good_rein_passable",
		"width": 5,
		"height": 4,
		"default_terrain": "plains",
		"factions": ["player", "enemy"],
		"tiles": [
			{ "x": 4, "y": 2, "terrain": "water" },
		],
		"spawns": base_spawns,
		"reinforcements": [
			{
				"turn": 2,
				"phase": "enemy",
				"faction": "enemy",
				"spawns": [
					{
						"unit_id": "r_plains_inf",
						"character_id": "brigand_1",
						"faction": "enemy",
						"x": 2,
						"y": 2,
					},
					{
						"unit_id": "r_water_flier",
						"character_id": "vexis",
						"faction": "enemy",
						"x": 4,
						"y": 2,
					},
				],
			},
		],
	})

	var good_reg: DataRegistry = DataRegistry.new()
	var good_errors: Array[String] = good_reg.load_all([good_dir])
	t.assert_empty(
		good_errors,
		"Passable reinforcement spawns (infantry on plains, flier on water) should produce zero errors"
	)
	var good_map: MapDef = good_reg.get_map_def("good_rein_passable")
	t.assert_not_null(good_map, "Valid map with passable reinforcement spawns should load")
	if good_map != null:
		t.assert_eq(good_map.reinforcements.size(), 1)
		var good_spawns: Array = good_map.reinforcements[0].get("spawns", []) as Array
		t.assert_eq(good_spawns.size(), 2)

	_remove_dir_recursive(bad_dir)
	_remove_dir_recursive(good_dir)


func _test_consumable_effect_type_validation_errors(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_consumable_effect"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir)

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_consumable_effect",
		"name": "Consumable Effect Validation Mod",
		"version": "0.1.0",
		"load_order": 76,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/items.json", {
		"mystery_potion": {
			"id": "mystery_potion",
			"name": "Mystery Potion",
			"item_type": "consumable",
			"max_uses": 2,
			"effect": { "type": "teleport_self", "amount": 5 },
		},
		"blank_effect_potion": {
			"id": "blank_effect_potion",
			"name": "Blank Effect Potion",
			"item_type": "consumable",
			"max_uses": 1,
			"effect": { "type": "" },
		},
		"valid_tonic": {
			"id": "valid_tonic",
			"name": "Valid Tonic",
			"item_type": "consumable",
			"max_uses": 3,
			"effect": { "type": "heal_hp", "amount": 15 },
		},
		"empty_effect_consumable": {
			"id": "empty_effect_consumable",
			"name": "Empty Effect Consumable",
			"item_type": "consumable",
			"max_uses": 1,
			"effect": {},
		},
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])

	var found_mystery: bool = false
	var found_blank: bool = false
	var false_positive_valid: bool = false
	var false_positive_empty: bool = false
	for err: String in errors:
		if err.contains("mystery_potion") and err.contains("teleport_self"):
			found_mystery = true
		if err.contains("blank_effect_potion") and err.contains("unsupported consumable effect type"):
			found_blank = true
		if err.contains("valid_tonic"):
			false_positive_valid = true
		if err.contains("empty_effect_consumable"):
			false_positive_empty = true

	t.assert_true(found_mystery, "Unsupported consumable effect.type should fail validation")
	t.assert_true(found_blank, "Empty consumable effect.type should fail validation")
	t.assert_false(false_positive_valid, "Supported consumable effect.type 'heal_hp' should pass")
	t.assert_false(false_positive_empty, "Consumable with empty effect dict should not fail")

	_remove_dir_recursive(mod_dir)


func _test_skill_conditions_and_effects_sanity_errors(t: TestContext) -> void:
	var mod_dir: String = "user://test_edge_skill_sanity"
	_remove_dir_recursive(mod_dir)
	DirAccess.make_dir_recursive_absolute(mod_dir)

	_write_json(mod_dir + "/manifest.json", {
		"id": "test_edge_skill_sanity",
		"name": "Skill Conditions & Effects Sanity Mod",
		"version": "0.1.0",
		"load_order": 77,
		"dependencies": ["base"],
	})
	_write_json(mod_dir + "/skills.json", {
		"bad_cond_type_skill": {
			"id": "bad_cond_type_skill",
			"name": "Bad Condition Type",
			"trigger": "on_forecast",
			"conditions": [{ "type": "is_raining" }],
			"effects": [{ "stat": "hit", "op": "add", "value": 5 }],
		},
		"empty_cond_val_skill": {
			"id": "empty_cond_val_skill",
			"name": "Empty Condition Value",
			"trigger": "on_attack",
			"conditions": [{ "type": "terrain_is", "value": "" }],
			"effects": [{ "stat": "atk", "op": "add", "value": 2 }],
		},
		"missing_stat_skill": {
			"id": "missing_stat_skill",
			"name": "Missing Stat Skill",
			"trigger": "on_attack",
			"conditions": [{ "type": "is_attacker" }],
			"effects": [{ "op": "add", "value": 3 }],
		},
		"missing_op_skill": {
			"id": "missing_op_skill",
			"name": "Missing Op Skill",
			"trigger": "on_defend",
			"conditions": [{ "type": "is_defender" }],
			"effects": [{ "stat": "def", "value": 2 }],
		},
		"unknown_op_skill": {
			"id": "unknown_op_skill",
			"name": "Unknown Op Skill",
			"trigger": "on_forecast",
			"conditions": [],
			"effects": [{ "stat": "crit", "op": "divide", "value": 2 }],
		},
		"non_object_entries_skill": {
			"id": "non_object_entries_skill",
			"name": "Non Object Entries",
			"trigger": "on_attack",
			"conditions": ["not_an_object"],
			"effects": [123],
		},
		"valid_multi_op_skill": {
			"id": "valid_multi_op_skill",
			"name": "Valid Multi Op",
			"trigger": "on_forecast",
			"conditions": [
				{ "type": "is_attacker" },
				{ "type": "hp_pct_gte", "value": 0.5 },
				{ "type": "weapon_category_is", "value": "sword" },
				{ "type": "target_has_tag", "value": "armored" },
			],
			"effects": [
				{ "stat": "atk", "op": "add", "value": 2 },
				{ "stat": "hit", "op": "mul", "value": 1.1 },
				{ "stat": "crit", "op": "override", "value": 50 },
			],
		},
	})

	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all([mod_dir])

	var found_bad_cond_type: bool = false
	var found_empty_cond_val: bool = false
	var found_missing_stat: bool = false
	var found_missing_op: bool = false
	var found_unknown_op: bool = false
	var found_non_obj_cond: bool = false
	var found_non_obj_eff: bool = false
	var false_positive_valid: bool = false
	for err: String in errors:
		if err.contains("bad_cond_type_skill") and err.contains("is_raining"):
			found_bad_cond_type = true
		if err.contains("empty_cond_val_skill") and err.contains("terrain_is"):
			found_empty_cond_val = true
		if err.contains("missing_stat_skill") and err.contains("missing required 'stat'"):
			found_missing_stat = true
		if err.contains("missing_op_skill") and err.contains("missing required 'op'"):
			found_missing_op = true
		if err.contains("unknown_op_skill") and err.contains("unsupported op 'divide'"):
			found_unknown_op = true
		if err.contains("non_object_entries_skill") and err.contains("condition 0 must be an object"):
			found_non_obj_cond = true
		if err.contains("non_object_entries_skill") and err.contains("effect 0 must be an object"):
			found_non_obj_eff = true
		if err.contains("valid_multi_op_skill"):
			false_positive_valid = true

	t.assert_true(found_bad_cond_type, "Unknown skill condition type should fail validation")
	t.assert_true(found_empty_cond_val, "terrain_is condition with empty value should fail validation")
	t.assert_true(found_missing_stat, "Skill effect missing 'stat' should fail validation")
	t.assert_true(found_missing_op, "Skill effect missing 'op' should fail validation")
	t.assert_true(found_unknown_op, "Skill effect with unknown 'op' should fail validation")
	t.assert_true(found_non_obj_cond, "Non-object skill condition entry should fail validation")
	t.assert_true(found_non_obj_eff, "Non-object skill effect entry should fail validation")
	t.assert_false(false_positive_valid, "Valid skill with add/mul/override ops and valid conditions should pass")

	_remove_dir_recursive(mod_dir)


func _write_json(path: String, data: Variant) -> void:
	_write_text(path, JSON.stringify(data, "  "))


func _write_text(path: String, content: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()


func _remove_dir_recursive(dir_path: String) -> void:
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
