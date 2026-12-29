class_name UnitInstance
extends RefCounted
## Runtime tactical unit instance with class-driven progression and
## separate Equipment vs Inventory Bag rules.
## Pure RefCounted simulation model for headless execution.

const XP_PER_LEVEL: int = 100

const STAT_KEYS: PackedStringArray = [
	"hp",
	"str",
	"mag",
	"dex",
	"spd",
	"lck",
	"def",
	"res",
	"mov",
	"con",
]

const LEVEL_STAT_KEYS: PackedStringArray = [
	"hp",
	"str",
	"mag",
	"dex",
	"spd",
	"lck",
	"def",
	"res",
]

var unit_id: String = ""
var character_id: String = ""
var display_name: String = ""
var faction: String = ""
var active_class_id: String = ""
var pos: Vector2i = Vector2i.ZERO
var hp: int = 0
var level: int = 1
var xp: int = 0
var level_bonus_stats: Dictionary = {}
var alive: bool = true
var has_acted: bool = false
var has_moved: bool = false
var job_xp: Dictionary = {}
var mastered_classes: Array[String] = []
var equipment: Dictionary = {}
var bag: Array[ItemInstance] = []
var sprite_id: String = ""
var portrait_id: String = ""
var model_id: String = ""          # figure given by the map spawn; empty = the character's own
var ai_profile: String = "aggressive"
var difficulty_stat_mult: float = 1.0
var status_effects: Array[Dictionary] = []


## Key of the board figure (and of the duel model, if there is one) while the unit is in its starting class: the spawn's model_id,
## then the character's model_id, then the character id.
func get_model_key(char_def: CharacterDef) -> String:
	if model_id != "":
		return model_id
	return char_def.get_model_key() if char_def != null else character_id.strip_edges().to_lower()


static func create_from_spawn(spawn: Dictionary, registry: DataRegistry) -> UnitInstance:
	var unit: UnitInstance = UnitInstance.new()
	unit.unit_id = String(spawn.get("unit_id", ""))
	unit.character_id = String(spawn.get("character_id", ""))
	unit.pos = Vector2i(int(spawn.get("x", 0)), int(spawn.get("y", 0)))

	var char_def: CharacterDef = registry.get_character_def(unit.character_id) if registry != null else null
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null

	var default_name: String = char_def.name if char_def != null else unit.unit_id
	unit.display_name = String(spawn.get("display_name", default_name))

	var default_faction: String = char_def.faction if char_def != null else "player"
	unit.faction = String(spawn.get("faction", default_faction))

	var default_class_id: String = char_def.starting_class_id if char_def != null else ""
	var spawn_class_override: String = String(spawn.get("class_id", spawn.get("active_class_id", "")))
	unit.active_class_id = spawn_class_override if spawn_class_override != "" else default_class_id

	var class_def: ClassDef = registry.get_class_def(unit.active_class_id) if registry != null else null
	var default_sprite: String = ""
	if char_def != null and char_def.sprite_id != "":
		default_sprite = char_def.sprite_id
	elif class_def != null:
		default_sprite = class_def.sprite_id
	unit.sprite_id = String(spawn.get("sprite_id", default_sprite))

	var default_portrait: String = char_def.portrait_id if char_def != null else ""
	unit.portrait_id = String(spawn.get("portrait_id", default_portrait))
	unit.model_id = String(spawn.get("model_id", "")).strip_edges().to_lower()

	var default_ai: String = char_def.ai_profile if char_def != null else "aggressive"
	unit.ai_profile = String(spawn.get("ai_profile", default_ai))

	if ruleset != null:
		for slot_id: String in ruleset.equipment_slots:
			unit.equipment[slot_id] = null

	if char_def != null and registry != null:
		for slot_key: Variant in char_def.starting_equipment.keys():
			var slot_id: String = String(slot_key)
			var item_id: String = String(char_def.starting_equipment[slot_key])
			var item_def: ItemDef = registry.get_item_def(item_id)
			if item_def != null:
				unit.equipment[slot_id] = ItemInstance.from_def(item_def, "%s_eq_%s" % [unit.unit_id, slot_id])

		for i: int in range(char_def.starting_bag.size()):
			var bag_item_id: String = char_def.starting_bag[i]
			var bag_item_def: ItemDef = registry.get_item_def(bag_item_id)
			if bag_item_def != null:
				unit.bag.append(ItemInstance.from_def(bag_item_def, "%s_bag_%d" % [unit.unit_id, i]))

	if unit.active_class_id != "":
		unit.job_xp[unit.active_class_id] = 0

	unit.difficulty_stat_mult = 1.0
	unit.hp = unit.get_max_hp(registry)
	unit.alive = true
	unit.has_acted = false
	unit.has_moved = false
	return unit


