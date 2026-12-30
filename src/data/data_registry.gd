class_name DataRegistry
extends RefCounted
## Layered JSON data pack loader, merger, and cross-reference validator.
## Loads res://data/base/ first, then discovered mod packs from user://mods/,
## res://mods/, and optional extra_pack_dirs sorted by manifest load_order then id.

const UiSkinRules := preload("res://src/data/ui_skin_rules.gd")
const BASE_PACK_DIR: String = "res://data/base"
const USER_MODS_DIR: String = "user://mods"
const RES_MODS_DIR: String = "res://mods"
const SUPPORTED_SKILL_TRIGGERS: PackedStringArray = [
	"on_forecast",
	"on_attack",
	"on_defend",
	"on_hit",
	"on_kill",
	"on_turn_start",
	"on_turn_end",
	"on_combat_end",
]
const SUPPORTED_OBJECTIVE_TYPES: PackedStringArray = [
	"rout",
	"defeat_boss",
	"survive_turns",
	"seize",
]
const SUPPORTED_CUTSCENE_KINDS: PackedStringArray = [
	"dialogue",
	"narration",
	"title_card",
]
const SUPPORTED_SKILL_EFFECT_OPS: PackedStringArray = [
	"add",
	"mul",
	"override",
]
const SUPPORTED_SKILL_CONDITION_TYPES: PackedStringArray = [
	"is_attacker",
	"is_defender",
	"hp_pct_lte",
	"hp_pct_gte",
	"terrain_is",
	"weapon_category_is",
	"target_has_tag",
	"adjacent_ally_count_gte",
	"elevation_diff_gte",
]
## Effect scope -> triggers that can reach units other than the skill's owner.
const SUPPORTED_SKILL_EFFECT_SCOPES: Dictionary = {
	"self": [],
	"adjacent_allies": ["on_hit", "on_turn_start", "on_turn_end"],
	"target_adjacent_enemies": ["on_hit"],
}
const SUPPORTED_SCOPED_EFFECT_STATS: PackedStringArray = [
	"heal_hp",
	"heal_pct",
	"damage_out",
	"status",
]
const SUPPORTED_CONSUMABLE_EFFECT_TYPES: PackedStringArray = [
	"heal_hp",
	"heal_ally",
	"apply_status",
	"cure_status",
]

var _manifests: Array[ManifestDef] = []
var _ruleset: RulesetDef = RulesetDef.new()
var _terrains: Dictionary = {}
var _classes: Dictionary = {}
var _characters: Dictionary = {}
var _items: Dictionary = {}
var _skills: Dictionary = {}
var _raw_skills: Dictionary = {}
var _maps: Dictionary = {}
var _raw_maps: Dictionary = {}
## Map id -> position of the pack that introduced it.
var _map_pack_index: Dictionary = {}
## Pack id -> how many new entries it brought into each category.
var _pack_content: Dictionary = {}
## UI skin id -> its JSON object, with full texture and font paths.
var _ui_skins: Dictionary = {}


