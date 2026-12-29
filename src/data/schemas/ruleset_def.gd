class_name RulesetDef
extends RefCounted
## Typed combat, equipment, and inventory ruleset definition (ruleset.json).

var doubling_speed_threshold: int = 4
var crit_multiplier: float = 3.0
var weapon_triangle: Dictionary = {}
var effectiveness_multiplier: float = 2.0
var defeat_mode: String = "casual"
var bag_capacity: int = 6
var fog_sight_default: int = 5
var elevation_threshold: float = 0.5
var elevation_hit_bonus: int = 10
var elevation_dmg_bonus: int = 1
var difficulty_presets: Dictionary = {}
var carry_capacity_base: int = 4
var carry_capacity_per_con: int = 2
var bag_weight_factor: float = 0.5
var encumbrance_mov_penalty: int = 1
var equipment_slots: Array[String] = []
var slot_rules: Dictionary = {}


func get_difficulty_preset(id: String) -> Dictionary:
	var requested: String = id.strip_edges().to_lower()
	if requested == "" or not difficulty_presets.has(requested):
		requested = "normal"
	var raw_entry: Variant = difficulty_presets.get(requested, null)
	if raw_entry is Dictionary and not (raw_entry as Dictionary).is_empty():
		var entry: Dictionary = raw_entry as Dictionary
		var preset_name: String = requested
		var raw_name: Variant = entry.get("name", requested)
		if raw_name is String and (raw_name as String) != "":
			preset_name = raw_name as String
		var preset_desc: String = ""
		var raw_desc: Variant = entry.get("description", "")
		if raw_desc is String:
			preset_desc = raw_desc as String
		var mult: float = 1.0
		var raw_mult: Variant = entry.get("enemy_stat_mult", 1.0)
		if raw_mult is int or raw_mult is float:
			mult = float(raw_mult)
		return {
			"id": requested,
			"name": preset_name,
			"description": preset_desc,
			"enemy_stat_mult": maxf(0.05, mult),
		}
	return {
		"id": requested,
		"name": requested,
		"description": "",
		"enemy_stat_mult": 1.0,
	}


func get_slot_rule(slot_id: String) -> Dictionary:
	if not slot_rules.has(slot_id):
		return {}
	var rule: Variant = slot_rules[slot_id]
	if rule is Dictionary:
		return rule.duplicate(true)
	return {}


func get_triangle_bonus(attacker_cat: String, defender_cat: String) -> Dictionary:
	if attacker_cat == "" or defender_cat == "":
		return { "hit": 0, "might": 0, "advantage": 0 }

	if weapon_triangle.has(attacker_cat):
		var atk_entry: Variant = weapon_triangle[attacker_cat]
		if atk_entry is Dictionary:
			var strong_list: Variant = atk_entry.get("strong_against", [])
			if strong_list is Array and strong_list.has(defender_cat):
				return {
					"hit": int(atk_entry.get("hit_bonus", 0)),
					"might": int(atk_entry.get("might_bonus", 0)),
					"advantage": 1,
				}

	if weapon_triangle.has(defender_cat):
		var def_entry: Variant = weapon_triangle[defender_cat]
		if def_entry is Dictionary:
			var def_strong: Variant = def_entry.get("strong_against", [])
			if def_strong is Array and def_strong.has(attacker_cat):
				return {
					"hit": -int(def_entry.get("hit_bonus", 0)),
					"might": -int(def_entry.get("might_bonus", 0)),
					"advantage": -1,
				}

	return { "hit": 0, "might": 0, "advantage": 0 }