func get_effective_stats(registry: DataRegistry) -> Dictionary:
	var stats: Dictionary = {}
	for key: String in STAT_KEYS:
		stats[key] = 0

	if registry == null:
		return stats

	var class_def: ClassDef = registry.get_class_def(active_class_id)
	if class_def != null:
		for key: String in STAT_KEYS:
			stats[key] = int(stats[key]) + class_def.get_base_stat(key)

	var char_def: CharacterDef = registry.get_character_def(character_id)
	if char_def != null:
		for key: String in STAT_KEYS:
			stats[key] = int(stats[key]) + char_def.get_stat_mod(key)

	for slot_key: Variant in equipment.keys():
		var item_val: Variant = equipment[slot_key]
		if item_val is ItemInstance:
			var item_inst: ItemInstance = item_val as ItemInstance
			if item_inst.is_broken():
				continue
			var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
			if item_def != null:
				for key: String in STAT_KEYS:
					stats[key] = int(stats[key]) + item_def.get_stat_bonus(key)

	for key: String in STAT_KEYS:
		stats[key] = int(stats[key]) + int(level_bonus_stats.get(key, 0))

	var stat_mult: float = maxf(0.1, difficulty_stat_mult)
	if not is_equal_approx(stat_mult, 1.0):
		for key: String in LEVEL_STAT_KEYS:
			stats[key] = maxi(0, roundi(float(int(stats[key])) * stat_mult))
	for key: String in STAT_KEYS:
		stats[key] = int(stats[key])

	# Apply active timed status stat modifiers.
	for status: Dictionary in status_effects:
		var status_id: String = String(status.get("id", ""))
		var potency: int = int(status.get("potency", 0))
		match status_id:
			"guard_up":
				var guard_amt: int = potency if potency > 0 else 3
				stats["def"] = int(stats["def"]) + guard_amt
				stats["res"] = int(stats["res"]) + guard_amt
			"power_up":
				var power_amt: int = potency if potency > 0 else 3
				stats["str"] = int(stats["str"]) + power_amt
				stats["mag"] = int(stats["mag"]) + power_amt
			"slow":
				var slow_amt: int = potency if potency > 0 else 2
				stats["mov"] = maxi(1, int(stats["mov"]) - slow_amt)
				stats["spd"] = maxi(1, int(stats["spd"]) - 3)
			_:
				pass
	return stats


func get_equipped_weight(registry: DataRegistry) -> int:
	if registry == null:
		return 0
	var total: int = 0
	for slot_key: Variant in equipment.keys():
		var item_val: Variant = equipment[slot_key]
		if item_val is ItemInstance:
			var item_inst: ItemInstance = item_val as ItemInstance
			if item_inst.is_broken():
				continue
			var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
			if item_def != null:
				total += maxi(0, item_def.weight)
	return total


func get_bag_weight(registry: DataRegistry) -> int:
	if registry == null:
		return 0
	var total: int = 0
	for item_inst: ItemInstance in bag:
		if item_inst == null:
			continue
		var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
		if item_def != null:
			total += maxi(0, item_def.weight)
	return total


func get_total_weight(registry: DataRegistry) -> int:
	return get_equipped_weight(registry) + get_bag_weight(registry)


func get_effective_load(registry: DataRegistry) -> float:
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
	var factor: float = ruleset.bag_weight_factor if ruleset != null else 0.5
	return float(get_equipped_weight(registry)) + float(get_bag_weight(registry)) * factor


func get_carry_capacity(registry: DataRegistry) -> int:
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
	var cap_base: int = ruleset.carry_capacity_base if ruleset != null else 4
	var cap_per_con: int = ruleset.carry_capacity_per_con if ruleset != null else 2
	return cap_base + get_stat("con", registry) * cap_per_con


