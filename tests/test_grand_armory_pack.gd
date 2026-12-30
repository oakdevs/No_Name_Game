extends RefCounted
## Headless verification suite for the Grand Armory Expansion mod pack:
## manifest/registration, item/skill/character cross-references, icons, map
## schema (objective/reinforcements/cutscenes), spawn validation, and balance sanity.

const PACK_DIR: String = "res://mods/grand_armory"
const MAP_ID: String = "armory_trials"
const EXPECTED_ITEM_COUNT: int = 29
const EXPECTED_SKILL_COUNT: int = 9
const EXPECTED_CHARACTER_IDS: Array[String] = ["wren", "cedric", "faye", "amara"]
const EXPECTED_SKILL_IDS: Array[String] = [
	"tailwind_attunement",
	"miasma_leech",
	"tempest_mastery",
	"oathbound_strike",
	"bulwark_stance",
	"reaper_harvest",
	"ambush_shot",
	"phoenix_ember",
	"falling_star",
]
const SUPPORTED_EFFECT_STATS: Array[String] = [
	"atk", "def", "res", "hit", "avoid", "crit", "crit_avoid",
	"attack_speed", "damage_out", "damage_in", "heal_hp", "heal_pct", "job_xp",
]
const TOME_IDS: Array[String] = [
	"gale_tome", "thunder_tome", "miasma_tome", "radiant_tome",
	"firestorm_tome", "tempest_tome", "meteor_tome", "aether_tome",
]
const WEAPON_IDS: Array[String] = [
	"gale_tome", "thunder_tome", "miasma_tome", "radiant_tome",
	"firestorm_tome", "tempest_tome", "meteor_tome", "aether_tome",
	"fencing_sword", "titan_greatsword", "piercing_rapier", "oathkeeper_blade",
	"short_spear", "guardian_lance", "halberd_lance",
	"executioner_axe", "berserker_axe", "reaper_axe",
	"recurve_bow", "longbow", "stalker_bow",
]
const ACCESSORY_IDS: Array[String] = [
	"sage_circlet", "phoenix_feather", "hunter_talisman", "windstep_boots", "bulwark_cloak",
]
const CONSUMABLE_IDS: Array[String] = ["herb_salve", "field_tonic", "royal_elixir"]
const SHOWCASE_UNLOCKED_ITEM_IDS: Array[String] = [
	"aether_tome", "berserker_axe", "executioner_axe", "fencing_sword",
	"firestorm_tome", "halberd_lance", "meteor_tome", "phoenix_feather",
	"radiant_tome", "reaper_axe", "royal_elixir", "tempest_tome",
	"titan_greatsword", "windstep_boots",
]

