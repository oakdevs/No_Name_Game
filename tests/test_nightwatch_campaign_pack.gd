extends RefCounted
## Headless verification suite for the Nightwatch Campaign dark/fog-of-war mod pack:
## manifest/registration, fog_of_war map parsing, class/character/item/skill
## cross-references, declarative skills through ModifierEngine, item icons,
## map objectives/cutscenes/spawns/reinforcements, and BattleState setup with fog.

const PACK_DIR: String = "res://mods/nightwatch_campaign"
const MAP_IDS: Array[String] = ["dusk_marsh", "shadow_citadel"]
const EXPECTED_CLASS_IDS: Array[String] = ["night_ranger", "lantern_warden", "veil_queen", "rogue"]
const EXPECTED_CHARACTER_IDS: Array[String] = ["seren", "draven", "veil_queen", "corvin", "neris"]
const EXPECTED_SKILL_IDS: Array[String] = ["night_stalker", "lantern_ward", "veil_curse", "shadow_step", "quick_exit", "side_cut", "wisplight"]
const SUPPORTED_CONDITIONS: Array[String] = [
	"is_attacker", "is_defender", "hp_pct_lte", "hp_pct_gte", "terrain_is",
	"weapon_category_is", "target_has_tag", "adjacent_ally_count_gte",
]
const SUPPORTED_EFFECT_STATS: Array[String] = [
	"atk", "def", "res", "hit", "avoid", "crit", "crit_avoid",
	"attack_speed", "damage_out", "damage_in", "heal_hp", "heal_pct", "job_xp", "step_back",
]
const VALID_PORTRAIT_IDS: Array[String] = [
	"portrait_seren", "portrait_draven", "portrait_veil_queen", "portrait_corvin",
	"portrait_rowan", "portrait_lyra", "portrait_maren", "portrait_neris",
]

## id -> expected { item_type, weapon_category, damage_type, might, hit, crit, weight,
##                  min_range, max_range, max_uses, granted_skills, effective_against }
const EXPECTED_ITEMS: Dictionary = {
	"moonlit_bow": {
		"item_type": "weapon", "weapon_category": "bow", "damage_type": "physical",
		"might": 7, "hit": 90, "crit": 15, "weight": 5, "min_range": 1, "max_range": 2,
		"max_uses": 30, "granted_skills": ["night_stalker"], "effective_against": [],
	},
	"lantern_spear": {
		"item_type": "weapon", "weapon_category": "lance", "damage_type": "physical",
		"might": 8, "hit": 85, "crit": 5, "weight": 7, "min_range": 1, "max_range": 1,
		"max_uses": 30, "granted_skills": [], "effective_against": [],
	},
	"dusk_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 9, "hit": 80, "crit": 5, "weight": 7, "min_range": 1, "max_range": 2,
		"max_uses": -1, "granted_skills": ["veil_curse"], "effective_against": [],
	},
	"starlight_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 7, "hit": 95, "crit": 5, "weight": 4, "min_range": 1, "max_range": 2,
		"max_uses": 25, "granted_skills": [], "effective_against": ["undead"],
	},
	"witch_lantern": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 5, "hit": 85, "crit": 0, "weight": 3, "min_range": 1, "max_range": 2,
		"max_uses": 25, "granted_skills": [], "effective_against": [],
		"category_icon": true,
	},
	"shadow_cloak": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": -1, "granted_skills": ["shadow_step"],
	},
	"moon_herb": {
		"item_type": "consumable", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": 3, "granted_skills": [], "heal_amount": 14,
	},
}

## map_id -> expected { width, height, objective_type, boss_id, player_count, enemy_count,
##                      reinforcement_turns }
const EXPECTED_MAPS: Dictionary = {
	"dusk_marsh": {
		"width": 18, "height": 14, "objective_type": "defeat_boss", "boss_id": "marsh_boss",
		"player_count": 5, "enemy_count": 7, "reinforcement_turns": [2, 3],
	},
	"shadow_citadel": {
		"width": 20, "height": 16, "objective_type": "defeat_boss", "boss_id": "citadel_veil_queen",
		"player_count": 5, "enemy_count": 8, "reinforcement_turns": [2, 3],
	},
}


func run_tests(t: TestContext) -> void:
	t.run_case("pack_files_parse_and_manifest_registers", func() -> void: _test_manifest_and_files(t))
	t.run_case("all_packs_load_zero_errors_and_nightwatch_registered", func() -> void: _test_clean_load(t))
	t.run_case("new_items_schema_weights_uses_and_granted_skills", func() -> void: _test_items(t))
	t.run_case("icons_exist_loadable_non_empty_and_iconlibrary_resolves", func() -> void: _test_icons(t))
	t.run_case("skills_valid_wired_and_evaluate_through_modifier_engine", func() -> void: _test_skills(t))
	t.run_case("characters_spawn_with_starting_equipment_and_skills", func() -> void: _test_characters(t))
	t.run_case("maps_fog_of_war_objectives_cutscenes_and_boss", func() -> void: _test_maps_contract(t))
	t.run_case("maps_spawns_reinforcements_passable_unique_and_bounded", func() -> void: _test_maps_spawns(t))
	t.run_case("battle_setup_fog_and_objective_summaries", func() -> void: _test_battle_setup(t))
	t.run_case("reinforcements_arrive_on_schedule", func() -> void: _test_reinforcement_schedule(t))


func _test_manifest_and_files(t: TestContext) -> void:
	for rel_path: String in [
		"manifest.json", "classes.json", "characters.json", "items.json", "skills.json",
		"maps/dusk_marsh.json", "maps/shadow_citadel.json",
	]:
		var abs_path: String = ProjectSettings.globalize_path(PACK_DIR + "/" + rel_path)
		t.assert_true(FileAccess.file_exists(abs_path), "Missing pack file: " + rel_path)
		var parsed: Variant = _read_json(PACK_DIR + "/" + rel_path)
		t.assert_true(parsed is Dictionary, "JSON root must be an object: " + rel_path)

	var manifest: Dictionary = _read_json(PACK_DIR + "/manifest.json") as Dictionary
	t.assert_eq(String(manifest.get("id", "")), "nightwatch_campaign")
	t.assert_eq(String(manifest.get("name", "")), "Nightwatch Campaign")
	t.assert_eq(String(manifest.get("version", "")), "0.1.0")
	t.assert_eq(int(manifest.get("load_order", -1)), 50)
	var deps: Variant = manifest.get("dependencies", [])
	t.assert_true(deps is Array and (deps as Array).size() == 1 and String((deps as Array)[0]) == "base",
		"dependencies must be ['base']")
	var hooks: Variant = manifest.get("script_hooks", {})
	t.assert_true(hooks is Dictionary, "script_hooks must be an object")
	if hooks is Dictionary:
		var hooks_dict: Dictionary = hooks as Dictionary
		for key: String in ["turn_schedulers", "combat_presenters", "ai_profiles"]:
			t.assert_true(hooks_dict.has(key), "script_hooks missing " + key)
			var bucket: Variant = hooks_dict.get(key, null)
			t.assert_true(bucket is Dictionary and (bucket as Dictionary).is_empty(),
				"script_hooks.%s must be empty" % key)

	var items_root: Dictionary = _read_json(PACK_DIR + "/items.json") as Dictionary
	t.assert_eq(items_root.size(), EXPECTED_ITEMS.size(), "Expected exactly 7 new Nightwatch items")
	var skills_root: Dictionary = _read_json(PACK_DIR + "/skills.json") as Dictionary
	t.assert_eq(skills_root.size(), EXPECTED_SKILL_IDS.size(), "Expected exactly 7 new Nightwatch skills")
	var classes_root: Dictionary = _read_json(PACK_DIR + "/classes.json") as Dictionary
	t.assert_eq(classes_root.size(), EXPECTED_CLASS_IDS.size(), "Expected exactly 4 Nightwatch classes")
	var chars_root: Dictionary = _read_json(PACK_DIR + "/characters.json") as Dictionary
	t.assert_eq(chars_root.size(), EXPECTED_CHARACTER_IDS.size(), "Expected exactly 5 Nightwatch characters")