func is_encumbered(registry: DataRegistry) -> bool:
	return get_effective_load(registry) > float(get_carry_capacity(registry))


func get_weight_speed_penalty(registry: DataRegistry) -> int:
	var con: int = get_stat("con", registry)
	var equip_over: int = maxi(0, get_equipped_weight(registry) - con)
	var carry_over: int = maxi(0, ceili(get_effective_load(registry) - float(get_carry_capacity(registry))))
	return equip_over + carry_over


func get_effective_mov(registry: DataRegistry) -> int:
	var base_mov: int = get_stat("mov", registry)
	if is_encumbered(registry):
		var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
		var pen: int = ruleset.encumbrance_mov_penalty if ruleset != null else 1
		return maxi(1, base_mov - pen)
	return maxi(0, base_mov)


func get_max_hp(registry: DataRegistry) -> int:
	return maxi(1, get_stat("hp", registry))


func get_stat(stat_name: String, registry: DataRegistry) -> int:
	var stats: Dictionary = get_effective_stats(registry)
	return int(stats.get(stat_name, 0))


func add_status(status_id: String, turns: int, potency: int = 0) -> void:
	if status_id == "" or turns <= 0:
		return
	for i: int in range(status_effects.size()):
		var entry: Dictionary = status_effects[i]
		if String(entry.get("id", "")) == status_id:
			entry["turns"] = maxi(int(entry.get("turns", 0)), turns)
			entry["potency"] = maxi(int(entry.get("potency", 0)), potency)
			status_effects[i] = entry
			return
	status_effects.append({
		"id": status_id,
		"turns": turns,
		"potency": potency,
	})


func remove_status(status_id: String) -> void:
	if status_id == "":
		return
	for i: int in range(status_effects.size() - 1, -1, -1):
		var entry: Dictionary = status_effects[i]
		if String(entry.get("id", "")) == status_id:
			status_effects.remove_at(i)


func clear_statuses() -> void:
	status_effects.clear()


func has_status(status_id: String) -> bool:
	if status_id == "":
		return false
	for entry: Dictionary in status_effects:
		if String(entry.get("id", "")) == status_id:
			return true
	return false


func get_status_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in status_effects:
		var status_id: String = String(entry.get("id", ""))
		if status_id != "" and not ids.has(status_id):
			ids.append(status_id)
	return ids


func get_status_potency(status_id: String, default_value: int = 0) -> int:
	if status_id == "":
		return 0
	for entry: Dictionary in status_effects:
		if String(entry.get("id", "")) == status_id:
			var potency: int = int(entry.get("potency", 0))
			if potency > 0:
				return potency
			return default_value
	return 0


func get_status_effects() -> Array[Dictionary]:
	var copies: Array[Dictionary] = []
	for entry: Dictionary in status_effects:
		copies.append(entry.duplicate())
	return copies


func tick_statuses(registry: DataRegistry) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not alive:
		return results
	var remaining: Array[Dictionary] = []
	for entry: Dictionary in status_effects:
		var status_id: String = String(entry.get("id", ""))
		if status_id == "":
			continue
		var potency: int = int(entry.get("potency", 0))
		var hp_before: int = hp
		match status_id:
			"poison":
				var poison_amt: int = potency if potency > 0 else 4
				hp = maxi(1, hp - poison_amt)
			"regen":
				var regen_amt: int = potency if potency > 0 else 5
				hp = mini(get_max_hp(registry), hp + regen_amt)
			_:
				pass
		var hp_after: int = hp
		var turns_remaining: int = maxi(0, int(entry.get("turns", 0)) - 1)
		var expired: bool = turns_remaining <= 0
		results.append({
			"id": status_id,
			"hp_before": hp_before,
			"hp_after": hp_after,
			"delta": hp_after - hp_before,
			"turns_remaining": turns_remaining,
			"expired": expired,
		})
		if not expired:
			entry["turns"] = turns_remaining
			remaining.append(entry)
	status_effects = remaining
	return results


func get_movement_type(registry: DataRegistry) -> String:
	if registry == null:
		return "infantry"
	var class_def: ClassDef = registry.get_class_def(active_class_id)
	if class_def != null:
		return class_def.movement_type
	return "infantry"