func load_all(extra_pack_dirs: Array[String] = []) -> Array[String]:
	var errors: Array[String] = []
	_clear()

	var ordered_packs: Array[ManifestDef] = []

	# 1. Load base pack manifest first.
	var base_manifest: ManifestDef = _load_manifest(BASE_PACK_DIR, errors)
	if base_manifest != null:
		ordered_packs.append(base_manifest)

	# 2. Discover mod packs from user://mods/, res://mods/, and extra_pack_dirs.
	var mod_dirs: Array[String] = []
	var seen_dirs: Dictionary = { _normalize_dir(BASE_PACK_DIR): true }

	for root_dir: String in [USER_MODS_DIR, RES_MODS_DIR]:
		for sub_dir: String in _discover_mod_subdirs(root_dir):
			var norm_sub: String = _normalize_dir(sub_dir)
			if not seen_dirs.has(norm_sub):
				seen_dirs[norm_sub] = true
				mod_dirs.append(norm_sub)

	for extra_dir: String in extra_pack_dirs:
		var norm_extra: String = _normalize_dir(extra_dir)
		if norm_extra != "" and not seen_dirs.has(norm_extra):
			seen_dirs[norm_extra] = true
			mod_dirs.append(norm_extra)

	var mod_manifests: Array[ManifestDef] = []
	for mod_dir: String in mod_dirs:
		var m: ManifestDef = _load_manifest(mod_dir, errors)
		if m != null:
			mod_manifests.append(m)

	mod_manifests.sort_custom(_compare_manifests)
	for m: ManifestDef in mod_manifests:
		ordered_packs.append(m)

	_manifests = ordered_packs

	# 3. Validate manifest dependencies.
	var loaded_manifest_ids: Dictionary = {}
	for m: ManifestDef in _manifests:
		loaded_manifest_ids[m.id] = true
	for m: ManifestDef in _manifests:
		for dep_id: String in m.dependencies:
			if not loaded_manifest_ids.has(dep_id):
				errors.append("Pack '%s' depends on missing pack '%s'." % [m.id, dep_id])

	# 4. Accumulate and merge raw dictionaries in pack order.
	var raw_ruleset: Dictionary = {}
	var raw_terrains: Dictionary = {}
	var raw_classes: Dictionary = {}
	var raw_characters: Dictionary = {}
	var raw_items: Dictionary = {}
	var raw_skills: Dictionary = {}
	var raw_maps: Dictionary = {}

	var merged: Dictionary = {
		"maps": raw_maps, "classes": raw_classes, "characters": raw_characters,
		"items": raw_items, "skills": raw_skills, "terrains": raw_terrains,
	}
	for manifest: ManifestDef in _manifests:
		var pdir: String = manifest.pack_dir
		var added: Dictionary = {}
		for category: String in merged:
			added[category] = -(merged[category] as Dictionary).size()
		_merge_ruleset_file(pdir + "/ruleset.json", raw_ruleset, errors)
		_merge_collection_file(pdir + "/terrains.json", raw_terrains, errors)
		_merge_collection_file(pdir + "/classes.json", raw_classes, errors)
		_merge_collection_file(pdir + "/characters.json", raw_characters, errors)
		_merge_collection_file(pdir + "/items.json", raw_items, errors)
		_merge_collection_file(pdir + "/skills.json", raw_skills, errors)
		_merge_maps_dir(pdir + "/maps", raw_maps, errors)
		_merge_ui_skins_dir(pdir, errors)
		for map_id: Variant in raw_maps.keys():
			if not _map_pack_index.has(String(map_id)):
				_map_pack_index[String(map_id)] = _manifests.find(manifest)
		for category: String in merged:
			added[category] = int(added[category]) + (merged[category] as Dictionary).size()
		_pack_content[manifest.id] = added

	# 5. Hydrate typed schema instances.
	_ruleset = RulesetDef.from_dict(raw_ruleset)

	for tid: Variant in raw_terrains.keys():
		var tdict: Variant = raw_terrains[tid]
		if tdict is Dictionary:
			_terrains[String(tid)] = TerrainDef.from_dict(tdict)

	for cid: Variant in raw_classes.keys():
		var cdict: Variant = raw_classes[cid]
		if cdict is Dictionary:
			_classes[String(cid)] = ClassDef.from_dict(cdict)

	for chid: Variant in raw_characters.keys():
		var chdict: Variant = raw_characters[chid]
		if chdict is Dictionary:
			_characters[String(chid)] = CharacterDef.from_dict(chdict)

	for iid: Variant in raw_items.keys():
		var idict: Variant = raw_items[iid]
		if idict is Dictionary:
			_items[String(iid)] = ItemDef.from_dict(idict)

	_raw_skills = raw_skills.duplicate(true)
	for sid: Variant in raw_skills.keys():
		var sdict: Variant = raw_skills[sid]
		if sdict is Dictionary:
			_skills[String(sid)] = SkillDef.from_dict(sdict)

	_raw_maps = raw_maps.duplicate(true)
	for mid: Variant in raw_maps.keys():
		var mdict: Variant = raw_maps[mid]
		if mdict is Dictionary:
			_maps[String(mid)] = MapDef.from_dict(mdict)

	# 6. Validate cross-references across all loaded definitions.
	for skin_id: String in get_ui_skin_ids():
		errors.append_array(UiSkinRules.problems(_ui_skins[skin_id] as Dictionary))
	_validate_cross_references(errors)

	return errors


func get_ruleset() -> RulesetDef:
	return _ruleset


func get_terrain(id: String) -> TerrainDef:
	if _terrains.has(id):
		return _terrains[id] as TerrainDef
	return null


func get_class_def(id: String) -> ClassDef:
	if _classes.has(id):
		return _classes[id] as ClassDef
	return null


func get_character_def(id: String) -> CharacterDef:
	if _characters.has(id):
		return _characters[id] as CharacterDef
	return null


func get_item_def(id: String) -> ItemDef:
	if _items.has(id):
		return _items[id] as ItemDef
	return null


func get_skill_def(id: String) -> SkillDef:
	if _skills.has(id):
		return _skills[id] as SkillDef
	return null


func get_map_def(id: String) -> MapDef:
	if _maps.has(id):
		return _maps[id] as MapDef
	return null


## UI skins in the order the settings menu shows them.
func get_ui_skin_ids() -> PackedStringArray:
	var ids: Array[String] = []
	ids.assign(_ui_skins.keys())
	ids.sort_custom(func(id_a: String, id_b: String) -> bool:
		var order_a: int = _ui_skin_order(id_a)
		var order_b: int = _ui_skin_order(id_b)
		return order_a < order_b if order_a != order_b else id_a < id_b
	)
	return PackedStringArray(ids)


## A copy of the skin's JSON object with full paths; empty for an unknown id.
func get_ui_skin(id: String) -> Dictionary:
	if not _ui_skins.has(id):
		return {}
	return (_ui_skins[id] as Dictionary).duplicate(true)


## Skins without an order come last.
func _ui_skin_order(id: String) -> int:
	return int((_ui_skins[id] as Dictionary).get("order", 1000))


func list_ids(category: String) -> PackedStringArray:
	var store: Dictionary = {}
	match category:
		"terrains":
			store = _terrains
		"classes":
			store = _classes
		"characters":
			store = _characters
		"items":
			store = _items
		"skills":
			store = _skills
		"maps":
			store = _maps
		_:
			return PackedStringArray()

	var result: PackedStringArray = PackedStringArray()
	for k: Variant in store.keys():
		result.append(String(k))
	result.sort()
	if category == "maps":
		var map_ids: Array[String] = []
		map_ids.assign(Array(result))
		map_ids.sort_custom(_compare_maps)
		result = PackedStringArray(map_ids)
	return result