func _test_clean_load(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs (base + mods) should load with zero errors")

	var found_manifest: ManifestDef = null
	for m: ManifestDef in reg.get_manifests():
		if m.id == "nightwatch_campaign":
			found_manifest = m
			break
	t.assert_not_null(found_manifest, "nightwatch_campaign manifest must be registered")
	if found_manifest != null:
		t.assert_eq(found_manifest.name, "Nightwatch Campaign")
		t.assert_eq(found_manifest.version, "0.1.0")
		t.assert_eq(found_manifest.load_order, 50)
		t.assert_true(found_manifest.dependencies.has("base"), "nightwatch_campaign must depend on base")
		for hook_key: String in ["turn_schedulers", "combat_presenters", "ai_profiles"]:
			var hook_map: Dictionary = found_manifest.script_hooks.get(hook_key, {}) as Dictionary
			t.assert_empty(hook_map, "nightwatch_campaign script_hooks['%s'] must be empty" % hook_key)

	for class_id: String in EXPECTED_CLASS_IDS:
		t.assert_not_null(reg.get_class_def(class_id), "Class '%s' should be registered" % class_id)
	for char_id: String in EXPECTED_CHARACTER_IDS:
		t.assert_not_null(reg.get_character_def(char_id), "Character '%s' should be registered" % char_id)
	for item_id: String in EXPECTED_ITEMS.keys():
		t.assert_not_null(reg.get_item_def(item_id), "Item '%s' should be registered" % item_id)
	for skill_id: String in EXPECTED_SKILL_IDS:
		t.assert_not_null(reg.get_skill_def(skill_id), "Skill '%s' should be registered" % skill_id)
	var map_ids: PackedStringArray = reg.list_ids("maps")
	for map_id: String in MAP_IDS:
		t.assert_true(map_ids.has(map_id), "Map '%s' should be registered" % map_id)
		t.assert_not_null(reg.get_map_def(map_id), "Map '%s' should hydrate" % map_id)


func _test_items(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)
	var raw_items: Dictionary = _read_json(PACK_DIR + "/items.json") as Dictionary

	for key: Variant in EXPECTED_ITEMS.keys():
		var item_id: String = String(key)
		var exp: Dictionary = EXPECTED_ITEMS[item_id] as Dictionary
		var raw: Dictionary = raw_items.get(item_id, {}) as Dictionary
		t.assert_true(not raw.is_empty(), "Raw item JSON missing for " + item_id)
		for req_key: String in ["id", "name", "item_type", "weight", "max_uses"]:
			t.assert_true(raw.has(req_key), "Item '%s' missing required field '%s'" % [item_id, req_key])
		var item: ItemDef = reg.get_item_def(item_id)
		t.assert_not_null(item, "Missing item " + item_id)
		if item == null:
			continue

		var expected_type: String = String(exp["item_type"])
		t.assert_eq(item.id, item_id)
		t.assert_true(item.name.strip_edges() != "", "Item '%s' needs a name" % item_id)
		t.assert_eq(item.item_type, expected_type, "item_type mismatch for " + item_id)
		t.assert_eq(item.weapon_category, String(exp["weapon_category"]), "weapon_category mismatch for " + item_id)
		t.assert_eq(item.max_uses, int(exp["max_uses"]), "max_uses mismatch for " + item_id)
		t.assert_eq(item.weight, int(exp["weight"]), "weight mismatch for " + item_id)
		t.assert_gt(float(item.weight), 0.0, "Item '%s' must have positive weight" % item_id)

		if expected_type == "weapon":
			t.assert_true(item.is_weapon())
			for req_w: String in ["weapon_category", "damage_type", "might", "hit", "crit",
				"min_range", "max_range", "effective_against", "stat_bonuses", "granted_skills"]:
				t.assert_true(raw.has(req_w), "Weapon '%s' missing field '%s'" % [item_id, req_w])
			t.assert_eq(item.damage_type, String(exp["damage_type"]), "damage_type mismatch for " + item_id)
			t.assert_eq(item.might, int(exp["might"]), "might mismatch for " + item_id)
			t.assert_eq(item.hit, int(exp["hit"]), "hit mismatch for " + item_id)
			t.assert_eq(item.crit, int(exp["crit"]), "crit mismatch for " + item_id)
			t.assert_eq(item.min_range, int(exp["min_range"]), "min_range mismatch for " + item_id)
			t.assert_eq(item.max_range, int(exp["max_range"]), "max_range mismatch for " + item_id)
			t.assert_lte(item.min_range, item.max_range, "min_range > max_range for " + item_id)
			t.assert_gte(item.min_range, 1, "min_range must be >= 1 for " + item_id)
			t.assert_lte(item.max_range, 3, "max_range unexpectedly high for " + item_id)
			if item_id == "dusk_tome":
				t.assert_eq(item.max_uses, -1, "Boss tome dusk_tome should have infinite uses")
			else:
				t.assert_gt(float(item.max_uses), 0.0, "Weapon '%s' must have finite positive uses" % item_id)
				t.assert_gte(float(item.max_uses), 20.0, "Weapon '%s' uses too low" % item_id)
			t.assert_gt(float(item.might), 0.0, "Weapon '%s' must have positive might" % item_id)
			t.assert_true(item.effective_against == (exp["effective_against"] as Array),
				"effective_against mismatch for " + item_id)
		elif expected_type == "accessory":
			t.assert_true(item.is_accessory())
			t.assert_eq(item.max_uses, -1, "Accessory '%s' must have infinite uses" % item_id)
			t.assert_eq(item.stat_bonuses.size(), 2, "Accessory '%s' should grant two stat bonuses" % item_id)
			t.assert_true(item.stat_bonuses.has("def") and item.stat_bonuses.has("spd"),
				"Accessory '%s' should grant def and spd" % item_id)
		elif expected_type == "consumable":
			t.assert_true(item.is_consumable())
			t.assert_eq(String(item.effect.get("type", "")), "heal_hp", "Consumable '%s' effect type" % item_id)
			t.assert_eq(int(item.effect.get("amount", 0)), int(exp["heal_amount"]),
				"Consumable '%s' heal amount" % item_id)
			t.assert_eq(item.max_uses, 3, "Moon herb should have 3 uses")

		var expected_skills: Array = exp["granted_skills"] as Array
		t.assert_eq(item.granted_skills.size(), expected_skills.size(),
			"granted_skills count mismatch for " + item_id)
		for skill_id: String in item.granted_skills:
			t.assert_true(expected_skills.has(skill_id), "Unexpected granted skill '%s' on %s" % [skill_id, item_id])
			t.assert_not_null(reg.get_skill_def(skill_id),
				"Item '%s' granted skill '%s' must resolve" % [item_id, skill_id])

	# starlight_tome effectiveness should target a real tag present on a registered class.
	var starlight: ItemDef = reg.get_item_def("starlight_tome")
	t.assert_not_null(starlight)
	if starlight != null:
		t.assert_true(starlight.effective_against.has("undead"), "starlight_tome should be effective vs undead")
		var undead_tag_found: bool = false
		var undead_class: ClassDef = reg.get_class_def("skeleton_warrior")
		if undead_class != null and undead_class.tags.has("undead"):
			undead_tag_found = true
		t.assert_true(undead_tag_found, "At least one registered class should carry the 'undead' tag")
		t.assert_eq(starlight.damage_type, "magical", "starlight_tome must deal magical damage")
		t.assert_gte(float(starlight.hit), 90.0, "starlight_tome should be accurate")


func _test_icons(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for key: Variant in EXPECTED_ITEMS.keys():
		var item_id: String = String(key)
		# Without a picture of its own yet: the icon of its category stands in.
		if bool((EXPECTED_ITEMS[item_id] as Dictionary).get("category_icon", false)):
			t.assert_not_null(IconLibrary.get_item_icon(reg.get_item_def(item_id)), "Category icon for " + item_id)
			continue
		var icon_res_path: String = "res://assets/icons/icon_%s.png" % item_id
		var abs_path: String = ProjectSettings.globalize_path(icon_res_path)
		t.assert_true(FileAccess.file_exists(abs_path), "Missing icon file for " + item_id)
		t.assert_true(FileAccess.file_exists(abs_path + ".import"), "Missing .import for icon " + item_id)
		if not FileAccess.file_exists(abs_path):
			continue
		var img: Image = Image.load_from_file(abs_path)
		t.assert_not_null(img, "Icon failed to load for " + item_id)
		if img == null:
			continue
		t.assert_false(img.is_empty(), "Icon image empty for " + item_id)
		t.assert_eq(img.get_width(), 256, "Icon width should be 256 for " + item_id)
		t.assert_eq(img.get_height(), 256, "Icon height should be 256 for " + item_id)
		var used_rect: Rect2i = img.get_used_rect()
		t.assert_gte(float(used_rect.size.x), 96.0, "Icon content too narrow for " + item_id)
		t.assert_gte(float(used_rect.size.y), 96.0, "Icon content too short for " + item_id)
		# Verify transparency exists (icons are transparent PNGs, not opaque squares).
		var corner: Color = img.get_pixel(0, 0)
		t.assert_lt(corner.a, 0.5, "Icon corner should be transparent for " + item_id)
		var item: ItemDef = reg.get_item_def(item_id)
		var tex: Texture2D = IconLibrary.get_item_icon(item)
		t.assert_not_null(tex, "IconLibrary should resolve icon texture for " + item_id)
		if tex != null:
			t.assert_eq(String(tex.resource_path), icon_res_path,
				"Direct item icon should be preferred for " + item_id)


func _test_skills(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for skill_id: String in EXPECTED_SKILL_IDS:
		var skill: SkillDef = reg.get_skill_def(skill_id)
		t.assert_not_null(skill, "Missing skill " + skill_id)
		if skill == null:
			continue
		t.assert_eq(skill.id, skill_id)
		t.assert_true(skill.name.strip_edges() != "", "Skill '%s' needs a name" % skill_id)
		t.assert_true(skill.description.strip_edges() != "", "Skill '%s' needs a description" % skill_id)
		t.assert_true(DataRegistry.SUPPORTED_SKILL_TRIGGERS.has(skill.trigger),
			"Skill '%s' unsupported trigger '%s'" % [skill_id, skill.trigger])
		t.assert_true(not skill.conditions.is_empty(), "Skill '%s' should declare conditions" % skill_id)
		t.assert_true(not skill.effects.is_empty(), "Skill '%s' needs effects" % skill_id)
		for cond: Dictionary in skill.conditions:
			var ctype: String = String(cond.get("type", ""))
			t.assert_true(SUPPORTED_CONDITIONS.has(ctype),
				"Skill '%s' has unsupported condition '%s'" % [skill_id, ctype])
		for effect: Dictionary in skill.effects:
			var stat_name: String = String(effect.get("stat", ""))
			var op: String = String(effect.get("op", "add"))
			t.assert_true(SUPPORTED_EFFECT_STATS.has(stat_name),
				"Skill '%s' has unsupported effect stat '%s'" % [skill_id, stat_name])
			t.assert_true(op in ["add", "mul", "override"],
				"Skill '%s' has unsupported op '%s'" % [skill_id, op])

	# Every new skill must be wired to at least one class, character, or item.
	var used_skills: Dictionary = {}
	for class_id: String in EXPECTED_CLASS_IDS:
		var cdef: ClassDef = reg.get_class_def(class_id)
		if cdef != null:
			for entry: Dictionary in cdef.class_skills:
				used_skills[String(entry.get("skill_id", ""))] = true
	for char_id: String in EXPECTED_CHARACTER_IDS:
		var ch: CharacterDef = reg.get_character_def(char_id)
		if ch != null:
			for sid: String in ch.personal_skills:
				used_skills[sid] = true
	for item_id: String in EXPECTED_ITEMS.keys():
		var item: ItemDef = reg.get_item_def(item_id)
		if item != null:
			for sid: String in item.granted_skills:
				used_skills[sid] = true
	for skill_id: String in EXPECTED_SKILL_IDS:
		t.assert_true(used_skills.has(skill_id), "Skill '%s' is not referenced by any class/character/item" % skill_id)

	# Empirical ModifierEngine evaluation on spawned units.
	var seren: UnitInstance = _spawn_unit(reg, "eval_seren", "seren", "player", Vector2i(2, 2))
	var draven: UnitInstance = _spawn_unit(reg, "eval_draven", "draven", "player", Vector2i(2, 3))
	var veil: UnitInstance = _spawn_unit(reg, "eval_veil", "veil_queen", "enemy", Vector2i(8, 8))

	var forest_ctx: Dictionary = {
		"is_attacker": true, "terrain_id": "forest", "weapon_category": "bow",
	}
	var res_forest: Dictionary = ModifierEngine.evaluate_triggers(["on_attack"], seren, forest_ctx, reg)
	var forest_skills: Array = res_forest.get("triggered_skills", []) as Array
	t.assert_true(forest_skills.has("night_stalker"), "night_stalker should trigger in forest on attack")
	t.assert_true(forest_skills.has("deadeye"), "Seren's personal deadeye should trigger on bow attack")
	var forest_mods: Dictionary = res_forest.get("mods", {}) as Dictionary
	# deadeye (+15 Hit / +10 Crit) + night_stalker (+10 Hit / +10 Crit) = +25 Hit / +20 Crit
	t.assert_eq(ModifierEngine.apply_stat(0.0, forest_mods, "hit"), 25.0,
		"deadeye + night_stalker should add +25 Hit in forest")
	t.assert_eq(ModifierEngine.apply_stat(0.0, forest_mods, "crit"), 20.0,
		"deadeye + night_stalker should add +20 Crit in forest")

	var plains_ctx: Dictionary = {
		"is_attacker": true, "terrain_id": "plains", "weapon_category": "bow",
	}
	var res_plains: Dictionary = ModifierEngine.evaluate_triggers(["on_attack"], seren, plains_ctx, reg)
	var plains_skills: Array = res_plains.get("triggered_skills", []) as Array
	t.assert_false(plains_skills.has("night_stalker"),
		"night_stalker must not trigger outside forest terrain")
	var plains_mods: Dictionary = res_plains.get("mods", {}) as Dictionary
	t.assert_eq(ModifierEngine.apply_stat(0.0, plains_mods, "hit"), 15.0,
		"Only deadeye (+15 Hit) should apply outside forest")
	t.assert_eq(ModifierEngine.apply_stat(0.0, plains_mods, "crit"), 10.0,
		"Only deadeye (+10 Crit) should apply outside forest")

	var defend_ctx: Dictionary = {"is_defender": true}
	var seren_def: Dictionary = ModifierEngine.evaluate_triggers(["on_defend"], seren, defend_ctx, reg)
	var seren_def_skills: Array = seren_def.get("triggered_skills", []) as Array
	t.assert_true(seren_def_skills.has("shadow_step"), "shadow_step should trigger while defending at full HP")
	var seren_def_mods: Dictionary = seren_def.get("mods", {}) as Dictionary
	t.assert_eq(ModifierEngine.apply_stat(0.0, seren_def_mods, "avoid"), 15.0,
		"shadow_step should add +15 Avoid (deduplicated across personal + accessory grants)")
	t.assert_eq(ModifierEngine.apply_stat(0.0, seren_def_mods, "crit_avoid"), 10.0,
		"shadow_step should add +10 Crit Avoid")
	seren.hp = 1
	var seren_low: Dictionary = ModifierEngine.evaluate_triggers(["on_defend"], seren, defend_ctx, reg)
	var seren_low_skills: Array = seren_low.get("triggered_skills", []) as Array
	t.assert_false(seren_low_skills.has("shadow_step"),
		"shadow_step must not trigger below 50% HP")

	var draven_def: Dictionary = ModifierEngine.evaluate_triggers(["on_defend"], draven, defend_ctx, reg)
	var draven_def_skills: Array = draven_def.get("triggered_skills", []) as Array
	t.assert_true(draven_def_skills.has("lantern_ward"), "lantern_ward should trigger while defending")
	var draven_mods: Dictionary = draven_def.get("mods", {}) as Dictionary
	t.assert_eq(ModifierEngine.apply_stat(0.0, draven_mods, "def"), 2.0, "lantern_ward should add +2 Def")
	t.assert_eq(ModifierEngine.apply_stat(0.0, draven_mods, "res"), 1.0, "lantern_ward should add +1 Res")

	var veil_ctx: Dictionary = {
		"is_attacker": true, "terrain_id": "throne", "weapon_category": "tome",
	}
	var veil_res: Dictionary = ModifierEngine.evaluate_triggers(["on_attack"], veil, veil_ctx, reg)
	var veil_skills: Array = veil_res.get("triggered_skills", []) as Array
	t.assert_true(veil_skills.has("veil_curse"), "veil_curse should trigger when Veil Queen attacks with a tome")
	var veil_mods: Dictionary = veil_res.get("mods", {}) as Dictionary
	t.assert_eq(ModifierEngine.apply_stat(0.0, veil_mods, "atk"), 3.0,
		"veil_curse should add +3 Atk once (deduplicated across class + dusk_tome)")
	t.assert_eq(ModifierEngine.apply_stat(0.0, veil_mods, "crit"), 10.0, "veil_curse should add +10 Crit")


func _test_characters(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)
	var ruleset: RulesetDef = reg.get_ruleset()
	var slot_rules: Dictionary = ruleset.slot_rules

	var expected_equipment: Dictionary = {
		"seren": {"weapon": "moonlit_bow", "accessory": "shadow_cloak"},
		"draven": {"weapon": "lantern_spear", "accessory": "iron_ring"},
		"neris": {"weapon": "witch_lantern"},
		"veil_queen": {"weapon": "dusk_tome"},
		"corvin": {"weapon": "venom_blade"},
	}
	var expected_bags: Dictionary = {
		"seren": ["moon_herb", "steel_sword"],
		"draven": ["starlight_tome", "moon_herb"],
		"neris": ["torch", "moon_herb"],
		"veil_queen": [],
		"corvin": ["iron_sword", "moon_herb"],
	}
	var expected_classes: Dictionary = {
		"seren": "night_ranger",
		"draven": "lantern_warden",
		"neris": "mage",
		"veil_queen": "veil_queen",
		"corvin": "rogue",
	}
	var expected_factions: Dictionary = {
		"seren": "player",
		"draven": "player",
		"neris": "player",
		"veil_queen": "enemy",
		"corvin": "player",
	}

	for char_id: String in EXPECTED_CHARACTER_IDS:
		var ch: CharacterDef = reg.get_character_def(char_id)
		t.assert_not_null(ch, "Missing new character " + char_id)
		if ch == null:
			continue
		t.assert_eq(ch.faction, String(expected_factions[char_id]), "faction mismatch for " + char_id)
		t.assert_eq(ch.starting_class_id, String(expected_classes[char_id]), "class mismatch for " + char_id)
		t.assert_eq(ch.portrait_id, "portrait_" + char_id, "portrait_id mismatch for " + char_id)
		t.assert_eq(ch.sprite_id, "unit_" + char_id, "sprite_id mismatch for " + char_id)
		var cls: ClassDef = reg.get_class_def(ch.starting_class_id)
		t.assert_not_null(cls, "Character '%s' class must resolve" % char_id)
		if cls == null:
			continue
		t.assert_true(cls.movement_type == "infantry", "Class '%s' should be infantry" % cls.id)
		for sid: String in ch.personal_skills:
			t.assert_not_null(reg.get_skill_def(sid), "Character '%s' personal skill '%s' must resolve" % [char_id, sid])

		var exp_equip: Dictionary = expected_equipment[char_id] as Dictionary
		t.assert_eq(ch.starting_equipment.size(), exp_equip.size(), "equipment slot count mismatch for " + char_id)
		for slot_key: Variant in exp_equip.keys():
			var slot_id: String = String(slot_key)
			var expected_item_id: String = String(exp_equip[slot_key])
			t.assert_eq(String(ch.starting_equipment.get(slot_id, "")), expected_item_id,
				"Equipment mismatch in %s for %s" % [slot_id, char_id])
			var item: ItemDef = reg.get_item_def(expected_item_id)
			t.assert_not_null(item, "Equipment item '%s' must resolve" % expected_item_id)
			if item == null:
				continue
			t.assert_true(slot_rules.has(slot_id), "Unknown equipment slot '%s'" % slot_id)
			if slot_rules.has(slot_id):
				var allowed: Variant = (slot_rules[slot_id] as Dictionary).get("allowed_item_types", [])
				t.assert_true(allowed is Array and (allowed as Array).has(item.item_type),
					"Item '%s' type '%s' disallowed in slot '%s'" % [expected_item_id, item.item_type, slot_id])
			if item.is_weapon():
				t.assert_true(cls.can_use_weapon(item.weapon_category),
					"Class '%s' cannot use weapon '%s'" % [cls.id, expected_item_id])

		var exp_bag: Array = expected_bags[char_id] as Array
		t.assert_eq(ch.starting_bag.size(), exp_bag.size(), "Bag size mismatch for " + char_id)
		for i: int in range(mini(ch.starting_bag.size(), exp_bag.size())):
			t.assert_eq(ch.starting_bag[i], String(exp_bag[i]), "Bag item mismatch for " + char_id)
		for bag_item_id: String in ch.starting_bag:
			var bag_item: ItemDef = reg.get_item_def(bag_item_id)
			t.assert_not_null(bag_item, "Character '%s' bag item '%s' must resolve" % [char_id, bag_item_id])
			if bag_item != null and bag_item.is_weapon():
				t.assert_true(cls.can_use_weapon(bag_item.weapon_category),
					"Class '%s' cannot use backup weapon '%s'" % [cls.id, bag_item_id])
		t.assert_lte(float(ch.starting_bag.size()), float(ruleset.bag_capacity), "Bag over capacity for " + char_id)

		# Spawn a real UnitInstance from the character data.
		var spawn_data: Dictionary = {
			"unit_id": "test_" + char_id,
			"character_id": char_id,
			"faction": ch.faction,
			"x": 0,
			"y": 0,
		}
		var unit: UnitInstance = UnitInstance.create_from_spawn(spawn_data, reg)
		t.assert_not_null(unit, "UnitInstance should spawn for " + char_id)
		if unit == null:
			continue
		t.assert_eq(unit.active_class_id, ch.starting_class_id)
		t.assert_gte(float(unit.hp), 1.0, "Spawned unit should have positive HP")
		t.assert_eq(unit.bag.size(), ch.starting_bag.size(), "Bag should populate for " + char_id)
		for slot_key2: Variant in exp_equip.keys():
			var slot_id2: String = String(slot_key2)
			var expected_id: String = String(exp_equip[slot_key2])
			var equipped: ItemInstance = unit.get_equipped(slot_id2)
			t.assert_not_null(equipped, "Unit '%s' missing equipped %s" % [char_id, slot_id2])
			if equipped != null:
				t.assert_eq(equipped.item_id, expected_id, "Equipped item mismatch for %s %s" % [char_id, slot_id2])
				var item_def: ItemDef = reg.get_item_def(equipped.item_id)
				t.assert_true(unit.can_equip_item(item_def, slot_id2, reg),
					"Unit '%s' cannot equip '%s' in %s" % [char_id, equipped.item_id, slot_id2])
		var active_skills: Array[String] = unit.get_active_skill_ids(reg)
		t.assert_true(not active_skills.is_empty(), "Spawned unit should have active skills")
		for sid2: String in active_skills:
			t.assert_not_null(reg.get_skill_def(sid2), "Active skill '%s' must resolve" % sid2)

	# Class schema sanity for all four classes.
	for class_id: String in EXPECTED_CLASS_IDS:
		var cdef: ClassDef = reg.get_class_def(class_id)
		if cdef == null:
			continue
		for stat_key: String in ["hp", "str", "mag", "dex", "spd", "lck", "def", "res", "mov", "con"]:
			t.assert_true(cdef.base_stats.has(stat_key), "Class '%s' base_stats missing '%s'" % [class_id, stat_key])
		t.assert_true(not cdef.class_skills.is_empty(), "Class '%s' needs class_skills" % class_id)
		for entry: Dictionary in cdef.class_skills:
			var cs_id: String = String(entry.get("skill_id", ""))
			t.assert_not_null(reg.get_skill_def(cs_id), "Class '%s' skill '%s' must resolve" % [class_id, cs_id])
			t.assert_true(entry.has("unlock_job_xp"), "Class '%s' skill entry missing unlock_job_xp" % class_id)
		var expected_sprite: String = "unit_corvin" if class_id == "rogue" else "class_" + class_id
		t.assert_eq(cdef.sprite_id, expected_sprite, "Class sprite_id convention mismatch for " + class_id)

	# Starting role highlights: ranger high spd/dex, warden sturdy, veil queen strong boss.
	var ranger: ClassDef = reg.get_class_def("night_ranger")
	t.assert_not_null(ranger)
	if ranger != null:
		t.assert_true(ranger.can_use_weapon("bow") and ranger.can_use_weapon("sword"),
			"night_ranger should use bow + sword")
		t.assert_gte(float(ranger.get_base_stat("spd")), 10.0, "night_ranger should have high spd")
		t.assert_gte(float(ranger.get_base_stat("dex")), 10.0, "night_ranger should have high dex")
	var warden: ClassDef = reg.get_class_def("lantern_warden")
	t.assert_not_null(warden)
	if warden != null:
		t.assert_true(warden.can_use_weapon("lance") and warden.can_use_weapon("tome"),
			"lantern_warden should use lance + tome")
		t.assert_gte(float(warden.get_base_stat("def")), 7.0, "lantern_warden should be sturdy")
	var boss: ClassDef = reg.get_class_def("veil_queen")
	t.assert_not_null(boss)
	if boss != null:
		t.assert_true(boss.tags.has("boss"), "veil_queen class should carry the boss tag")
		t.assert_true(boss.can_use_weapon("tome") and boss.can_use_weapon("sword"),
			"veil_queen should use tome + sword")
		t.assert_gte(float(boss.get_base_stat("hp")), 28.0, "veil_queen should have boss-grade HP")
		t.assert_gte(float(boss.get_base_stat("mag")), 11.0, "veil_queen should have boss-grade Mag")


func _test_maps_contract(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)
	var base_terrain_ids: Array[String] = [
		"plains", "forest", "water", "fort", "bridge", "road", "rubble",
		"barricade", "cracked_wall", "burning_forest", "scorched_earth", "mountain",
	]

	for map_id: String in MAP_IDS:
		var mdef: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(mdef, "Map '%s' must load" % map_id)
		if mdef == null:
			continue
		var exp: Dictionary = EXPECTED_MAPS[map_id] as Dictionary
		var raw: Dictionary = _read_json(PACK_DIR + "/maps/%s.json" % map_id) as Dictionary
		t.assert_eq(mdef.id, map_id)
		t.assert_eq(mdef.width, int(exp["width"]), "Width mismatch for " + map_id)
		t.assert_eq(mdef.height, int(exp["height"]), "Height mismatch for " + map_id)
		t.assert_eq(mdef.backdrop_id, map_id, "backdrop_id should equal map id for " + map_id)
		t.assert_true(raw.has("fog_of_war") and bool(raw.get("fog_of_war", false)),
			"JSON for %s must declare fog_of_war: true" % map_id)
		t.assert_true(mdef.fog_of_war, "MapDef.fog_of_war must parse true for " + map_id)
		t.assert_true(mdef.factions.has("player") and mdef.factions.has("enemy"),
			"Both factions required for " + map_id)
		t.assert_true(base_terrain_ids.has(mdef.default_terrain), "default_terrain should be a base terrain")
		t.assert_not_null(reg.get_terrain(mdef.default_terrain))

		# Objective contract.
		var objective_type: String = String(mdef.objective.get("type", ""))
		t.assert_true(DataRegistry.SUPPORTED_OBJECTIVE_TYPES.has(objective_type),
			"Map '%s' objective type '%s' unsupported" % [map_id, objective_type])
		t.assert_eq(objective_type, String(exp["objective_type"]), "Objective type mismatch for " + map_id)
		t.assert_true(String(mdef.objective.get("label", "")).strip_edges() != "",
			"Objective label must be non-empty for " + map_id)
		var boss_id: String = String(mdef.objective.get("boss_id", ""))
		t.assert_eq(boss_id, String(exp["boss_id"]), "boss_id mismatch for " + map_id)
		var boss_spawn: Dictionary = {}
		for spawn: Dictionary in mdef.spawns:
			if String(spawn.get("unit_id", "")) == boss_id:
				boss_spawn = spawn
				break
		t.assert_false(boss_spawn.is_empty(), "boss_id '%s' must match a top-level spawn in %s" % [boss_id, map_id])
		if not boss_spawn.is_empty():
			t.assert_eq(String(boss_spawn.get("faction", "")), "enemy", "Boss must be enemy faction in " + map_id)
		t.assert_eq(String(mdef.objective.get("boss_id", "")), boss_id)

		# Terrain variety and base-only terrain IDs.
		var terrain_ids_seen: Dictionary = {mdef.default_terrain: true}
		var tile_map: Dictionary = mdef.get_tile_map()
		for tile: Dictionary in mdef.tiles:
			var tid: String = String(tile.get("terrain", ""))
			t.assert_true(base_terrain_ids.has(tid), "Map '%s' tile terrain '%s' should be a base terrain" % [map_id, tid])
			t.assert_not_null(reg.get_terrain(tid), "Map '%s' tile terrain '%s' must exist" % [map_id, tid])
			terrain_ids_seen[tid] = true
			var tx: int = int(tile.get("x", -1))
			var ty: int = int(tile.get("y", -1))
			t.assert_true(tx >= 0 and tx < mdef.width and ty >= 0 and ty < mdef.height,
				"Map '%s' tile (%d,%d) out of bounds" % [map_id, tx, ty])
		t.assert_gte(float(terrain_ids_seen.size()), 6.0, "Map '%s' should use varied terrain" % map_id)
		t.assert_true(terrain_ids_seen.has("water") and terrain_ids_seen.has("bridge") and terrain_ids_seen.has("fort"),
			"Map '%s' should include water/bridge/fort" % map_id)
		var boss_pos: Vector2i = Vector2i(int(boss_spawn.get("x", -1)), int(boss_spawn.get("y", -1)))
		var boss_terrain_id: String = mdef.default_terrain
		if tile_map.has(boss_pos):
			boss_terrain_id = String((tile_map[boss_pos] as Dictionary).get("terrain", mdef.default_terrain))
		var boss_terrain: TerrainDef = reg.get_terrain(boss_terrain_id)
		t.assert_not_null(boss_terrain, "Boss terrain must resolve")
		if boss_terrain != null:
			t.assert_eq(boss_terrain.heal_pct, 0,
				"Boss in %s must not start on a healing terrain (anti-stall)" % map_id)

		# Counts.
		var player_count: int = 0
		var enemy_count: int = 0
		var player_chars: Dictionary = {}
		for spawn2: Dictionary in mdef.spawns:
			var fac: String = String(spawn2.get("faction", ""))
			if fac == "player":
				player_count += 1
				player_chars[String(spawn2.get("character_id", ""))] = true
			elif fac == "enemy":
				enemy_count += 1
		t.assert_eq(player_count, int(exp["player_count"]), "Player spawn count mismatch for " + map_id)
		t.assert_eq(enemy_count, int(exp["enemy_count"]), "Enemy spawn count mismatch for " + map_id)
		t.assert_true(player_chars.has("seren") and player_chars.has("draven"),
			"Map '%s' must field Seren and Draven" % map_id)
		var base_ally_present: bool = player_chars.has("rowan") or player_chars.has("lyra") or player_chars.has("maren")
		t.assert_true(base_ally_present, "Map '%s' must field at least one base ally" % map_id)
		if map_id == "shadow_citadel":
			var veil_found: bool = false
			for spawn3: Dictionary in mdef.spawns:
				if String(spawn3.get("unit_id", "")) == boss_id and String(spawn3.get("character_id", "")) == "veil_queen":
					veil_found = true
			t.assert_true(veil_found, "shadow_citadel boss must use character veil_queen")

		# Cutscenes.
		var cutscene_fields: Dictionary = {
			"intro_cutscene": mdef.intro_cutscene,
			"outro_victory": mdef.outro_victory,
			"outro_defeat": mdef.outro_defeat,
		}
		for field_name: String in cutscene_fields.keys():
			var beats: Array = cutscene_fields[field_name] as Array
			t.assert_true(beats.size() >= 3 and beats.size() <= 5,
				"Map '%s' %s must have 3..5 beats (got %d)" % [map_id, field_name, beats.size()])
			for i: int in range(beats.size()):
				var beat: Dictionary = beats[i] as Dictionary
				var kind: String = String(beat.get("kind", ""))
				t.assert_true(DataRegistry.SUPPORTED_CUTSCENE_KINDS.has(kind),
					"Map '%s' %s beat %d kind '%s' invalid" % [map_id, field_name, i, kind])
				t.assert_eq(String(beat.get("background", "")), map_id,
					"Map '%s' %s beat %d background should match backdrop_id" % [map_id, field_name, i])
				var side: String = String(beat.get("side", ""))
				t.assert_true(side == "left" or side == "right",
					"Map '%s' %s beat %d side '%s' invalid" % [map_id, field_name, i, side])
				if kind == "dialogue":
					t.assert_true(String(beat.get("speaker", "")).strip_edges() != "",
						"Map '%s' %s beat %d dialogue needs speaker" % [map_id, field_name, i])
					t.assert_true(String(beat.get("text", "")).strip_edges() != "",
						"Map '%s' %s beat %d dialogue needs text" % [map_id, field_name, i])
					var portrait_id: String = String(beat.get("portrait_id", ""))
					t.assert_true(VALID_PORTRAIT_IDS.has(portrait_id),
						"Map '%s' %s beat %d portrait '%s' unexpected" % [map_id, field_name, i, portrait_id])
				elif kind == "narration":
					t.assert_true(String(beat.get("text", "")).strip_edges() != "",
						"Map '%s' %s beat %d narration needs text" % [map_id, field_name, i])
				elif kind == "title_card":
					t.assert_true(String(beat.get("title", "")).strip_edges() != "",
						"Map '%s' %s beat %d title_card needs title" % [map_id, field_name, i])

	# Fog of war defaults elsewhere remain false.
	var default_def: MapDef = MapDef.from_dict({"id": "fog_default_probe", "width": 4, "height": 4})
	t.assert_false(default_def.fog_of_war, "MapDef.fog_of_war must default to false")
	var demo: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(demo)
	if demo != null:
		t.assert_false(demo.fog_of_war, "Legacy demo_skirmish should not enable fog_of_war")
	var legacy_fog_maps: int = 0
	for other_map_id: String in reg.list_ids("maps"):
		if MAP_IDS.has(other_map_id):
			continue
		var other: MapDef = reg.get_map_def(other_map_id)
		if other != null and other.fog_of_war:
			legacy_fog_maps += 1
	t.assert_eq(legacy_fog_maps, 0, "Only the Nightwatch maps should enable fog_of_war")


func _test_maps_spawns(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for map_id: String in MAP_IDS:
		var mdef: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(mdef)
		if mdef == null:
			continue
		var exp: Dictionary = EXPECTED_MAPS[map_id] as Dictionary
		var tile_map: Dictionary = mdef.get_tile_map()
		t.assert_eq(mdef.reinforcements.size(), 2, "Map '%s' must define exactly 2 reinforcement entries" % map_id)
		var expected_turns: Array = exp["reinforcement_turns"] as Array
		var seen_turns: Array[int] = []
		var seen_unit_ids: Dictionary = {}
		var seen_positions: Dictionary = {}
		var all_spawns: Array[Dictionary] = []
		for raw_top: Variant in (mdef.spawns as Array):
			if raw_top is Dictionary:
				all_spawns.append(raw_top as Dictionary)
		for r_idx: int in range(mdef.reinforcements.size()):
			var entry: Dictionary = mdef.reinforcements[r_idx]
			var r_turn: int = int(entry.get("turn", 0))
			seen_turns.append(r_turn)
			t.assert_true(r_turn >= 1, "Map '%s' reinforcement turn must be >= 1" % map_id)
			var r_phase: String = String(entry.get("phase", ""))
			t.assert_true(r_phase == "" or r_phase == "player" or r_phase == "enemy" or r_phase == "ally",
				"Map '%s' reinforcement phase '%s' invalid" % [map_id, r_phase])
			t.assert_eq(String(entry.get("faction", "")), "enemy",
				"Map '%s' reinforcement faction should be enemy" % map_id)
			var raw_spawns: Variant = entry.get("spawns", [])
			t.assert_true(raw_spawns is Array and not (raw_spawns as Array).is_empty(),
				"Map '%s' reinforcement entry %d needs spawns" % [map_id, r_idx])
			if raw_spawns is Array:
				for raw_rs: Variant in (raw_spawns as Array):
					t.assert_true(raw_rs is Dictionary, "Map '%s' reinforcement spawn must be object" % map_id)
					if raw_rs is Dictionary:
						all_spawns.append(raw_rs as Dictionary)
		for expected_turn: Variant in expected_turns:
			t.assert_true(seen_turns.has(int(expected_turn)),
				"Map '%s' should have a turn-%d reinforcement wave" % [map_id, int(expected_turn)])

		for spawn: Dictionary in all_spawns:
			var uid: String = String(spawn.get("unit_id", ""))
			var cid: String = String(spawn.get("character_id", ""))
			var faction: String = String(spawn.get("faction", ""))
			var sx: int = int(spawn.get("x", -1))
			var sy: int = int(spawn.get("y", -1))
			var pos: Vector2i = Vector2i(sx, sy)
			t.assert_true(uid != "", "Map '%s' spawn missing unit_id" % map_id)
			t.assert_false(seen_unit_ids.has(uid), "Map '%s' duplicate unit_id '%s'" % [map_id, uid])
			seen_unit_ids[uid] = true
			t.assert_true(sx >= 0 and sx < mdef.width and sy >= 0 and sy < mdef.height,
				"Map '%s' spawn '%s' out of bounds at (%d,%d)" % [map_id, uid, sx, sy])
			t.assert_false(seen_positions.has(pos),
				"Map '%s' spawn '%s' shares tile %s with '%s'" % [map_id, uid, str(pos), String(seen_positions.get(pos, ""))])
			seen_positions[pos] = uid
			t.assert_true(faction == "player" or faction == "enemy", "Map '%s' spawn '%s' bad faction '%s'" % [map_id, uid, faction])
			var ch: CharacterDef = reg.get_character_def(cid)
			t.assert_not_null(ch, "Map '%s' spawn '%s' unknown character '%s'" % [map_id, uid, cid])
			if ch == null:
				continue
			var cls: ClassDef = reg.get_class_def(ch.starting_class_id)
			t.assert_not_null(cls, "Map '%s' spawn '%s' class must resolve" % [map_id, uid])
			if cls == null:
				continue
			var terrain_id: String = mdef.default_terrain
			if tile_map.has(pos):
				terrain_id = String((tile_map[pos] as Dictionary).get("terrain", mdef.default_terrain))
			var tdef: TerrainDef = reg.get_terrain(terrain_id)
			t.assert_not_null(tdef, "Map '%s' spawn '%s' terrain '%s' must exist" % [map_id, uid, terrain_id])
			if tdef != null:
				var cost: int = tdef.get_move_cost(cls.movement_type)
				t.assert_true(cost >= 0 and cost < 99,
					"Map '%s' spawn '%s' (%s) at %s must be passable on '%s' (cost %d)" % [
						map_id, uid, cls.movement_type, str(pos), terrain_id, cost
					])

		# Ensure opposing sides do not start adjacent.
		var min_hostile_dist: int = 999999
		for pu: Dictionary in mdef.spawns:
			if String(pu.get("faction", "")) != "player":
				continue
			for eu: Dictionary in mdef.spawns:
				if String(eu.get("faction", "")) != "enemy":
					continue
				var d: int = TacticalGrid.manhattan(
					Vector2i(int(pu.get("x", 0)), int(pu.get("y", 0))),
					Vector2i(int(eu.get("x", 0)), int(eu.get("y", 0)))
				)
				if d < min_hostile_dist:
					min_hostile_dist = d
		t.assert_gt(float(min_hostile_dist), 1.0, "Map '%s' opposing spawns must not start adjacent" % map_id)


func _test_battle_setup(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for map_id: String in MAP_IDS:
		var mdef: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(mdef)
		if mdef == null:
			continue
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 20261214)
		t.assert_eq(state.map_id, map_id, "BattleState map_id mismatch for " + map_id)
		t.assert_eq(state.grid.width, mdef.width, "Grid width mismatch for " + map_id)
		t.assert_eq(state.grid.height, mdef.height, "Grid height mismatch for " + map_id)
		var exp_counts: Dictionary = EXPECTED_MAPS[map_id] as Dictionary
		var units_expected: int = int(exp_counts["player_count"]) + int(exp_counts["enemy_count"])
		t.assert_eq(state.get_all_units(false).size(), units_expected,
			"Setup should spawn exactly the top-level unit count for " + map_id)
		t.assert_eq(units_expected, (mdef.spawns as Array).size(), "Map spawn count sanity")
		t.assert_false(state.battle_over, "Battle should not be over at setup for " + map_id)

		var occupied: Dictionary = {}
		for raw_spawn: Variant in (mdef.spawns as Array):
			var spawn: Dictionary = raw_spawn as Dictionary
			var uid: String = String(spawn.get("unit_id", ""))
			var unit: UnitInstance = state.get_unit(uid)
			t.assert_not_null(unit, "Map '%s' unit '%s' must exist after setup" % [map_id, uid])
			if unit == null:
				continue
			var expected_pos: Vector2i = Vector2i(int(spawn.get("x", -1)), int(spawn.get("y", -1)))
			t.assert_eq(unit.pos, expected_pos, "Map '%s' unit '%s' spawn position mismatch" % [map_id, uid])
			t.assert_false(occupied.has(unit.pos), "Map '%s' unit '%s' overlaps another unit at spawn" % [map_id, uid])
			occupied[unit.pos] = uid
			var mtype: String = unit.get_movement_type(reg)
			var move_cost: int = state.grid.get_move_cost(unit.pos, mtype)
			t.assert_true(move_cost >= 0 and move_cost < 99,
				"Map '%s' unit '%s' must stand on passable terrain (cost %d)" % [map_id, uid, move_cost])
			var reachable: Dictionary = state.get_reachable_tiles(uid)
			t.assert_true(reachable.has(unit.pos), "Map '%s' unit '%s' should be able to act from spawn" % [map_id, uid])

		var summary: Dictionary = state.get_objective_summary()
		t.assert_eq(summary.size(), 4, "Map '%s' objective summary must have 4 keys" % map_id)
		t.assert_eq(String(summary.get("type", "")), "defeat_boss", "Summary type mismatch for " + map_id)
		t.assert_true(String(summary.get("label", "")).strip_edges() != "",
			"Summary label must be non-empty for " + map_id)
		t.assert_eq(String(summary.get("label", "")), String(mdef.objective.get("label", "")),
			"Summary label should match map objective label for " + map_id)
		t.assert_true(String(summary.get("progress", "")).contains("Defeat"),
			"Summary progress should reference the boss for " + map_id)
		t.assert_false(bool(summary.get("completed", true)), "Objective must not start completed for " + map_id)

		if state.has_method("is_fog_enabled"):
			t.assert_true(state.is_fog_enabled(), "Fog of war should be active for " + map_id)
			var visible_tiles: Array[Vector2i] = state.get_visible_tiles("player")
			t.assert_true(not visible_tiles.is_empty(), "Visible tiles should not be empty for " + map_id)
			for vt: Vector2i in visible_tiles:
				t.assert_true(state.grid.is_in_bounds(vt), "Visible tile must be in bounds for " + map_id)
				t.assert_true(state.is_tile_visible(vt, "player"), "Visible tile must report visible for " + map_id)
			var boss_id: String = String(mdef.objective.get("boss_id", ""))
			t.assert_false(state.is_unit_visible_to_player(boss_id),
				"Hidden boss '%s' must not be visible through fog across the map" % boss_id)
			var player_uid: String = String((mdef.spawns[0] as Dictionary).get("unit_id", ""))
			t.assert_true(state.is_unit_visible_to_player(player_uid),
				"Player-side unit '%s' must always be visible" % player_uid)
		# A legacy non-fog map stays fog-free when available.
		if state.has_method("is_fog_enabled"):
			var no_fog_state: BattleState = BattleState.new()
			no_fog_state.setup(reg, "demo_skirmish", 7)
			t.assert_false(no_fog_state.is_fog_enabled(), "Legacy maps should keep fog disabled")

	# Temporary fog-capable core smoke check (guards for partial cores):
	var probe_state: BattleState = BattleState.new()
	probe_state.setup(reg, "dusk_marsh", 1337)
	if probe_state.has_method("get_explored_tiles"):
		var explored: Array[Vector2i] = probe_state.get_explored_tiles()
		t.assert_true(not explored.is_empty(), "Explored fog tiles should populate after setup")
		if probe_state.has_method("serialize_snapshot"):
			var snap: Dictionary = probe_state.serialize_snapshot()
			t.assert_true(snap.has("explored_tiles"), "Snapshot should persist explored_tiles when fog is supported")


func _test_reinforcement_schedule(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for map_id: String in MAP_IDS:
		var mdef: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(mdef)
		if mdef == null:
			continue
		var state: BattleState = BattleState.new()
		state.setup(reg, map_id, 777)
		var arrived_ids: Array[String] = []
		var steps: int = 0
		while not state.battle_over and steps < 8:
			var res: Dictionary = state.execute(BattleCommand.end_phase())
			t.assert_true(bool(res.get("ok", false)),
				"Map '%s' end_phase step %d failed: %s" % [map_id, steps, String(res.get("error", ""))])
			steps += 1
			for ev: Dictionary in (res.get("events", []) as Array[Dictionary]):
				if String(ev.get("type", "")) == "reinforcements_arrived":
					var raw_ids: Variant = ev.get("unit_ids", [])
					if raw_ids is Array:
						for uid_v: Variant in (raw_ids as Array):
							arrived_ids.append(String(uid_v))
		var expected_ids: Array[String] = []
		for entry: Dictionary in mdef.reinforcements:
			var raw_spawns: Variant = entry.get("spawns", [])
			if raw_spawns is Array:
				for raw_s: Variant in (raw_spawns as Array):
					if raw_s is Dictionary:
						expected_ids.append(String((raw_s as Dictionary).get("unit_id", "")))
		for uid: String in expected_ids:
			t.assert_true(arrived_ids.has(uid), "Map '%s' reinforcement '%s' must arrive" % [map_id, uid])
			var spawned: UnitInstance = state.get_unit(uid)
			t.assert_not_null(spawned, "Map '%s' reinforcement '%s' must exist after arrival" % [map_id, uid])
			if spawned != null:
				t.assert_true(spawned.alive, "Map '%s' reinforcement '%s' must be alive" % [map_id, uid])
				t.assert_true(state.grid.is_in_bounds(spawned.pos),
					"Map '%s' reinforcement '%s' must spawn in bounds" % [map_id, uid])
				var mtype: String = spawned.get_movement_type(reg)
				t.assert_true(state.grid.get_move_cost(spawned.pos, mtype) >= 0,
					"Map '%s' reinforcement '%s' must spawn on passable terrain" % [map_id, uid])
				t.assert_ne(spawned.pos, Vector2i(-1, -1))


func _spawn_unit(reg: DataRegistry, unit_id: String, char_id: String, faction: String, pos: Vector2i) -> UnitInstance:
	return UnitInstance.create_from_spawn({
		"unit_id": unit_id,
		"character_id": char_id,
		"faction": faction,
		"x": pos.x,
		"y": pos.y,
	}, reg)


func _read_json(res_path: String) -> Variant:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var file: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if file == null:
		return null
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data