func get_tags(registry: DataRegistry) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if registry == null:
		return result
	var class_def: ClassDef = registry.get_class_def(active_class_id)
	if class_def != null:
		for tag: String in class_def.tags:
			if tag != "" and not result.has(tag):
				result.append(tag)
	return result


func get_active_skill_ids(registry: DataRegistry) -> Array[String]:
	var skills: Array[String] = []
	if registry == null:
		return skills

	# 1. Personal skills
	var char_def: CharacterDef = registry.get_character_def(character_id)
	if char_def != null:
		for sid: String in char_def.personal_skills:
			_append_unique_skill(skills, sid)

	# 2. Active class unlocked skills for current job_xp
	var active_class: ClassDef = registry.get_class_def(active_class_id)
	if active_class != null:
		var current_xp: int = int(job_xp.get(active_class_id, 0))
		for sid: String in active_class.get_unlocked_skills(current_xp):
			_append_unique_skill(skills, sid)

	# 3. Mastery skills from mastered_classes
	for mastered_id: String in mastered_classes:
		var mastered_class: ClassDef = registry.get_class_def(mastered_id)
		if mastered_class != null:
			var recorded_xp: int = int(job_xp.get(mastered_id, mastered_class.mastery_xp))
			var effective_xp: int = maxi(mastered_class.mastery_xp, recorded_xp)
			for sid: String in mastered_class.get_unlocked_skills(effective_xp):
				_append_unique_skill(skills, sid)

	# 4. Equipped items' granted_skills (deterministic slot order)
	var ordered_slots: Array[String] = _get_ordered_equipment_slots(registry)
	for slot_id: String in ordered_slots:
		var item_inst: ItemInstance = get_equipped(slot_id)
		if item_inst == null or item_inst.is_broken():
			continue
		var item_def: ItemDef = registry.get_item_def(item_inst.item_id)
		if item_def != null:
			for sid: String in item_def.granted_skills:
				_append_unique_skill(skills, sid)

	return skills


func award_xp(amount: int, registry: DataRegistry, rng: BattleRng = null) -> Dictionary:
	if amount <= 0:
		return {
			"gained": 0,
			"xp_before": xp,
			"xp_after": xp,
			"level_before": level,
			"level_after": level,
			"leveled_up": false,
			"stat_gains": {},
		}

	var xp_before: int = xp
	var level_before: int = level
	xp += amount

	var class_def: ClassDef = registry.get_class_def(active_class_id) if registry != null else null
	var total_stat_gains: Dictionary = {}

	while xp >= XP_PER_LEVEL:
		xp -= XP_PER_LEVEL
		level += 1

		var level_rng: BattleRng = rng
		if level_rng == null:
			level_rng = BattleRng.new(int((unit_id + ":" + str(level)).hash()))

		var level_gains: Dictionary = {}
		for key: String in LEVEL_STAT_KEYS:
			var chance: int = _get_level_growth_chance(key, class_def)
			if level_rng.roll_100() < chance:
				level_gains[key] = 1

		# Guarantee at least 2 stat gains per level-up.
		if level_gains.size() < 2 and not level_gains.has("hp"):
			level_gains["hp"] = 1

		while level_gains.size() < 2:
			var best_stat: String = ""
			var best_base: int = -1
			for key: String in LEVEL_STAT_KEYS:
				if level_gains.has(key):
					continue
				var base_val: int = class_def.get_base_stat(key) if class_def != null else 0
				if base_val > best_base:
					best_base = base_val
					best_stat = key
			if best_stat == "":
				break
			level_gains[best_stat] = 1

		for stat_key: Variant in level_gains.keys():
			var k: String = String(stat_key)
			var gain: int = int(level_gains[stat_key])
			level_bonus_stats[k] = int(level_bonus_stats.get(k, 0)) + gain
			total_stat_gains[k] = int(total_stat_gains.get(k, 0)) + gain

		var hp_gain: int = int(level_gains.get("hp", 0))
		if hp_gain > 0 and alive:
			hp = mini(get_max_hp(registry), hp + hp_gain)

	return {
		"gained": amount,
		"xp_before": xp_before,
		"xp_after": xp,
		"level_before": level_before,
		"level_after": level,
		"leveled_up": level > level_before,
		"stat_gains": total_stat_gains,
	}