## Maps are listed by pack, then by their optional order, then by name.
func _compare_maps(id_a: String, id_b: String) -> bool:
	var pack_a: int = int(_map_pack_index.get(id_a, 0))
	var pack_b: int = int(_map_pack_index.get(id_b, 0))
	if pack_a != pack_b:
		return pack_a < pack_b
	var map_a: MapDef = _maps[id_a] as MapDef
	var map_b: MapDef = _maps[id_b] as MapDef
	if map_a.order != map_b.order:
		return map_a.order < map_b.order
	if map_a.name != map_b.name:
		return map_a.name.naturalnocasecmp_to(map_b.name) < 0
	return id_a < id_b


func get_manifests() -> Array[ManifestDef]:
	var copy: Array[ManifestDef] = []
	for m: ManifestDef in _manifests:
		copy.append(m)
	return copy


## How many maps, classes, characters, items, skills and terrains a pack added, by category.
func get_pack_content(pack_id: String) -> Dictionary:
	return (_pack_content.get(pack_id, {}) as Dictionary).duplicate()


func _clear() -> void:
	_manifests.clear()
	_ruleset = RulesetDef.new()
	_terrains.clear()
	_classes.clear()
	_characters.clear()
	_items.clear()
	_skills.clear()
	_raw_skills.clear()
	_maps.clear()
	_raw_maps.clear()
	_map_pack_index.clear()
	_pack_content.clear()
	_ui_skins.clear()


func _normalize_dir(path: String) -> String:
	var trimmed: String = path.strip_edges()
	while trimmed.ends_with("/") and trimmed.length() > 1 and not trimmed.ends_with("://"):
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	return trimmed


func _discover_mod_subdirs(root_dir: String) -> Array[String]:
	var found: Array[String] = []
	var dir: DirAccess = DirAccess.open(root_dir)
	if dir == null:
		return found

	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var candidate: String = _normalize_dir(root_dir) + "/" + entry
			if FileAccess.file_exists(candidate + "/manifest.json"):
				found.append(candidate)
		entry = dir.get_next()
	dir.list_dir_end()

	found.sort()
	return found


func _load_manifest(pack_dir: String, errors: Array[String]) -> ManifestDef:
	var manifest_path: String = pack_dir + "/manifest.json"
	if not FileAccess.file_exists(manifest_path):
		errors.append("Missing manifest.json in pack directory '%s'." % pack_dir)
		return null

	var parsed: Variant = _read_json_file(manifest_path, errors)
	if not (parsed is Dictionary):
		errors.append("Invalid manifest.json in '%s': root must be a JSON object." % pack_dir)
		return null

	var dict_data: Dictionary = (parsed as Dictionary).duplicate(true)
	dict_data["pack_dir"] = pack_dir
	var manifest: ManifestDef = ManifestDef.from_dict(dict_data)
	if manifest.id == "":
		errors.append("Manifest in '%s' is missing required 'id' field." % pack_dir)
		return null
	return manifest


func _compare_manifests(a: ManifestDef, b: ManifestDef) -> bool:
	if a.load_order != b.load_order:
		return a.load_order < b.load_order
	return a.id < b.id


func _read_json_file(path: String, errors: Array[String]) -> Variant:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("Failed to open JSON file '%s'." % path)
		return null
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(text)
	if parse_err != OK:
		errors.append("JSON parse error in '%s' at line %d: %s" % [
			path, json.get_error_line(), json.get_error_message()
		])
		return null
	return json.data


func _merge_ruleset_file(path: String, target: Dictionary, errors: Array[String]) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = _read_json_file(path, errors)
	if parsed == null:
		return
	if not (parsed is Dictionary):
		errors.append("Ruleset file '%s' must contain a JSON object." % path)
		return

	var incoming: Dictionary = (parsed as Dictionary).duplicate(true)
	var replace_all: bool = bool(incoming.get("_replace", false))
	incoming.erase("_replace")
	if replace_all:
		target.clear()
	for k: Variant in incoming.keys():
		target[String(k)] = incoming[k]


func _merge_collection_file(path: String, target: Dictionary, errors: Array[String]) -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = _read_json_file(path, errors)
	if parsed == null:
		return

	if parsed is Dictionary:
		var dict_root: Dictionary = parsed as Dictionary
		for raw_key: Variant in dict_root.keys():
			var entry_val: Variant = dict_root[raw_key]
			if not (entry_val is Dictionary):
				errors.append("Entry '%s' in '%s' must be a JSON object." % [str(raw_key), path])
				continue
			var entry: Dictionary = (entry_val as Dictionary).duplicate(true)
			var entity_id: String = String(entry.get("id", String(raw_key)))
			if entity_id == "":
				errors.append("Entry in '%s' is missing an 'id'." % path)
				continue
			entry["id"] = entity_id
			_merge_entity(target, entity_id, entry)
	elif parsed is Array:
		var arr_root: Array = parsed as Array
		for i: int in range(arr_root.size()):
			var entry_val: Variant = arr_root[i]
			if not (entry_val is Dictionary):
				errors.append("Array element %d in '%s' must be a JSON object." % [i, path])
				continue
			var entry: Dictionary = (entry_val as Dictionary).duplicate(true)
			var entity_id: String = String(entry.get("id", ""))
			if entity_id == "":
				errors.append("Array element %d in '%s' is missing an 'id'." % [i, path])
				continue
			_merge_entity(target, entity_id, entry)
	else:
		errors.append("Collection file '%s' must be a JSON object or array." % path)