## id -> expected { item_type, weapon_category, damage_type, might, hit, crit, weight,
##                  min_range, max_range, max_uses, heal_amount, granted_skills_count }
const EXPECTED_ITEMS: Dictionary = {
	"gale_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 4, "hit": 95, "crit": 5, "weight": 2, "min_range": 1, "max_range": 2,
		"max_uses": 28, "granted_skills_count": 1,
	},
	"thunder_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 8, "hit": 80, "crit": 20, "weight": 5, "min_range": 1, "max_range": 2,
		"max_uses": 20, "granted_skills_count": 0,
	},
	"miasma_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 7, "hit": 85, "crit": 5, "weight": 6, "min_range": 1, "max_range": 2,
		"max_uses": 20, "granted_skills_count": 1,
	},
	"radiant_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 6, "hit": 90, "crit": 5, "weight": 4, "min_range": 1, "max_range": 2,
		"max_uses": 20, "granted_skills_count": 0,
	},
	"firestorm_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 11, "hit": 72, "crit": 5, "weight": 9, "min_range": 1, "max_range": 2,
		"max_uses": 12, "granted_skills_count": 0,
	},
	"tempest_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 10, "hit": 85, "crit": 5, "weight": 7, "min_range": 1, "max_range": 2,
		"max_uses": 14, "granted_skills_count": 1,
	},
	"meteor_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 13, "hit": 65, "crit": 5, "weight": 11, "min_range": 2, "max_range": 3,
		"max_uses": 5, "granted_skills_count": 0,
	},
	"aether_tome": {
		"item_type": "weapon", "weapon_category": "tome", "damage_type": "magical",
		"might": 9, "hit": 88, "crit": 5, "weight": 6, "min_range": 1, "max_range": 2,
		"max_uses": 18, "granted_skills_count": 0,
	},
	"fencing_sword": {
		"item_type": "weapon", "weapon_category": "sword", "damage_type": "physical",
		"might": 5, "hit": 95, "crit": 15, "weight": 3, "min_range": 1, "max_range": 1,
		"max_uses": 25, "granted_skills_count": 0,
	},
	"titan_greatsword": {
		"item_type": "weapon", "weapon_category": "sword", "damage_type": "physical",
		"might": 13, "hit": 70, "crit": 0, "weight": 13, "min_range": 1, "max_range": 1,
		"max_uses": 18, "granted_skills_count": 0,
	},
	"piercing_rapier": {
		"item_type": "weapon", "weapon_category": "sword", "damage_type": "physical",
		"might": 6, "hit": 90, "crit": 10, "weight": 4, "min_range": 1, "max_range": 1,
		"max_uses": 20, "granted_skills_count": 0,
	},
	"oathkeeper_blade": {
		"item_type": "weapon", "weapon_category": "sword", "damage_type": "physical",
		"might": 8, "hit": 88, "crit": 5, "weight": 6, "min_range": 1, "max_range": 1,
		"max_uses": 22, "granted_skills_count": 1,
	},
	"short_spear": {
		"item_type": "weapon", "weapon_category": "lance", "damage_type": "physical",
		"might": 6, "hit": 88, "crit": 5, "weight": 5, "min_range": 1, "max_range": 1,
		"max_uses": 25, "granted_skills_count": 0,
	},
	"guardian_lance": {
		"item_type": "weapon", "weapon_category": "lance", "damage_type": "physical",
		"might": 8, "hit": 82, "crit": 0, "weight": 8, "min_range": 1, "max_range": 1,
		"max_uses": 22, "granted_skills_count": 1,
	},
	"halberd_lance": {
		"item_type": "weapon", "weapon_category": "lance", "damage_type": "physical",
		"might": 8, "hit": 78, "crit": 0, "weight": 8, "min_range": 1, "max_range": 1,
		"max_uses": 18, "granted_skills_count": 0,
	},
	"executioner_axe": {
		"item_type": "weapon", "weapon_category": "axe", "damage_type": "physical",
		"might": 9, "hit": 72, "crit": 20, "weight": 9, "min_range": 1, "max_range": 1,
		"max_uses": 18, "granted_skills_count": 0,
	},
	"berserker_axe": {
		"item_type": "weapon", "weapon_category": "axe", "damage_type": "physical",
		"might": 13, "hit": 62, "crit": 20, "weight": 13, "min_range": 1, "max_range": 1,
		"max_uses": 14, "granted_skills_count": 0,
	},
	"reaper_axe": {
		"item_type": "weapon", "weapon_category": "axe", "damage_type": "physical",
		"might": 9, "hit": 75, "crit": 5, "weight": 9, "min_range": 1, "max_range": 1,
		"max_uses": 20, "granted_skills_count": 1,
	},
	"recurve_bow": {
		"item_type": "weapon", "weapon_category": "bow", "damage_type": "physical",
		"might": 5, "hit": 92, "crit": 5, "weight": 4, "min_range": 2, "max_range": 2,
		"max_uses": 28, "granted_skills_count": 0,
	},
	"longbow": {
		"item_type": "weapon", "weapon_category": "bow", "damage_type": "physical",
		"might": 7, "hit": 75, "crit": 0, "weight": 6, "min_range": 2, "max_range": 3,
		"max_uses": 16, "granted_skills_count": 0,
	},
	"stalker_bow": {
		"item_type": "weapon", "weapon_category": "bow", "damage_type": "physical",
		"might": 9, "hit": 78, "crit": 15, "weight": 5, "min_range": 2, "max_range": 2,
		"max_uses": 15, "granted_skills_count": 1,
	},
	"sage_circlet": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": -1, "granted_skills_count": 0,
	},
	"phoenix_feather": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": -1, "granted_skills_count": 1,
	},
	"hunter_talisman": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": -1, "granted_skills_count": 0,
	},
	"windstep_boots": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": -1, "granted_skills_count": 0,
	},
	"bulwark_cloak": {
		"item_type": "accessory", "weapon_category": "", "damage_type": "",
		"weight": 3, "max_uses": -1, "granted_skills_count": 1,
	},
	"herb_salve": {
		"item_type": "consumable", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": 3, "heal_amount": 8, "granted_skills_count": 0,
	},
	"field_tonic": {
		"item_type": "consumable", "weapon_category": "", "damage_type": "",
		"weight": 1, "max_uses": 2, "heal_amount": 18, "granted_skills_count": 0,
	},
	"royal_elixir": {
		"item_type": "consumable", "weapon_category": "", "damage_type": "",
		"weight": 2, "max_uses": 2, "heal_amount": 40, "granted_skills_count": 0,
	},
}


func run_tests(t: TestContext) -> void:
	t.run_case("pack_files_parse_and_manifest_registers", func() -> void: _test_manifest_and_files(t))
	t.run_case("all_packs_load_with_zero_errors", func() -> void: _test_clean_load(t))
	t.run_case("new_items_resolve_with_expected_schema", func() -> void: _test_items_schema(t))
	t.run_case("new_skills_valid_and_referenced", func() -> void: _test_skills(t))
	t.run_case("icons_exist_loadable_and_non_empty", func() -> void: _test_icons(t))
	t.run_case("new_characters_and_starting_equipment_spawn", func() -> void: _test_characters(t))
	t.run_case("armory_trials_map_schema_objective_and_cutscenes", func() -> void: _test_map_schema(t))
	t.run_case("armory_trials_spawns_reinforcements_passable_and_unique", func() -> void: _test_map_spawns(t))
	t.run_case("balance_sanity_and_tradeoffs", func() -> void: _test_balance(t))
	t.run_case("armory_anti_stall_guards", func() -> void: _test_anti_stall_guards(t))
	t.run_case("showcase_items_fielded_on_armory_trials", func() -> void: _test_showcase_items_fielded(t))