func _get_level_growth_chance(stat_key: String, class_def: ClassDef) -> int:
	if stat_key == "hp":
		return 85
	var base_val: int = class_def.get_base_stat(stat_key) if class_def != null else 5
	if stat_key == "str" or stat_key == "mag":
		return 65 if base_val >= 6 else 25
	return clampi(30 + base_val * 3, 35, 60)


func award_job_xp(amount: int, registry: DataRegistry) -> Dictionary:
	var newly_unlocked: Array[String] = []
	if active_class_id == "" or amount <= 0:
		return {
			"gained": 0,
			"total": int(job_xp.get(active_class_id, 0)),
			"newly_mastered": false,
			"newly_unlocked_skills": newly_unlocked,
		}

	var prev_xp: int = int(job_xp.get(active_class_id, 0))
	var new_xp: int = prev_xp + amount
	job_xp[active_class_id] = new_xp

	var newly_mastered: bool = false
	var class_def: ClassDef = registry.get_class_def(active_class_id) if registry != null else null
	if class_def != null:
		var prev_skills: Array[String] = class_def.get_unlocked_skills(prev_xp)
		var cur_skills: Array[String] = class_def.get_unlocked_skills(new_xp)
		for sid: String in cur_skills:
			if not prev_skills.has(sid) and not newly_unlocked.has(sid):
				newly_unlocked.append(sid)

		if new_xp >= class_def.mastery_xp and not mastered_classes.has(active_class_id):
			mastered_classes.append(active_class_id)
			newly_mastered = true

	return {
		"gained": amount,
		"total": new_xp,
		"newly_mastered": newly_mastered,
		"newly_unlocked_skills": newly_unlocked,
	}


func change_class(new_class_id: String, registry: DataRegistry) -> bool:
	if registry == null or new_class_id == "":
		return false
	var new_class_def: ClassDef = registry.get_class_def(new_class_id)
	if new_class_def == null:
		return false

	var current_weapon: ItemInstance = get_equipped_weapon()
	var weapon_incompatible: bool = false
	if current_weapon != null:
		var weapon_def: ItemDef = registry.get_item_def(current_weapon.item_id)
		weapon_incompatible = not _can_class_use_weapon(weapon_def, new_class_def, registry)

	if weapon_incompatible and current_weapon != null and not current_weapon.is_broken():
		var has_compatible_bag_weapon: bool = false
		for candidate: ItemInstance in bag:
			if candidate == null or candidate.is_broken():
				continue
			var cand_def: ItemDef = registry.get_item_def(candidate.item_id)
			if _can_class_use_weapon(cand_def, new_class_def, registry):
				has_compatible_bag_weapon = true
				break

		if not has_compatible_bag_weapon:
			var ruleset: RulesetDef = registry.get_ruleset()
			var cap: int = ruleset.bag_capacity if ruleset != null else 6
			if bag.size() >= cap:
				return false

	active_class_id = new_class_id
	if not job_xp.has(new_class_id):
		job_xp[new_class_id] = 0

	if weapon_incompatible and current_weapon != null:
		equipment["weapon"] = null
		auto_equip_next_weapon(registry)
		var ruleset: RulesetDef = registry.get_ruleset()
		var cap: int = ruleset.bag_capacity if ruleset != null else 6
		if not current_weapon.is_broken() and bag.size() < cap:
			bag.append(current_weapon)

	if get_equipped_weapon() == null:
		auto_equip_next_weapon(registry)

	var new_max_hp: int = get_max_hp(registry)
	hp = clampi(hp, 0, new_max_hp)
	return true


func get_equipped(slot_id: String) -> ItemInstance:
	if not equipment.has(slot_id):
		return null
	var val: Variant = equipment[slot_id]
	if val is ItemInstance:
		return val as ItemInstance
	return null


func get_equipped_weapon() -> ItemInstance:
	return get_equipped("weapon")