func _merge_maps_dir(maps_dir: String, target: Dictionary, errors: Array[String]) -> void:
	for file_name: String in _list_json_files(maps_dir):
		var full_path: String = maps_dir + "/" + file_name
		var parsed: Variant = _read_json_file(full_path, errors)
		if parsed == null:
			continue
		if not (parsed is Dictionary):
			errors.append("Map file '%s' must contain a JSON object." % full_path)
			continue
		var entry: Dictionary = (parsed as Dictionary).duplicate(true)
		var map_id: String = String(entry.get("id", file_name.get_basename()))
		if map_id == "":
			errors.append("Map file '%s' is missing an 'id'." % full_path)
			continue
		entry["id"] = map_id
		_merge_entity(target, map_id, entry)


func _merge_ui_skins_dir(pack_dir: String, errors: Array[String]) -> void:
	for file_name: String in _list_json_files(pack_dir + "/ui_skins"):
		var full_path: String = pack_dir + "/ui_skins/" + file_name
		var parsed: Variant = _read_json_file(full_path, errors)
		if parsed == null:
			continue
		if not (parsed is Dictionary):
			errors.append("UI skin file '%s' must contain a JSON object." % full_path)
			continue
		var skin: Dictionary = parsed as Dictionary
		var skin_id: String = String(skin.get("id", file_name.get_basename()))
		skin["id"] = skin_id
		UiSkinRules.resolve_paths(skin, pack_dir)
		var replace_all: bool = bool(skin.get("_replace", false))
		skin.erase("_replace")
		if replace_all or not _ui_skins.has(skin_id):
			_ui_skins[skin_id] = skin
		else:
			UiSkinRules.merge(_ui_skins[skin_id] as Dictionary, skin)


## Names of the JSON files directly in a folder, sorted. A missing folder has none.
func _list_json_files(dir_path: String) -> Array[String]:
	var json_files: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return json_files
	for file_name: String in dir.get_files():
		if file_name.ends_with(".json"):
			json_files.append(file_name)
	json_files.sort()
	return json_files


func _merge_entity(target: Dictionary, entity_id: String, incoming: Dictionary) -> void:
	var replace_all: bool = bool(incoming.get("_replace", false))
	incoming.erase("_replace")

	if replace_all or not target.has(entity_id):
		target[entity_id] = incoming
		return

	var existing: Dictionary = target[entity_id] as Dictionary
	for k: Variant in incoming.keys():
		existing[String(k)] = incoming[k]


func _map_has_unit_id(mdef: MapDef, unit_id: String) -> bool:
	if unit_id == "":
		return false
	for spawn: Dictionary in mdef.spawns:
		if String(spawn.get("unit_id", "")) == unit_id:
			return true
	for r_entry: Dictionary in mdef.reinforcements:
		var spawns_val: Variant = r_entry.get("spawns", [])
		if spawns_val is Array:
			for raw_spawn: Variant in (spawns_val as Array):
				if raw_spawn is Dictionary:
					if String((raw_spawn as Dictionary).get("unit_id", "")) == unit_id:
						return true
	return false


func _terrain_is_passable_by_any(tdef: TerrainDef) -> bool:
	if tdef == null:
		return false
	for mv_key: Variant in tdef.move_cost.keys():
		if tdef.get_move_cost(String(mv_key)) >= 0:
			return true
	return false