func _test_manifest_and_files(t: TestContext) -> void:
	for rel_path: String in ["manifest.json", "items.json", "skills.json", "characters.json", "maps/armory_trials.json"]:
		var abs_path: String = ProjectSettings.globalize_path(PACK_DIR + "/" + rel_path)
		t.assert_true(FileAccess.file_exists(abs_path), "Missing pack file: " + rel_path)
		var parsed: Variant = _read_json(PACK_DIR + "/" + rel_path)
		t.assert_true(parsed is Dictionary, "JSON root must be object: " + rel_path)

	var manifest: Dictionary = _read_json(PACK_DIR + "/manifest.json") as Dictionary
	t.assert_eq(String(manifest.get("id", "")), "grand_armory")
	t.assert_eq(String(manifest.get("name", "")), "Grand Armory Expansion")
	t.assert_eq(String(manifest.get("version", "")), "0.1.0")
	t.assert_eq(int(manifest.get("load_order", -1)), 30)
	var deps: Variant = manifest.get("dependencies", [])
	t.assert_true(deps is Array and (deps as Array).size() == 1 and String((deps as Array)[0]) == "base",
		"dependencies must be ['base']")
	var hooks: Variant = manifest.get("script_hooks", {})
	t.assert_true(hooks is Dictionary, "script_hooks must be object")
	if hooks is Dictionary:
		var hooks_dict: Dictionary = hooks as Dictionary
		for key: String in ["turn_schedulers", "combat_presenters", "ai_profiles"]:
			t.assert_true(hooks_dict.has(key), "script_hooks missing " + key)
			var bucket: Variant = hooks_dict.get(key, null)
			t.assert_true(bucket is Dictionary and (bucket as Dictionary).is_empty(),
				"script_hooks.%s must be empty" % key)

	var items_root: Dictionary = _read_json(PACK_DIR + "/items.json") as Dictionary
	t.assert_eq(items_root.size(), EXPECTED_ITEM_COUNT, "Expected 29 new items in items.json")
	var skills_root: Dictionary = _read_json(PACK_DIR + "/skills.json") as Dictionary
	t.assert_eq(skills_root.size(), EXPECTED_SKILL_COUNT, "Expected 9 new skills in skills.json")