static func from_dict(d: Dictionary) -> RulesetDef:
	var def: RulesetDef = RulesetDef.new()
	def.doubling_speed_threshold = int(d.get("doubling_speed_threshold", 4))
	def.crit_multiplier = float(d.get("crit_multiplier", 3.0))
	def.effectiveness_multiplier = float(d.get("effectiveness_multiplier", 2.0))
	def.defeat_mode = String(d.get("defeat_mode", "casual"))
	def.bag_capacity = int(d.get("bag_capacity", 6))
	var raw_fog_sight: Variant = d.get("fog_sight_default", 5)
	var parsed_fog_sight: int = 5
	if raw_fog_sight is int or raw_fog_sight is float:
		parsed_fog_sight = int(raw_fog_sight)
	elif raw_fog_sight is String and (raw_fog_sight as String).strip_edges().is_valid_int():
		parsed_fog_sight = (raw_fog_sight as String).strip_edges().to_int()
	def.fog_sight_default = maxi(1, parsed_fog_sight)

	var raw_elev_threshold: Variant = d.get("elevation_threshold", 0.5)
	var parsed_elev_threshold: float = 0.5
	if raw_elev_threshold is int or raw_elev_threshold is float:
		var elev_threshold_val: float = float(raw_elev_threshold)
		if not is_nan(elev_threshold_val):
			parsed_elev_threshold = elev_threshold_val
	def.elevation_threshold = maxf(0.1, parsed_elev_threshold)

	var raw_elev_hit: Variant = d.get("elevation_hit_bonus", 10)
	var parsed_elev_hit: int = 10
	if raw_elev_hit is int or raw_elev_hit is float:
		var elev_hit_val: float = float(raw_elev_hit)
		if not is_nan(elev_hit_val):
			parsed_elev_hit = int(elev_hit_val)
	def.elevation_hit_bonus = maxi(0, parsed_elev_hit)

	var raw_elev_dmg: Variant = d.get("elevation_dmg_bonus", 1)
	var parsed_elev_dmg: int = 1
	if raw_elev_dmg is int or raw_elev_dmg is float:
		var elev_dmg_val: float = float(raw_elev_dmg)
		if not is_nan(elev_dmg_val):
			parsed_elev_dmg = int(elev_dmg_val)
	def.elevation_dmg_bonus = maxi(0, parsed_elev_dmg)

	var raw_presets: Variant = d.get("difficulty_presets", {})
	if raw_presets is Dictionary:
		for preset_key: Variant in (raw_presets as Dictionary).keys():
			var preset_id: String = String(preset_key).strip_edges().to_lower()
			if preset_id == "":
				continue
			var raw_preset: Variant = (raw_presets as Dictionary)[preset_key]
			if not (raw_preset is Dictionary):
				continue
			var preset_dict: Dictionary = raw_preset as Dictionary
			if not preset_dict.has("name") or not preset_dict.has("description") or not preset_dict.has("enemy_stat_mult"):
				continue
			if not (preset_dict["name"] is String) or not (preset_dict["description"] is String):
				continue
			var raw_preset_mult: Variant = preset_dict["enemy_stat_mult"]
			if not (raw_preset_mult is int or raw_preset_mult is float):
				continue
			def.difficulty_presets[preset_id] = {
				"name": preset_dict["name"],
				"description": preset_dict["description"],
				"enemy_stat_mult": maxf(0.05, float(raw_preset_mult)),
			}

	def.carry_capacity_base = int(d.get("carry_capacity_base", 4))
	def.carry_capacity_per_con = int(d.get("carry_capacity_per_con", 2))
	def.bag_weight_factor = float(d.get("bag_weight_factor", 0.5))
	def.encumbrance_mov_penalty = int(d.get("encumbrance_mov_penalty", 1))

	var raw_slots: Variant = d.get("equipment_slots", ["weapon", "accessory"])
	if raw_slots is Array:
		for s: Variant in raw_slots:
			def.equipment_slots.append(String(s))

	var raw_tri: Variant = d.get("weapon_triangle", {})
	if raw_tri is Dictionary:
		for cat_key: Variant in raw_tri.keys():
			var raw_entry: Variant = raw_tri[cat_key]
			if raw_entry is Dictionary:
				var strong: Array[String] = []
				var raw_strong: Variant = raw_entry.get("strong_against", [])
				if raw_strong is Array:
					for target_cat: Variant in raw_strong:
						strong.append(String(target_cat))
				def.weapon_triangle[String(cat_key)] = {
					"strong_against": strong,
					"hit_bonus": int(raw_entry.get("hit_bonus", 0)),
					"might_bonus": int(raw_entry.get("might_bonus", 0)),
				}

	var raw_slot_rules: Variant = d.get("slot_rules", {})
	if raw_slot_rules is Dictionary:
		for slot_key: Variant in raw_slot_rules.keys():
			var raw_rule: Variant = raw_slot_rules[slot_key]
			if raw_rule is Dictionary:
				var allowed_types: Array[String] = []
				var raw_allowed: Variant = raw_rule.get("allowed_item_types", [])
				if raw_allowed is Array:
					for item_type: Variant in raw_allowed:
						allowed_types.append(String(item_type))
				def.slot_rules[String(slot_key)] = {
					"allowed_item_types": allowed_types,
					"equip_ends_turn": bool(raw_rule.get("equip_ends_turn", false)),
					"unequip_ends_turn": bool(raw_rule.get("unequip_ends_turn", false)),
					"auto_replace_on_break": bool(raw_rule.get("auto_replace_on_break", false)),
				}

	return def