func can_equip_item(item_def: ItemDef, slot_id: String, registry: DataRegistry) -> bool:
	if item_def == null or registry == null or slot_id == "":
		return false
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		return false
	if not ruleset.equipment_slots.has(slot_id) and not ruleset.slot_rules.has(slot_id):
		return false

	var slot_rule: Dictionary = ruleset.get_slot_rule(slot_id)
	var allowed_types: Variant = slot_rule.get("allowed_item_types", [])
	if allowed_types is Array and not (allowed_types as Array).is_empty():
		if not (allowed_types as Array).has(item_def.item_type):
			return false

	if item_def.is_weapon():
		var class_def: ClassDef = registry.get_class_def(active_class_id)
		if class_def == null:
			return false
		if not class_def.can_use_weapon(item_def.weapon_category):
			return false

	return true


func swap_weapon_from_bag(bag_index: int, registry: DataRegistry) -> Dictionary:
	return equip_gear_from_bag("weapon", bag_index, registry)


func equip_gear_from_bag(slot_id: String, bag_index: int, registry: DataRegistry) -> Dictionary:
	if registry == null:
		return { "ok": false, "error": "Missing DataRegistry.", "ends_turn": false }
	if slot_id == "":
		return { "ok": false, "error": "Missing equipment slot_id.", "ends_turn": false }
	if bag_index < 0 or bag_index >= bag.size():
		return { "ok": false, "error": "Invalid bag index %d." % bag_index, "ends_turn": false }

	var candidate: ItemInstance = bag[bag_index]
	if candidate == null:
		return { "ok": false, "error": "Bag slot %d is empty." % bag_index, "ends_turn": false }
	if candidate.is_broken():
		return { "ok": false, "error": "Cannot equip broken item '%s'." % candidate.item_id, "ends_turn": false }

	var item_def: ItemDef = registry.get_item_def(candidate.item_id)
	if item_def == null:
		return { "ok": false, "error": "Unknown item definition '%s'." % candidate.item_id, "ends_turn": false }
	if not can_equip_item(item_def, slot_id, registry):
		return {
			"ok": false,
			"error": "Unit '%s' cannot equip '%s' in slot '%s'." % [unit_id, candidate.item_id, slot_id],
			"ends_turn": false,
		}

	var old_item: ItemInstance = get_equipped(slot_id)
	equipment[slot_id] = candidate
	if old_item != null:
		bag[bag_index] = old_item
	else:
		bag.remove_at(bag_index)

	var max_hp: int = get_max_hp(registry)
	if hp > max_hp:
		hp = max_hp

	var ruleset: RulesetDef = registry.get_ruleset()
	var slot_rule: Dictionary = ruleset.get_slot_rule(slot_id) if ruleset != null else {}
	var ends_turn: bool = bool(slot_rule.get("equip_ends_turn", false))
	return { "ok": true, "error": "", "ends_turn": ends_turn }


func unequip_gear_to_bag(slot_id: String, registry: DataRegistry) -> Dictionary:
	if registry == null:
		return { "ok": false, "error": "Missing DataRegistry.", "ends_turn": false }
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		return { "ok": false, "error": "Missing RulesetDef.", "ends_turn": false }
	if slot_id == "" or (not equipment.has(slot_id) and not ruleset.equipment_slots.has(slot_id)):
		return { "ok": false, "error": "Unknown equipment slot '%s'." % slot_id, "ends_turn": false }

	var equipped_item: ItemInstance = get_equipped(slot_id)
	if equipped_item == null:
		return { "ok": false, "error": "Equipment slot '%s' is empty." % slot_id, "ends_turn": false }
	if bag.size() >= ruleset.bag_capacity:
		return {
			"ok": false,
			"error": "Inventory bag is full (capacity %d)." % ruleset.bag_capacity,
			"ends_turn": false,
		}

	bag.append(equipped_item)
	equipment[slot_id] = null

	var max_hp: int = get_max_hp(registry)
	if hp > max_hp:
		hp = max_hp

	var slot_rule: Dictionary = ruleset.get_slot_rule(slot_id)
	var ends_turn: bool = bool(slot_rule.get("unequip_ends_turn", false))
	return { "ok": true, "error": "", "ends_turn": ends_turn }