func _test_clean_load(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs (base + mods) should load with zero errors")

	var found_manifest: ManifestDef = null
	for m: ManifestDef in reg.get_manifests():
		if m.id == "grand_armory":
			found_manifest = m
			break
	t.assert_not_null(found_manifest, "grand_armory manifest must be registered")
	if found_manifest != null:
		t.assert_eq(found_manifest.load_order, 30)
		t.assert_true(found_manifest.dependencies.has("base"), "grand_armory depends on base")

	t.assert_not_null(reg.get_map_def(MAP_ID), "armory_trials map must be registered")
	for item_id: String in EXPECTED_ITEMS.keys():
		t.assert_not_null(reg.get_item_def(item_id), "Item '%s' should be registered" % item_id)
	for skill_id: String in EXPECTED_SKILL_IDS:
		t.assert_not_null(reg.get_skill_def(skill_id), "Skill '%s' should be registered" % skill_id)
	for char_id: String in EXPECTED_CHARACTER_IDS:
		t.assert_not_null(reg.get_character_def(char_id), "Character '%s' should be registered" % char_id)


func _test_items_schema(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var granted_weapon_count: int = 0
	for key: Variant in EXPECTED_ITEMS.keys():
		var item_id: String = String(key)
		var exp: Dictionary = EXPECTED_ITEMS[item_id] as Dictionary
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
		t.assert_true(item.weight > 0, "Item '%s' must have positive weight" % item_id)

		if expected_type == "weapon":
			t.assert_true(item.is_weapon())
			t.assert_eq(item.damage_type, String(exp["damage_type"]), "damage_type mismatch for " + item_id)
			t.assert_eq(item.might, int(exp["might"]), "might mismatch for " + item_id)
			t.assert_eq(item.hit, int(exp["hit"]), "hit mismatch for " + item_id)
			t.assert_eq(item.crit, int(exp["crit"]), "crit mismatch for " + item_id)
			t.assert_eq(item.min_range, int(exp["min_range"]), "min_range mismatch for " + item_id)
			t.assert_eq(item.max_range, int(exp["max_range"]), "max_range mismatch for " + item_id)
			t.assert_lte(item.min_range, item.max_range, "min_range > max_range for " + item_id)
			t.assert_gte(item.min_range, 1, "min_range must be >= 1 for " + item_id)
			t.assert_lte(item.max_range, 3, "max_range unexpectedly high for " + item_id)
			t.assert_true(item.max_uses > 0, "Weapon '%s' must have finite positive uses" % item_id)
		elif expected_type == "accessory":
			t.assert_true(item.is_accessory())
			t.assert_eq(item.max_uses, -1, "Accessory '%s' must have infinite uses" % item_id)
			t.assert_true(not item.stat_bonuses.is_empty() or not item.granted_skills.is_empty(),
				"Accessory '%s' must provide stats or skills" % item_id)
		elif expected_type == "consumable":
			t.assert_true(item.is_consumable())
			t.assert_eq(String(item.effect.get("type", "")), "heal_hp", "Consumable '%s' effect type" % item_id)
			t.assert_eq(int(item.effect.get("amount", 0)), int(exp["heal_amount"]),
				"Consumable '%s' heal amount" % item_id)

		t.assert_eq(item.granted_skills.size(), int(exp["granted_skills_count"]),
			"granted_skills count mismatch for " + item_id)
		for skill_id: String in item.granted_skills:
			t.assert_not_null(reg.get_skill_def(skill_id),
				"Item '%s' granted skill '%s' must resolve" % [item_id, skill_id])
		if expected_type == "weapon" and not item.granted_skills.is_empty():
			granted_weapon_count += 1

	t.assert_gte(granted_weapon_count, 4, "At least 4 new weapons should grant declarative skills")
	for id: String in TOME_IDS:
		var tome: ItemDef = reg.get_item_def(id)
		t.assert_not_null(tome)
		if tome != null:
			t.assert_eq(tome.damage_type, "magical", "Tome '%s' must be magical" % id)
	for id: String in ACCESSORY_IDS:
		t.assert_not_null(reg.get_item_def(id))
	for id: String in CONSUMABLE_IDS:
		t.assert_not_null(reg.get_item_def(id))
	for id: String in WEAPON_IDS:
		t.assert_not_null(reg.get_item_def(id))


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
		t.assert_true(not skill.effects.is_empty(), "Skill '%s' needs effects" % skill_id)
		for cond: Dictionary in skill.conditions:
			var ctype: String = String(cond.get("type", ""))
			t.assert_true(ctype in [
				"is_attacker", "is_defender", "hp_pct_lte", "hp_pct_gte", "terrain_is",
				"weapon_category_is", "target_has_tag", "adjacent_ally_count_gte",
			], "Skill '%s' has unsupported condition '%s'" % [skill_id, ctype])
		for effect: Dictionary in skill.effects:
			var stat_name: String = String(effect.get("stat", ""))
			var op: String = String(effect.get("op", "add"))
			t.assert_true(SUPPORTED_EFFECT_STATS.has(stat_name),
				"Skill '%s' has unsupported effect stat '%s'" % [skill_id, stat_name])
			t.assert_true(op in ["add", "mul", "override"],
				"Skill '%s' has unsupported op '%s'" % [skill_id, op])

	# Every new skill should actually be wired to at least one item or character.
	var used_skills: Dictionary = {}
	for item_id: String in EXPECTED_ITEMS.keys():
		var item: ItemDef = reg.get_item_def(item_id)
		if item != null:
			for sid: String in item.granted_skills:
				used_skills[sid] = true
	for char_id: String in EXPECTED_CHARACTER_IDS:
		var ch: CharacterDef = reg.get_character_def(char_id)
		if ch != null:
			for sid: String in ch.personal_skills:
				used_skills[sid] = true
	for skill_id: String in EXPECTED_SKILL_IDS:
		t.assert_true(used_skills.has(skill_id), "Skill '%s' is not referenced by any item or character" % skill_id)


func _test_icons(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	for item_id: String in EXPECTED_ITEMS.keys():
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
		t.assert_gte(used_rect.size.x, 96, "Icon content too small for " + item_id)
		t.assert_gte(used_rect.size.y, 96, "Icon content too small for " + item_id)
		var corner: Color = img.get_pixel(0, 0)
		t.assert_lt(corner.a, 0.5, "Icon corner should be transparent for " + item_id)
		var item: ItemDef = reg.get_item_def(item_id)
		var tex: Texture2D = IconLibrary.get_item_icon(item)
		t.assert_not_null(tex, "IconLibrary should resolve icon texture for " + item_id)
		if tex != null:
			t.assert_eq(String(tex.resource_path), icon_res_path, "Direct item icon should be preferred for " + item_id)


func _test_characters(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)
	var ruleset: RulesetDef = reg.get_ruleset()
	var slot_rules: Dictionary = ruleset.slot_rules

	for char_id: String in EXPECTED_CHARACTER_IDS:
		var ch: CharacterDef = reg.get_character_def(char_id)
		t.assert_not_null(ch, "Missing new character " + char_id)
		if ch == null:
			continue
		t.assert_eq(ch.faction, "player", "New character '%s' should be player faction" % char_id)
		var cls: ClassDef = reg.get_class_def(ch.starting_class_id)
		t.assert_not_null(cls, "Character '%s' class must resolve" % char_id)
		if cls == null:
			continue
		t.assert_true(ch.portrait_id.strip_edges() != "", "Character '%s' needs portrait_id" % char_id)
		t.assert_true(ch.sprite_id.strip_edges() != "", "Character '%s' needs sprite_id" % char_id)
		for sid: String in ch.personal_skills:
			t.assert_not_null(reg.get_skill_def(sid), "Character '%s' personal skill '%s'" % [char_id, sid])

		# Validate equipment slot rules, item types, and weapon permissions.
		var has_new_item: bool = false
		for slot_key: Variant in ch.starting_equipment.keys():
			var slot_id: String = String(slot_key)
			var item_id: String = String(ch.starting_equipment[slot_key])
			var item: ItemDef = reg.get_item_def(item_id)
			t.assert_not_null(item, "Character '%s' equipment item '%s'" % [char_id, item_id])
			if item == null:
				continue
			if EXPECTED_ITEMS.has(item_id):
				has_new_item = true
			t.assert_true(slot_rules.has(slot_id), "Unknown equipment slot '%s' for %s" % [slot_id, char_id])
			if slot_rules.has(slot_id):
				var allowed: Variant = (slot_rules[slot_id] as Dictionary).get("allowed_item_types", [])
				t.assert_true(allowed is Array and (allowed as Array).has(item.item_type),
					"Item '%s' type '%s' disallowed in slot '%s'" % [item_id, item.item_type, slot_id])
			if item.is_weapon():
				t.assert_true(cls.can_use_weapon(item.weapon_category),
					"Class '%s' cannot use weapon '%s'" % [cls.id, item_id])
		t.assert_true(has_new_item, "Character '%s' starting equipment should showcase a new item" % char_id)
		for bag_item_id: String in ch.starting_bag:
			var bag_item: ItemDef = reg.get_item_def(bag_item_id)
			t.assert_not_null(bag_item, "Character '%s' bag item '%s'" % [char_id, bag_item_id])
			if EXPECTED_ITEMS.has(bag_item_id):
				has_new_item = true
		t.assert_true(has_new_item, "Character '%s' should showcase new items" % char_id)
		t.assert_lte(ch.starting_bag.size(), ruleset.bag_capacity, "Bag over capacity for " + char_id)

		# Spawn a real UnitInstance from the character's data.
		var spawn_data: Dictionary = {
			"unit_id": "test_" + char_id,
			"character_id": char_id,
			"faction": "player",
			"x": 0,
			"y": 0,
		}
		var unit: UnitInstance = UnitInstance.create_from_spawn(spawn_data, reg)
		t.assert_not_null(unit, "UnitInstance should spawn for " + char_id)
		if unit == null:
			continue
		t.assert_eq(unit.active_class_id, ch.starting_class_id)
		t.assert_gte(unit.hp, 1, "Spawned unit should have positive HP")
		t.assert_eq(unit.bag.size(), ch.starting_bag.size(), "Bag should populate for " + char_id)

		for slot_key: Variant in ch.starting_equipment.keys():
			var slot_id: String = String(slot_key)
			var expected_item_id: String = String(ch.starting_equipment[slot_key])
			var equipped: ItemInstance = unit.get_equipped(slot_id)
			t.assert_not_null(equipped, "Unit '%s' missing equipped %s" % [char_id, slot_id])
			if equipped != null:
				t.assert_eq(equipped.item_id, expected_item_id)
				var item_def: ItemDef = reg.get_item_def(equipped.item_id)
				t.assert_true(unit.can_equip_item(item_def, slot_id, reg),
					"Unit '%s' cannot equip '%s' in %s" % [char_id, equipped.item_id, slot_id])
		var active_skills: Array[String] = unit.get_active_skill_ids(reg)
		t.assert_true(not active_skills.is_empty(), "Spawned unit should have active skills")
		for sid: String in active_skills:
			t.assert_not_null(reg.get_skill_def(sid), "Active skill '%s' must resolve" % sid)


func _test_map_schema(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var mdef: MapDef = reg.get_map_def(MAP_ID)
	t.assert_not_null(mdef, "Map armory_trials should load")
	if mdef == null:
		return
	t.assert_eq(mdef.id, MAP_ID)
	t.assert_eq(mdef.width, 20)
	t.assert_eq(mdef.height, 16)
	t.assert_eq(mdef.default_terrain, "plains")
	t.assert_eq(mdef.backdrop_id, "border_crossing")
	t.assert_true(mdef.factions.has("player") and mdef.factions.has("enemy"), "Both factions required")

	var objective: Dictionary = mdef.objective
	t.assert_eq(String(objective.get("type", "")), "defeat_boss")
	t.assert_true(String(objective.get("label", "")).strip_edges() != "", "Objective needs a label")
	var boss_id: String = String(objective.get("boss_id", ""))
	t.assert_true(boss_id != "", "defeat_boss objective requires boss_id")
	var boss_matches_spawn: bool = false
	for spawn: Dictionary in mdef.spawns:
		if String(spawn.get("unit_id", "")) == boss_id:
			boss_matches_spawn = true
			break
	t.assert_true(boss_matches_spawn, "boss_id must match a top-level spawn unit_id")

	t.assert_gte(mdef.reinforcements.size(), 2, "Expected at least 2 reinforcement waves")
	var reinf_turns: Array[int] = []
	for entry: Dictionary in mdef.reinforcements:
		var turn: int = int(entry.get("turn", 0))
		reinf_turns.append(turn)
		t.assert_true(turn >= 1, "Reinforcement turn must be >= 1")
		t.assert_eq(String(entry.get("faction", "")), "enemy", "Reinforcements should be enemy faction")
		var rspawns: Variant = entry.get("spawns", [])
		t.assert_true(rspawns is Array and not (rspawns as Array).is_empty(),
			"Reinforcement wave needs spawns")
	t.assert_true(reinf_turns.has(2), "Expected a turn-2 reinforcement wave")
	t.assert_true(reinf_turns.has(3), "Expected a turn-3 reinforcement wave")

	for field_name: String in ["intro_cutscene", "outro_victory", "outro_defeat"]:
		var beats: Array = _get_beat_array(mdef, field_name)
		t.assert_gte(beats.size(), 2, "%s should have at least 2 beats" % field_name)
		for beat_raw: Variant in beats:
			t.assert_true(beat_raw is Dictionary, "Cutscene beat must be Dictionary")
			if not (beat_raw is Dictionary):
				continue
			var beat: Dictionary = beat_raw as Dictionary
			var kind: String = String(beat.get("kind", ""))
			t.assert_true(DataRegistry.SUPPORTED_CUTSCENE_KINDS.has(kind),
				"Invalid cutscene kind '%s' in %s" % [kind, field_name])
			var background: String = String(beat.get("background", ""))
			t.assert_true(background in ["border_crossing", "armory"],
				"Cutscene backdrop should be the crossing or the armory, got '%s'" % background)
			t.assert_true(String(beat.get("text", "")).strip_edges() != ""
				or String(beat.get("title", "")).strip_edges() != "",
				"Cutscene beat needs text or title in %s" % field_name)

	# Every terrain id used by tiles must exist.
	for tile: Dictionary in mdef.tiles:
		var tid: String = String(tile.get("terrain", ""))
		t.assert_not_null(reg.get_terrain(tid), "Tile terrain '%s' must exist" % tid)
	t.assert_true(reg.get_terrain(mdef.default_terrain) != null)


func _test_map_spawns(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var mdef: MapDef = reg.get_map_def(MAP_ID)
	t.assert_not_null(mdef)
	if mdef == null:
		return
	var tile_map: Dictionary = mdef.get_tile_map()

	var player_count: int = 0
	var enemy_count: int = 0
	var new_char_spawned: Dictionary = {}
	var seen_unit_ids: Dictionary = {}
	var seen_positions: Dictionary = {}

	var all_spawns: Array[Dictionary] = []
	for spawn: Dictionary in mdef.spawns:
		all_spawns.append(spawn)
	for entry: Dictionary in mdef.reinforcements:
		var rspawns: Variant = entry.get("spawns", [])
		if rspawns is Array:
			for raw_spawn: Variant in rspawns:
				if raw_spawn is Dictionary:
					all_spawns.append(raw_spawn as Dictionary)

	for spawn: Dictionary in all_spawns:
		var uid: String = String(spawn.get("unit_id", ""))
		var cid: String = String(spawn.get("character_id", ""))
		var faction: String = String(spawn.get("faction", ""))
		var sx: int = int(spawn.get("x", -1))
		var sy: int = int(spawn.get("y", -1))
		t.assert_true(uid != "", "Spawn missing unit_id")
		t.assert_false(seen_unit_ids.has(uid), "Duplicate unit_id '%s'" % uid)
		seen_unit_ids[uid] = true
		t.assert_true(sx >= 0 and sx < mdef.width and sy >= 0 and sy < mdef.height,
			"Spawn '%s' out of bounds at (%d,%d)" % [uid, sx, sy])
		var pos: Vector2i = Vector2i(sx, sy)
		t.assert_false(seen_positions.has(pos), "Two spawns share tile %s" % str(pos))
		seen_positions[pos] = uid

		var ch: CharacterDef = reg.get_character_def(cid)
		t.assert_not_null(ch, "Spawn '%s' unknown character '%s'" % [uid, cid])
		if ch == null:
			continue
		var cls: ClassDef = reg.get_class_def(ch.starting_class_id)
		t.assert_not_null(cls, "Character '%s' class must resolve" % cid)
		if cls == null:
			continue
		var terrain_id: String = mdef.default_terrain
		if tile_map.has(pos):
			terrain_id = String(((tile_map[pos] as Dictionary)).get("terrain", mdef.default_terrain))
		var tdef: TerrainDef = reg.get_terrain(terrain_id)
		t.assert_not_null(tdef, "Spawn '%s' terrain '%s' must exist" % [uid, terrain_id])
		if tdef != null:
			t.assert_gte(tdef.get_move_cost(cls.movement_type), 0,
				"Spawn '%s' (%s) on impassable '%s' for %s" % [uid, cid, terrain_id, cls.movement_type])
		t.assert_true(faction == "player" or faction == "enemy", "Unexpected spawn faction '%s'" % faction)

	for spawn: Dictionary in mdef.spawns:
		var faction: String = String(spawn.get("faction", ""))
		if faction == "player":
			player_count += 1
		elif faction == "enemy":
			enemy_count += 1
		var cid: String = String(spawn.get("character_id", ""))
		if EXPECTED_CHARACTER_IDS.has(cid):
			new_char_spawned[cid] = true

	t.assert_eq(player_count, 5, "Map should have 5 player units (the four recruits and Rowan)")
	t.assert_gte(enemy_count, 6, "Map needs 6-9 initial enemies")
	t.assert_lte(enemy_count, 9, "Map needs 6-9 initial enemies")
	t.assert_eq(new_char_spawned.size(), EXPECTED_CHARACTER_IDS.size(),
		"Map should field all 4 new characters")
	t.assert_true(seen_unit_ids.has(String(mdef.objective.get("boss_id", ""))),
		"Boss unit_id must exist in spawns")


func _test_balance(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var weapon_count: int = 0
	var saw_high_crit: bool = false
	var saw_effective: bool = false
	var saw_long_range: bool = false
	var saw_stat_bonus: bool = false
	var categories_seen: Dictionary = {}

	for id: String in WEAPON_IDS:
		var item: ItemDef = reg.get_item_def(id)
		t.assert_not_null(item, "Missing weapon " + id)
		if item == null:
			continue
		weapon_count += 1
		categories_seen[item.weapon_category] = true
		t.assert_true(item.might > 0, "Weapon '%s' must have positive might" % id)
		t.assert_lte(item.might, 15, "Weapon '%s' might %d is absurdly high" % [id, item.might])
		t.assert_gte(item.hit, 55, "Weapon '%s' hit %d is absurdly low" % [id, item.hit])
		t.assert_lte(item.hit, 100, "Weapon '%s' hit %d exceeds 100" % [id, item.hit])
		t.assert_gte(item.crit, 0, "Weapon '%s' crit must be >= 0" % id)
		t.assert_lte(item.crit, 30, "Weapon '%s' crit %d is absurdly high" % [id, item.crit])
		t.assert_gte(item.weight, 1, "Weapon '%s' weight must be >= 1" % id)
		t.assert_lte(item.weight, 15, "Weapon '%s' weight %d is absurdly high" % [id, item.weight])
		t.assert_true(item.max_uses >= 5, "Weapon '%s' uses too low" % id)
		var stat_bonus_total: int = 0
		for stat_key: Variant in item.stat_bonuses.keys():
			var stat_name: String = String(stat_key)
			t.assert_true(stat_name in UnitInstance.STAT_KEYS,
				"Weapon '%s' stat_bonus '%s' is not a unit stat" % [id, stat_name])
			stat_bonus_total += absi(int(item.stat_bonuses[stat_key]))
		t.assert_lte(stat_bonus_total, 4, "Weapon '%s' stat bonuses too large" % id)
		if not item.stat_bonuses.is_empty():
			saw_stat_bonus = true
		if item.crit >= 15:
			saw_high_crit = true
		if not item.effective_against.is_empty():
			saw_effective = true
		if item.max_range >= 3:
			saw_long_range = true

	t.assert_eq(weapon_count, WEAPON_IDS.size())
	for cat: String in ["sword", "lance", "axe", "bow", "tome"]:
		t.assert_true(categories_seen.has(cat), "Missing new weapon category: " + cat)
	t.assert_true(saw_high_crit, "Expected at least one high-crit weapon")
	t.assert_true(saw_effective, "Expected at least one effective-against weapon")
	t.assert_true(saw_long_range, "Expected at least one range-3 weapon")
	t.assert_true(saw_stat_bonus, "Expected at least one weapon with stat bonuses")

	for id: String in ACCESSORY_IDS:
		var acc: ItemDef = reg.get_item_def(id)
		t.assert_not_null(acc, "Missing accessory " + id)
		if acc == null:
			continue
		t.assert_true(acc.is_accessory())
		t.assert_eq(acc.max_uses, -1, "Accessory '%s' max_uses must be -1" % id)
		t.assert_lte(acc.weight, 4, "Accessory '%s' too heavy" % id)
		var acc_bonus_total: int = 0
		for stat_key: Variant in acc.stat_bonuses.keys():
			var stat_name: String = String(stat_key)
			t.assert_true(stat_name in UnitInstance.STAT_KEYS,
				"Accessory '%s' stat_bonus '%s' is not a unit stat" % [id, stat_name])
			acc_bonus_total += absi(int(acc.stat_bonuses[stat_key]))
		t.assert_lte(acc_bonus_total, 5, "Accessory '%s' stat bonuses too large" % id)

	for id: String in CONSUMABLE_IDS:
		var cons: ItemDef = reg.get_item_def(id)
		t.assert_not_null(cons, "Missing consumable " + id)
		if cons == null:
			continue
		t.assert_true(cons.is_consumable())
		t.assert_eq(String(cons.effect.get("type", "")), "heal_hp")
		var amount: int = int(cons.effect.get("amount", 0))
		t.assert_gt(amount, 0, "Consumable '%s' heal amount must be > 0" % id)
		t.assert_lte(amount, 50, "Consumable '%s' heal amount %d is excessive" % [id, amount])
		t.assert_true(cons.max_uses >= 1, "Consumable '%s' needs at least 1 use" % id)
		t.assert_lte(cons.max_uses, 4, "Consumable '%s' uses too high" % id)


func _test_anti_stall_guards(t: TestContext) -> void:
	# Playtest regression guards: boss must not camp a healing tile while the
	# player squad fields armor-effective and magical backup with deep weapon uses.
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors)

	var mdef: MapDef = reg.get_map_def(MAP_ID)
	t.assert_not_null(mdef)
	if mdef == null:
		return
	var tile_map: Dictionary = mdef.get_tile_map()
	var boss_id: String = String(mdef.objective.get("boss_id", ""))
	var boss_spawn: Dictionary = {}
	for spawn: Dictionary in mdef.spawns:
		if String(spawn.get("unit_id", "")) == boss_id:
			boss_spawn = spawn
			break
	t.assert_false(boss_spawn.is_empty(), "Boss spawn must exist for anti-stall check")
	if not boss_spawn.is_empty():
		var boss_pos: Vector2i = Vector2i(int(boss_spawn.get("x", -1)), int(boss_spawn.get("y", -1)))
		var boss_terrain_id: String = mdef.default_terrain
		if tile_map.has(boss_pos):
			boss_terrain_id = String((tile_map[boss_pos] as Dictionary).get("terrain", mdef.default_terrain))
		var boss_terrain: TerrainDef = reg.get_terrain(boss_terrain_id)
		t.assert_not_null(boss_terrain, "Boss terrain must resolve")
		if boss_terrain != null:
			t.assert_eq(boss_terrain.heal_pct, 0,
				"Boss must not start on a healing terrain (fort) to avoid attrition locks")
			t.assert_ne(boss_terrain_id, "fort", "Boss should stand on road/plains, not a fort")

	var player_spawn_count: int = 0
	var squad_has_magic: bool = false
	var squad_has_armor_effective: bool = false
	var total_weapon_uses: int = 0
	for spawn: Dictionary in mdef.spawns:
		if String(spawn.get("faction", "")) != "player":
			continue
		player_spawn_count += 1
		var ch: CharacterDef = reg.get_character_def(String(spawn.get("character_id", "")))
		t.assert_not_null(ch, "Player spawn character must resolve")
		if ch == null:
			continue
		var weapon_ids: Array[String] = []
		for slot_key: Variant in ch.starting_equipment.keys():
			var item_id: String = String(ch.starting_equipment[slot_key])
			var item: ItemDef = reg.get_item_def(item_id)
			if item != null and item.is_weapon():
				weapon_ids.append(item_id)
		for bag_id: String in ch.starting_bag:
			var item: ItemDef = reg.get_item_def(bag_id)
			if item != null and item.is_weapon():
				weapon_ids.append(bag_id)
		t.assert_gte(weapon_ids.size(), 2,
			"Player character '%s' should carry a backup weapon" % ch.id)
		var has_equipped_weapon: bool = false
		for slot_key: Variant in ch.starting_equipment.keys():
			var item_id: String = String(ch.starting_equipment[slot_key])
			var item: ItemDef = reg.get_item_def(item_id)
			if item != null and item.is_weapon():
				has_equipped_weapon = true
		t.assert_true(has_equipped_weapon, "Player character '%s' should start weapon-equipped" % ch.id)
		for weapon_id: String in weapon_ids:
			var weapon: ItemDef = reg.get_item_def(weapon_id)
			if weapon == null:
				continue
			if weapon.damage_type == "magical":
				squad_has_magic = true
			if weapon.effective_against.has("armored"):
				squad_has_armor_effective = true
			if weapon.max_uses > 0:
				total_weapon_uses += weapon.max_uses

	t.assert_gte(player_spawn_count, 3, "Expected at least 3 player spawns")
	t.assert_true(squad_has_magic, "Player squad needs magical backup for high-Def bosses")
	t.assert_true(squad_has_armor_effective, "Player squad needs an armored-effective backup weapon")
	t.assert_gte(total_weapon_uses, 150,
		"Player squad total weapon durability should exceed 150 uses to avoid depletion locks")
	# Tuned showcase roster: Faye opens with stalker_bow so she can hurt armored
	# targets, and Cedric carries the piercing_rapier as an anti-armor sidegrade.
	var faye: CharacterDef = reg.get_character_def("faye")
	t.assert_not_null(faye)
	if faye != null:
		t.assert_eq(String(faye.starting_equipment.get("weapon", "")), "stalker_bow")
	var cedric: CharacterDef = reg.get_character_def("cedric")
	t.assert_not_null(cedric)
	if cedric != null:
		t.assert_true(cedric.starting_bag.has("piercing_rapier"),
			"Cedric should carry piercing_rapier as armor-effective backup")


func _test_showcase_items_fielded(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "All packs should load with zero errors for showcase ownership check")

	var mdef: MapDef = reg.get_map_def(MAP_ID)
	t.assert_not_null(mdef, "armory_trials map must resolve for showcase ownership check")
	if mdef == null:
		return
	var ruleset: RulesetDef = reg.get_ruleset()
	var fielded_items: Dictionary = {}

	var all_spawns: Array[Dictionary] = []
	for spawn: Dictionary in mdef.spawns:
		all_spawns.append(spawn)
	for entry: Dictionary in mdef.reinforcements:
		var rspawns: Variant = entry.get("spawns", [])
		if rspawns is Array:
			for raw_spawn: Variant in rspawns:
				if raw_spawn is Dictionary:
					all_spawns.append(raw_spawn as Dictionary)

	for spawn: Dictionary in all_spawns:
		var cid: String = String(spawn.get("character_id", ""))
		var ch: CharacterDef = reg.get_character_def(cid)
		if ch == null:
			continue
		t.assert_lte(ch.starting_bag.size(), ruleset.bag_capacity,
			"Spawned character '%s' bag exceeds capacity" % cid)
		var cls: ClassDef = reg.get_class_def(ch.starting_class_id)
		for slot_key: Variant in ch.starting_equipment.keys():
			var item_id: String = String(ch.starting_equipment[slot_key])
			fielded_items[item_id] = true
			var item: ItemDef = reg.get_item_def(item_id)
			if item != null and item.is_weapon() and cls != null:
				t.assert_true(cls.can_use_weapon(item.weapon_category),
					"Character '%s' equips incompatible weapon '%s'" % [cid, item_id])
		for bag_id: String in ch.starting_bag:
			fielded_items[bag_id] = true
			var bag_item: ItemDef = reg.get_item_def(bag_id)
			t.assert_not_null(bag_item,
				"Spawned character '%s' bag item '%s' must resolve" % [cid, bag_id])
			if bag_item != null and bag_item.is_weapon() and cls != null:
				t.assert_true(cls.can_use_weapon(bag_item.weapon_category),
					"Character '%s' carries incompatible bag weapon '%s'" % [cid, bag_id])

	for item_id: String in SHOWCASE_UNLOCKED_ITEM_IDS:
		t.assert_true(fielded_items.has(item_id),
			"Unlocked showcase item '%s' must be fielded on an armory_trials unit" % item_id)


func _get_beat_array(mdef: MapDef, field_name: String) -> Array:
	match field_name:
		"intro_cutscene":
			return mdef.intro_cutscene
		"outro_victory":
			return mdef.outro_victory
		"outro_defeat":
			return mdef.outro_defeat
	return []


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