func _validate_cross_references(errors: Array[String]) -> void:
	# Validate terrains -> destructible HP, destroyed_terrain, and transition targets.
	for tid: Variant in _terrains.keys():
		var tdef: TerrainDef = _terrains[tid] as TerrainDef
		if tdef.max_hp < 0:
			errors.append("Terrain '%s' has negative max_hp (%d)." % [tdef.id, tdef.max_hp])
		if tdef.destroyed_terrain != "" and not _terrains.has(tdef.destroyed_terrain):
			errors.append("Terrain '%s' references unknown destroyed_terrain '%s'." % [
				tdef.id, tdef.destroyed_terrain
			])
		for tag_key: Variant in tdef.terrain_transitions.keys():
			var raw_rule: Variant = tdef.terrain_transitions[tag_key]
			if raw_rule is Dictionary:
				var target_terrain: String = String((raw_rule as Dictionary).get("target_terrain", ""))
				if target_terrain != "" and not _terrains.has(target_terrain):
					errors.append("Terrain '%s' transition '%s' references unknown target_terrain '%s'." % [
						tdef.id, String(tag_key), target_terrain
					])

	# Validate skills -> supported triggers, conditions, and effects.
	for sid: Variant in _skills.keys():
		var sdef: SkillDef = _skills[sid] as SkillDef
		if not SUPPORTED_SKILL_TRIGGERS.has(sdef.trigger):
			errors.append("Skill '%s' has unsupported trigger '%s'." % [sdef.id, sdef.trigger])

		if _raw_skills.has(sdef.id) and _raw_skills[sdef.id] is Dictionary:
			var raw_skill: Dictionary = _raw_skills[sdef.id] as Dictionary
			if raw_skill.has("conditions") and raw_skill["conditions"] != null:
				var raw_conds_val: Variant = raw_skill["conditions"]
				if not (raw_conds_val is Array):
					errors.append("Skill '%s' field 'conditions' must be an array." % sdef.id)
				else:
					var raw_conds_arr: Array = raw_conds_val as Array
					for rc_idx: int in range(raw_conds_arr.size()):
						if not (raw_conds_arr[rc_idx] is Dictionary):
							errors.append("Skill '%s' condition %d must be an object." % [sdef.id, rc_idx])
			if raw_skill.has("effects") and raw_skill["effects"] != null:
				var raw_effs_val: Variant = raw_skill["effects"]
				if not (raw_effs_val is Array):
					errors.append("Skill '%s' field 'effects' must be an array." % sdef.id)
				else:
					var raw_effs_arr: Array = raw_effs_val as Array
					for re_idx: int in range(raw_effs_arr.size()):
						if not (raw_effs_arr[re_idx] is Dictionary):
							errors.append("Skill '%s' effect %d must be an object." % [sdef.id, re_idx])

		for c_idx: int in range(sdef.conditions.size()):
			var cond: Dictionary = sdef.conditions[c_idx]
			var cond_type: String = String(cond.get("type", ""))
			if cond_type == "" or not SUPPORTED_SKILL_CONDITION_TYPES.has(cond_type):
				errors.append("Skill '%s' condition %d has unsupported type '%s'." % [
					sdef.id, c_idx, cond_type
				])
			elif cond_type == "terrain_is" or cond_type == "weapon_category_is" or cond_type == "target_has_tag":
				var cond_val: String = String(cond.get("value", ""))
				if cond_val == "":
					errors.append("Skill '%s' condition %d ('%s') requires a non-empty 'value'." % [
						sdef.id, c_idx, cond_type
					])

		for e_idx: int in range(sdef.effects.size()):
			var eff: Dictionary = sdef.effects[e_idx]
			var stat_name: String = String(eff.get("stat", ""))
			if stat_name == "":
				errors.append("Skill '%s' effect %d is missing required 'stat'." % [sdef.id, e_idx])
			var op_name: String = String(eff.get("op", ""))
			if op_name == "":
				errors.append("Skill '%s' effect %d is missing required 'op'." % [sdef.id, e_idx])
			elif not SUPPORTED_SKILL_EFFECT_OPS.has(op_name):
				errors.append("Skill '%s' effect %d has unsupported op '%s'." % [
					sdef.id, e_idx, op_name
				])
			_validate_skill_effect_scope(sdef, e_idx, eff, errors)

	# Validate classes -> skills.
	for cid: Variant in _classes.keys():
		var cdef: ClassDef = _classes[cid] as ClassDef
		for entry: Dictionary in cdef.class_skills:
			var skill_id: String = String(entry.get("skill_id", ""))
			if skill_id == "" or not _skills.has(skill_id):
				errors.append("Class '%s' references unknown skill '%s'." % [cdef.id, skill_id])

	# Validate items -> weight, item_type, and skills.
	for iid: Variant in _items.keys():
		var idef: ItemDef = _items[iid] as ItemDef
		if idef.item_type == "" and idef.category == "":
			errors.append("Item '%s' is missing required 'item_type'." % idef.id)
		if idef.weight < 0:
			errors.append("Item '%s' has negative weight (%d)." % [idef.id, idef.weight])
		for skill_id: String in idef.granted_skills:
			if not _skills.has(skill_id):
				errors.append("Item '%s' references unknown granted skill '%s'." % [idef.id, skill_id])
		if (idef.is_consumable() or idef.is_staff()) and not idef.effect.is_empty() and idef.effect.has("type"):
			var eff_type: String = String(idef.effect.get("type", ""))
			if not SUPPORTED_CONSUMABLE_EFFECT_TYPES.has(eff_type):
				errors.append("Item '%s' has unsupported consumable effect type '%s'." % [
					idef.id, eff_type
				])

	# Validate characters -> classes, items, skills.
	for chid: Variant in _characters.keys():
		var chdef: CharacterDef = _characters[chid] as CharacterDef
		var starting_class_def: ClassDef = get_class_def(chdef.starting_class_id)
		if starting_class_def == null:
			errors.append("Character '%s' references unknown starting_class_id '%s'." % [
				chdef.id, chdef.starting_class_id
			])
		for skill_id: String in chdef.personal_skills:
			if not _skills.has(skill_id):
				errors.append("Character '%s' references unknown personal skill '%s'." % [
					chdef.id, skill_id
				])
		for slot_key: Variant in chdef.starting_equipment.keys():
			var slot_id: String = String(slot_key)
			var item_id: String = String(chdef.starting_equipment[slot_key])
			if not _items.has(item_id):
				errors.append("Character '%s' starting_equipment[%s] references unknown item '%s'." % [
					chdef.id, slot_id, item_id
				])
			else:
				var idef: ItemDef = _items[item_id] as ItemDef
				if not _ruleset.equipment_slots.has(slot_id):
					errors.append("Character '%s' starting_equipment references unknown slot '%s'." % [
						chdef.id, slot_id
					])
				var slot_rule: Dictionary = _ruleset.get_slot_rule(slot_id)
				if not slot_rule.is_empty():
					var allowed: Variant = slot_rule.get("allowed_item_types", [])
					if allowed is Array and not (allowed as Array).is_empty():
						var allowed_array: Array = allowed as Array
						var type_allowed: bool = allowed_array.has(idef.item_type)
						if not type_allowed and idef.is_staff() and allowed_array.has("weapon"):
							type_allowed = true
						if not type_allowed:
							errors.append("Character '%s' equips item '%s' (type '%s') in incompatible slot '%s'." % [
								chdef.id, item_id, idef.item_type, slot_id
							])
				if (idef.is_weapon() or idef.is_staff()) and starting_class_def != null:
					if not starting_class_def.can_use_weapon(idef.weapon_category):
						errors.append("Character '%s' (class '%s') equips incompatible weapon '%s' (category '%s') in slot '%s'." % [
							chdef.id, starting_class_def.id, item_id, idef.weapon_category, slot_id
						])
		for item_id: String in chdef.starting_bag:
			if not _items.has(item_id):
				errors.append("Character '%s' starting_bag references unknown item '%s'." % [
					chdef.id, item_id
				])
		if chdef.starting_bag.size() > _ruleset.bag_capacity:
			errors.append("Character '%s' starting_bag size (%d) exceeds ruleset bag_capacity (%d)." % [
				chdef.id, chdef.starting_bag.size(), _ruleset.bag_capacity
			])

	# Validate maps -> terrains, bounds, and spawns.
	for mid: Variant in _maps.keys():
		var mdef: MapDef = _maps[mid] as MapDef
		if mdef.width <= 0 or mdef.height <= 0:
			errors.append("Map '%s' has invalid dimensions (%dx%d)." % [mdef.id, mdef.width, mdef.height])
		if not _terrains.has(mdef.default_terrain):
			errors.append("Map '%s' references unknown default_terrain '%s'." % [mdef.id, mdef.default_terrain])

		var raw_map: Dictionary = {}
		if _raw_maps.has(mdef.id) and _raw_maps[mdef.id] is Dictionary:
			raw_map = _raw_maps[mdef.id] as Dictionary

		# Validate raw cutscene/reinforcement structures so malformed JSON entries
		# skipped by typed normalization are still reported.
		for cutscene_key: String in ["intro_cutscene", "outro_victory", "outro_defeat"]:
			if not raw_map.has(cutscene_key):
				continue
			var raw_cutscene: Variant = raw_map[cutscene_key]
			if raw_cutscene == null:
				continue
			if not (raw_cutscene is Array):
				errors.append("Map '%s' %s must be an array of cutscene beat objects." % [mdef.id, cutscene_key])
				continue
			var raw_cutscene_arr: Array = raw_cutscene as Array
			for i: int in range(raw_cutscene_arr.size()):
				var raw_beat_val: Variant = raw_cutscene_arr[i]
				if not (raw_beat_val is Dictionary):
					errors.append("Map '%s' %s beat %d must be an object." % [mdef.id, cutscene_key, i])

		if raw_map.has("reinforcements"):
			var raw_reins_val: Variant = raw_map["reinforcements"]
			if raw_reins_val != null:
				if not (raw_reins_val is Array):
					errors.append("Map '%s' reinforcements must be an array of entries." % mdef.id)
				else:
					var raw_reins_arr: Array = raw_reins_val as Array
					for r_raw_idx: int in range(raw_reins_arr.size()):
						var raw_rein_entry: Variant = raw_reins_arr[r_raw_idx]
						if not (raw_rein_entry is Dictionary):
							errors.append("Map '%s' reinforcement entry %d must be an object." % [
								mdef.id, r_raw_idx
							])
							continue
						var raw_rein_dict: Dictionary = raw_rein_entry as Dictionary
						if not raw_rein_dict.has("spawns"):
							continue
						var raw_rein_spawns_val: Variant = raw_rein_dict["spawns"]
						if raw_rein_spawns_val == null:
							continue
						if not (raw_rein_spawns_val is Array):
							errors.append("Map '%s' reinforcement entry %d field 'spawns' must be an array." % [
								mdef.id, r_raw_idx
							])
							continue
						var raw_rein_spawns_arr: Array = raw_rein_spawns_val as Array
						for s_raw_idx: int in range(raw_rein_spawns_arr.size()):
							var raw_rein_spawn: Variant = raw_rein_spawns_arr[s_raw_idx]
							if not (raw_rein_spawn is Dictionary):
								errors.append("Map '%s' reinforcement entry %d contains a non-object spawn." % [
									mdef.id, r_raw_idx
								])

		var tile_map: Dictionary = mdef.get_tile_map()
		var seen_tile_coords: Dictionary = {}
		for tile: Dictionary in mdef.tiles:
			var tx: int = int(tile.get("x", -1))
			var ty: int = int(tile.get("y", -1))
			var t_id: String = String(tile.get("terrain", ""))
			var tile_coord: Vector2i = Vector2i(tx, ty)
			if seen_tile_coords.has(tile_coord):
				errors.append("Map '%s' has duplicate tile coordinate (%d, %d)." % [
					mdef.id, tx, ty
				])
			else:
				seen_tile_coords[tile_coord] = true
			if tx < 0 or tx >= mdef.width or ty < 0 or ty >= mdef.height:
				errors.append("Map '%s' tile (%d, %d) is out of bounds (%dx%d)." % [
					mdef.id, tx, ty, mdef.width, mdef.height
				])
			if not _terrains.has(t_id):
				errors.append("Map '%s' tile (%d, %d) references unknown terrain '%s'." % [
					mdef.id, tx, ty, t_id
				])

		var seen_spawn_coords: Dictionary = {}
		for spawn: Dictionary in mdef.spawns:
			var unit_id: String = String(spawn.get("unit_id", ""))
			var char_id: String = String(spawn.get("character_id", ""))
			var sx: int = int(spawn.get("x", -1))
			var sy: int = int(spawn.get("y", -1))
			var pos: Vector2i = Vector2i(sx, sy)
			if seen_spawn_coords.has(pos):
				errors.append("Map '%s' has duplicate spawn coordinate (%d, %d) for unit '%s' (already occupied by '%s')." % [
					mdef.id, sx, sy, unit_id, String(seen_spawn_coords[pos])
				])
			else:
				seen_spawn_coords[pos] = unit_id
			if sx < 0 or sx >= mdef.width or sy < 0 or sy >= mdef.height:
				errors.append("Map '%s' spawn '%s' at (%d, %d) is out of bounds." % [
					mdef.id, unit_id, sx, sy
				])
			if not _characters.has(char_id):
				errors.append("Map '%s' spawn '%s' references unknown character_id '%s'." % [
					mdef.id, unit_id, char_id
				])
				continue

			var chdef: CharacterDef = _characters[char_id] as CharacterDef
			var spawn_class_override: String = String(spawn.get("class_id", spawn.get("active_class_id", "")))
			var resolved_class_id: String = spawn_class_override if spawn_class_override != "" else chdef.starting_class_id
			var cdef: ClassDef = get_class_def(resolved_class_id)
			var terrain_id: String = mdef.default_terrain
			if tile_map.has(pos):
				var tile_entry: Dictionary = tile_map[pos] as Dictionary
				terrain_id = String(tile_entry.get("terrain", mdef.default_terrain))
			var tdef: TerrainDef = get_terrain(terrain_id)
			if cdef != null and tdef != null:
				if tdef.get_move_cost(cdef.movement_type) < 0:
					errors.append("Map '%s' spawn '%s' (%s) sits on impassable terrain '%s' at (%d, %d)." % [
						mdef.id, unit_id, cdef.movement_type, terrain_id, sx, sy
					])

		# Validate map objective.
		var objective: Dictionary = mdef.objective
		var objective_type: String = String(objective.get("type", "rout"))
		if not SUPPORTED_OBJECTIVE_TYPES.has(objective_type):
			errors.append("Map '%s' has invalid objective type '%s'." % [mdef.id, objective_type])
		elif objective_type == "defeat_boss":
			var boss_id: String = String(objective.get("boss_id", ""))
			if boss_id == "":
				errors.append("Map '%s' objective 'defeat_boss' requires a non-empty boss_id." % mdef.id)
			elif not _map_has_unit_id(mdef, boss_id):
				errors.append("Map '%s' objective boss_id '%s' does not match any spawn or reinforcement unit_id." % [
					mdef.id, boss_id
				])
		elif objective_type == "survive_turns":
			var turns_req: int = int(objective.get("turns", 0))
			if turns_req < 1:
				errors.append("Map '%s' objective 'survive_turns' requires turns >= 1 (got %d)." % [
					mdef.id, turns_req
				])
		elif objective_type == "seize":
			var seize_x: int = int(objective.get("tile_x", -1))
			var seize_y: int = int(objective.get("tile_y", -1))
			if seize_x < 0 or seize_x >= mdef.width or seize_y < 0 or seize_y >= mdef.height:
				errors.append("Map '%s' objective 'seize' tile (%d, %d) is out of bounds (%dx%d)." % [
					mdef.id, seize_x, seize_y, mdef.width, mdef.height
				])
			else:
				var seize_pos: Vector2i = Vector2i(seize_x, seize_y)
				var seize_terrain_id: String = mdef.default_terrain
				if tile_map.has(seize_pos):
					var seize_tile: Dictionary = tile_map[seize_pos] as Dictionary
					seize_terrain_id = String(seize_tile.get("terrain", mdef.default_terrain))
				var seize_tdef: TerrainDef = get_terrain(seize_terrain_id)
				if seize_tdef != null and not _terrain_is_passable_by_any(seize_tdef):
					errors.append("Map '%s' objective 'seize' tile (%d, %d) sits on impassable terrain '%s'." % [
						mdef.id, seize_x, seize_y, seize_terrain_id
					])

		# Validate cutscene beat kinds (asset existence is optional/fallback).
		var cutscene_fields: Dictionary = {
			"intro_cutscene": mdef.intro_cutscene,
			"outro_victory": mdef.outro_victory,
			"outro_defeat": mdef.outro_defeat,
		}
		for field_name: Variant in cutscene_fields.keys():
			var field_key: String = String(field_name)
			var beats_val: Variant = cutscene_fields[field_name]
			if not (beats_val is Array):
				continue
			var beats_arr: Array = beats_val as Array
			for i: int in range(beats_arr.size()):
				var raw_beat: Variant = beats_arr[i]
				if not (raw_beat is Dictionary):
					continue
				var beat_kind: String = String((raw_beat as Dictionary).get("kind", "dialogue"))
				if not SUPPORTED_CUTSCENE_KINDS.has(beat_kind):
					errors.append("Map '%s' %s beat %d has invalid kind '%s'." % [
						mdef.id, field_key, i, beat_kind
					])

		# Validate unique non-empty unit IDs across top-level spawns and reinforcements.
		var seen_unit_ids: Dictionary = {}
		for spawn: Dictionary in mdef.spawns:
			var top_uid: String = String(spawn.get("unit_id", ""))
			if top_uid == "":
				errors.append("Map '%s' spawn is missing a non-empty unit_id." % mdef.id)
			elif seen_unit_ids.has(top_uid):
				errors.append("Map '%s' has duplicate spawn unit_id '%s'." % [mdef.id, top_uid])
			else:
				seen_unit_ids[top_uid] = true

		# Validate reinforcements.
		for r_idx: int in range(mdef.reinforcements.size()):
			var r_entry: Dictionary = mdef.reinforcements[r_idx]
			var r_turn: int = int(r_entry.get("turn", 0))
			var r_phase: String = String(r_entry.get("phase", ""))
			var r_faction: String = String(r_entry.get("faction", ""))
			if r_turn < 1:
				errors.append("Map '%s' reinforcement entry %d has invalid turn %d (must be >= 1)." % [
					mdef.id, r_idx, r_turn
				])
			if r_phase != "" and not mdef.factions.is_empty() and not mdef.factions.has(r_phase):
				errors.append("Map '%s' reinforcement entry %d has unknown phase '%s' (not in map factions)." % [
					mdef.id, r_idx, r_phase
				])
			if r_faction == "":
				errors.append("Map '%s' reinforcement entry %d is missing required faction." % [
					mdef.id, r_idx
				])
			var r_spawns_val: Variant = r_entry.get("spawns", [])
			var r_spawns: Array = []
			if r_spawns_val is Array:
				r_spawns = r_spawns_val as Array
			if r_spawns.is_empty():
				errors.append("Map '%s' reinforcement entry %d must have at least one spawn." % [
					mdef.id, r_idx
				])
			for raw_rs: Variant in r_spawns:
				if not (raw_rs is Dictionary):
					errors.append("Map '%s' reinforcement entry %d contains a non-object spawn." % [
						mdef.id, r_idx
					])
					continue
				var rs: Dictionary = raw_rs as Dictionary
				var r_uid: String = String(rs.get("unit_id", ""))
				var rx: int = int(rs.get("x", -1))
				var ry: int = int(rs.get("y", -1))
				if r_uid == "":
					errors.append("Map '%s' reinforcement entry %d has a spawn with empty unit_id." % [
						mdef.id, r_idx
					])
				elif seen_unit_ids.has(r_uid):
					errors.append("Map '%s' reinforcement spawn has duplicate unit_id '%s'." % [
						mdef.id, r_uid
					])
				else:
					seen_unit_ids[r_uid] = true
				if rx < 0 or rx >= mdef.width or ry < 0 or ry >= mdef.height:
					errors.append("Map '%s' reinforcement spawn '%s' at (%d, %d) is out of bounds." % [
						mdef.id, r_uid, rx, ry
					])
				var r_char_id: String = String(rs.get("character_id", ""))
				if not _characters.has(r_char_id):
					errors.append("Map '%s' reinforcement spawn '%s' references unknown character_id '%s'." % [
						mdef.id, r_uid, r_char_id
					])
					continue
				var r_chdef: CharacterDef = _characters[r_char_id] as CharacterDef
				var r_class_override: String = String(rs.get("class_id", rs.get("active_class_id", "")))
				var r_class_id: String = r_class_override if r_class_override != "" else r_chdef.starting_class_id
				var r_cdef: ClassDef = get_class_def(r_class_id)
				var r_pos: Vector2i = Vector2i(rx, ry)
				var r_terrain_id: String = mdef.default_terrain
				if tile_map.has(r_pos):
					var r_tile_entry: Dictionary = tile_map[r_pos] as Dictionary
					r_terrain_id = String(r_tile_entry.get("terrain", mdef.default_terrain))
				var r_tdef: TerrainDef = get_terrain(r_terrain_id)
				if r_cdef != null and r_tdef != null:
					if r_tdef.get_move_cost(r_cdef.movement_type) < 0:
						errors.append("Map '%s' reinforcement spawn '%s' (%s) sits on impassable terrain '%s' at (%d, %d)." % [
							mdef.id, r_uid, r_cdef.movement_type, r_terrain_id, rx, ry
						])