## Bag index of the weapon auto-equip would pick, or -1. Staves cannot attack, so one is only
## picked when the bag holds no other usable weapon.
func find_next_weapon_bag_index(registry: DataRegistry) -> int:
	if registry == null:
		return -1
	var staff_index: int = -1
	for i: int in range(bag.size()):
		var candidate: ItemInstance = bag[i]
		if candidate == null or candidate.is_broken():
			continue
		var item_def: ItemDef = registry.get_item_def(candidate.item_id)
		if item_def == null or not item_def.is_weapon() or not can_equip_item(item_def, "weapon", registry):
			continue
		if not item_def.is_staff():
			return i
		if staff_index < 0:
			staff_index = i
	return staff_index


func auto_equip_next_weapon(registry: DataRegistry) -> ItemInstance:
	if registry == null:
		return null

	var current_weapon: ItemInstance = get_equipped("weapon")
	if current_weapon != null and current_weapon.is_broken():
		equipment["weapon"] = null

	var equipped_replacement: ItemInstance = null
	var bag_index: int = find_next_weapon_bag_index(registry)
	if bag_index >= 0:
		equipped_replacement = bag[bag_index]
		bag.remove_at(bag_index)
		equipment["weapon"] = equipped_replacement

	hp = mini(hp, get_max_hp(registry))
	return equipped_replacement


func serialize() -> Dictionary:
	var level_bonus_copy: Dictionary = {}
	for k: Variant in level_bonus_stats.keys():
		level_bonus_copy[String(k)] = int(level_bonus_stats[k])

	var job_xp_copy: Dictionary = {}
	for cid: Variant in job_xp.keys():
		job_xp_copy[String(cid)] = int(job_xp[cid])

	var mastered_copy: Array[String] = []
	for cid: String in mastered_classes:
		mastered_copy.append(cid)

	var equip_data: Dictionary = {}
	for slot_key: Variant in equipment.keys():
		var slot_id: String = String(slot_key)
		var item_val: Variant = equipment[slot_key]
		if item_val is ItemInstance:
			equip_data[slot_id] = (item_val as ItemInstance).serialize()
		else:
			equip_data[slot_id] = null

	var bag_data: Array[Dictionary] = []
	for item_inst: ItemInstance in bag:
		if item_inst != null:
			bag_data.append(item_inst.serialize())

	var statuses_copy: Array[Dictionary] = []
	for entry: Dictionary in status_effects:
		statuses_copy.append({
			"id": String(entry.get("id", "")),
			"turns": int(entry.get("turns", 0)),
			"potency": int(entry.get("potency", 0)),
		})

	return {
		"unit_id": unit_id,
		"character_id": character_id,
		"display_name": display_name,
		"faction": faction,
		"active_class_id": active_class_id,
		"pos": { "x": pos.x, "y": pos.y },
		"hp": hp,
		"level": level,
		"xp": xp,
		"level_bonus_stats": level_bonus_copy,
		"alive": alive,
		"has_acted": has_acted,
		"has_moved": has_moved,
		"job_xp": job_xp_copy,
		"mastered_classes": mastered_copy,
		"equipment": equip_data,
		"bag": bag_data,
		"sprite_id": sprite_id,
		"portrait_id": portrait_id,
		"model_id": model_id,
		"ai_profile": ai_profile,
		"difficulty_stat_mult": maxf(0.1, difficulty_stat_mult),
		"status_effects": statuses_copy,
	}


static func deserialize(data: Dictionary) -> UnitInstance:
	var unit: UnitInstance = UnitInstance.new()
	unit.unit_id = String(data.get("unit_id", ""))
	unit.character_id = String(data.get("character_id", ""))
	unit.display_name = String(data.get("display_name", ""))
	unit.faction = String(data.get("faction", ""))
	unit.active_class_id = String(data.get("active_class_id", ""))

	var raw_pos: Variant = data.get("pos", null)
	if raw_pos is Dictionary:
		var pos_dict: Dictionary = raw_pos as Dictionary
		unit.pos = Vector2i(int(pos_dict.get("x", 0)), int(pos_dict.get("y", 0)))
	elif raw_pos is Vector2i:
		unit.pos = raw_pos as Vector2i
	else:
		unit.pos = Vector2i.ZERO

	unit.hp = int(data.get("hp", 0))
	unit.level = maxi(1, int(data.get("level", 1)))
	unit.xp = maxi(0, int(data.get("xp", 0)))
	var raw_level_bonus: Variant = data.get("level_bonus_stats", {})
	if raw_level_bonus is Dictionary:
		for k: Variant in (raw_level_bonus as Dictionary).keys():
			unit.level_bonus_stats[String(k)] = int((raw_level_bonus as Dictionary)[k])

	unit.alive = bool(data.get("alive", true))
	unit.has_acted = bool(data.get("has_acted", false))
	unit.has_moved = bool(data.get("has_moved", false))

	var raw_job_xp: Variant = data.get("job_xp", {})
	if raw_job_xp is Dictionary:
		for cid: Variant in (raw_job_xp as Dictionary).keys():
			unit.job_xp[String(cid)] = int((raw_job_xp as Dictionary)[cid])

	var raw_mastered: Variant = data.get("mastered_classes", [])
	if raw_mastered is Array:
		for cid: Variant in raw_mastered:
			var s: String = String(cid)
			if s != "" and not unit.mastered_classes.has(s):
				unit.mastered_classes.append(s)

	var raw_equip: Variant = data.get("equipment", {})
	if raw_equip is Dictionary:
		for slot_key: Variant in (raw_equip as Dictionary).keys():
			var slot_id: String = String(slot_key)
			var raw_item: Variant = (raw_equip as Dictionary)[slot_key]
			if raw_item is Dictionary:
				unit.equipment[slot_id] = ItemInstance.deserialize(raw_item as Dictionary)
			else:
				unit.equipment[slot_id] = null

	var raw_bag: Variant = data.get("bag", [])
	if raw_bag is Array:
		for entry: Variant in raw_bag:
			if entry is Dictionary:
				unit.bag.append(ItemInstance.deserialize(entry as Dictionary))

	unit.sprite_id = String(data.get("sprite_id", ""))
	unit.portrait_id = String(data.get("portrait_id", ""))
	unit.model_id = String(data.get("model_id", ""))
	unit.ai_profile = String(data.get("ai_profile", "aggressive"))
	unit.difficulty_stat_mult = maxf(0.1, float(data.get("difficulty_stat_mult", 1.0)))

	var raw_statuses: Variant = data.get("status_effects", [])
	if raw_statuses is Array:
		for entry: Variant in raw_statuses:
			if entry is Dictionary:
				var status_dict: Dictionary = entry as Dictionary
				var status_id: String = String(status_dict.get("id", ""))
				var turns: int = int(status_dict.get("turns", 0))
				var potency: int = int(status_dict.get("potency", 0))
				unit.add_status(status_id, turns, potency)
	return unit


func _can_class_use_weapon(item_def: ItemDef, class_def: ClassDef, registry: DataRegistry) -> bool:
	if item_def == null or class_def == null or registry == null or not item_def.is_weapon():
		return false
	var ruleset: RulesetDef = registry.get_ruleset()
	if ruleset == null:
		return false
	if not ruleset.equipment_slots.has("weapon") and not ruleset.slot_rules.has("weapon"):
		return false
	var slot_rule: Dictionary = ruleset.get_slot_rule("weapon")
	var allowed_types: Variant = slot_rule.get("allowed_item_types", [])
	if allowed_types is Array and not (allowed_types as Array).is_empty():
		if not (allowed_types as Array).has(item_def.item_type):
			return false
	return class_def.can_use_weapon(item_def.weapon_category)


func _append_unique_skill(skills: Array[String], skill_id: String) -> void:
	if skill_id != "" and not skills.has(skill_id):
		skills.append(skill_id)


func _get_ordered_equipment_slots(registry: DataRegistry) -> Array[String]:
	var ordered: Array[String] = []
	var ruleset: RulesetDef = registry.get_ruleset() if registry != null else null
	if ruleset != null:
		for slot_id: String in ruleset.equipment_slots:
			if equipment.has(slot_id) and not ordered.has(slot_id):
				ordered.append(slot_id)

	var extras: Array[String] = []
	for slot_key: Variant in equipment.keys():
		var slot_id: String = String(slot_key)
		if not ordered.has(slot_id):
			extras.append(slot_id)
	extras.sort()
	for slot_id: String in extras:
		ordered.append(slot_id)
	return ordered