func _validate_skill_effect_scope(
	sdef: SkillDef,
	effect_index: int,
	effect: Dictionary,
	errors: Array[String]
) -> void:
	var stat_name: String = String(effect.get("stat", ""))
	var scope: String = String(effect.get("scope", "self"))
	if not SUPPORTED_SKILL_EFFECT_SCOPES.has(scope):
		errors.append("Skill '%s' effect %d has unsupported scope '%s'." % [sdef.id, effect_index, scope])
		return
	if stat_name == "step_back" and sdef.trigger != "on_combat_end":
		errors.append("Skill '%s' effect %d 'step_back' requires trigger 'on_combat_end'." % [sdef.id, effect_index])
	if scope == "self":
		if stat_name == "status":
			errors.append("Skill '%s' effect %d 'status' requires a scope." % [sdef.id, effect_index])
		return
	if not (SUPPORTED_SKILL_EFFECT_SCOPES[scope] as Array).has(sdef.trigger):
		errors.append("Skill '%s' effect %d scope '%s' does not work with trigger '%s'." % [
			sdef.id, effect_index, scope, sdef.trigger
		])
	if not SUPPORTED_SCOPED_EFFECT_STATS.has(stat_name):
		errors.append("Skill '%s' effect %d scope '%s' does not support stat '%s'." % [
			sdef.id, effect_index, scope, stat_name
		])
	if stat_name == "status":
		var raw_status: Variant = effect.get("status", {})
		var status: Dictionary = raw_status as Dictionary if raw_status is Dictionary else {}
		if String(status.get("id", "")) == "" or int(status.get("turns", 0)) <= 0:
			errors.append("Skill '%s' effect %d 'status' needs a status with id and turns." % [sdef.id, effect_index])
