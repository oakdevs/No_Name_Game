class_name ModifierEngine
extends RefCounted
## Pure RefCounted evaluator for declarative trigger/condition/effect skills.
## Evaluates active skills on a UnitInstance and aggregates stat modifiers.


static func evaluate_triggers(
	triggers: Array[String],
	owner_unit: UnitInstance,
	context: Dictionary,
	registry: DataRegistry
) -> Dictionary:
	var mods: Dictionary = {}
	var triggered_skills: Array[String] = []

	if owner_unit == null or registry == null or triggers.is_empty():
		return {
			"mods": mods,
			"triggered_skills": triggered_skills,
		}

	var active_skill_ids: Array[String] = owner_unit.get_active_skill_ids(registry)
	for skill_id: String in active_skill_ids:
		var skill_def: SkillDef = registry.get_skill_def(skill_id)
		if skill_def == null:
			continue
		if not triggers.has(skill_def.trigger):
			continue
		if not _all_conditions_met(skill_def.conditions, owner_unit, context, registry):
			continue

		if not triggered_skills.has(skill_id):
			triggered_skills.append(skill_id)

		for effect: Dictionary in skill_def.effects:
			_apply_effect_to_mods(mods, effect)

	return {
		"mods": mods,
		"triggered_skills": triggered_skills,
	}


static func apply_stat(base_val: float, mods: Dictionary, stat_name: String) -> float:
	if not mods.has(stat_name):
		return base_val
	var raw_entry: Variant = mods[stat_name]
	if not (raw_entry is Dictionary):
		return base_val
	var entry: Dictionary = raw_entry as Dictionary
	if bool(entry.get("has_override", false)):
		return float(entry.get("override", base_val))
	var add_val: float = float(entry.get("add", 0.0))
	var mul_val: float = float(entry.get("mul", 1.0))
	return (base_val + add_val) * mul_val


static func _all_conditions_met(
	conditions: Array[Dictionary],
	owner_unit: UnitInstance,
	context: Dictionary,
	registry: DataRegistry
) -> bool:
	for cond: Dictionary in conditions:
		if not _evaluate_condition(cond, owner_unit, context, registry):
			return false
	return true


static func _evaluate_condition(
	cond: Dictionary,
	owner_unit: UnitInstance,
	context: Dictionary,
	registry: DataRegistry
) -> bool:
	var cond_type: String = String(cond.get("type", ""))
	match cond_type:
		"is_attacker":
			return bool(context.get("is_attacker", false))
		"is_defender":
			return bool(context.get("is_defender", false))
		"hp_pct_lte":
			var max_hp: int = maxi(1, owner_unit.get_max_hp(registry))
			var hp_pct: float = float(owner_unit.hp) / float(max_hp)
			return hp_pct <= float(cond.get("value", 0.0))
		"hp_pct_gte":
			var max_hp: int = maxi(1, owner_unit.get_max_hp(registry))
			var hp_pct: float = float(owner_unit.hp) / float(max_hp)
			return hp_pct >= float(cond.get("value", 0.0))
		"terrain_is":
			var expected_terrain: String = String(cond.get("value", ""))
			var actual_terrain: String = String(context.get("terrain_id", ""))
			return expected_terrain != "" and actual_terrain == expected_terrain
		"weapon_category_is":
			var expected_cat: String = String(cond.get("value", ""))
			var actual_cat: String = _resolve_weapon_category(owner_unit, context, registry)
			return expected_cat != "" and actual_cat == expected_cat
		"target_has_tag":
			var expected_tag: String = String(cond.get("value", ""))
			if expected_tag == "":
				return false
			return _target_has_tag(expected_tag, context, registry)
		"adjacent_ally_count_gte":
			var threshold: int = int(cond.get("value", 0))
			var count: int = int(context.get("adjacent_allies", context.get("adjacent_ally_count", 0)))
			return count >= threshold
		"elevation_diff_gte":
			return float(context.get("elevation_diff", 0.0)) >= float(cond.get("value", 0.5))
		_:
			return false


static func _resolve_weapon_category(
	owner_unit: UnitInstance,
	context: Dictionary,
	registry: DataRegistry
) -> String:
	if context.has("weapon_category"):
		return String(context["weapon_category"])
	if owner_unit == null or registry == null:
		return ""
	var weapon_inst: ItemInstance = owner_unit.get_equipped_weapon()
	if weapon_inst == null or weapon_inst.is_broken():
		return ""
	var weapon_def: ItemDef = registry.get_item_def(weapon_inst.item_id)
	if weapon_def == null:
		return ""
	return weapon_def.weapon_category


static func _target_has_tag(
	expected_tag: String,
	context: Dictionary,
	registry: DataRegistry
) -> bool:
	if context.has("target_tags"):
		var raw_tags: Variant = context["target_tags"]
		if raw_tags is PackedStringArray:
			return (raw_tags as PackedStringArray).has(expected_tag)
		if raw_tags is Array:
			for tag: Variant in (raw_tags as Array):
				if String(tag) == expected_tag:
					return true
			return false

	var raw_target: Variant = context.get("target", null)
	if raw_target is UnitInstance and registry != null:
		var target_unit: UnitInstance = raw_target as UnitInstance
		return target_unit.get_tags(registry).has(expected_tag)

	return false


static func _apply_effect_to_mods(mods: Dictionary, effect: Dictionary) -> void:
	var stat_name: String = String(effect.get("stat", ""))
	if stat_name == "":
		return

	if not mods.has(stat_name):
		mods[stat_name] = {
			"add": 0.0,
			"mul": 1.0,
			"has_override": false,
			"override": 0.0,
		}

	var entry: Dictionary = mods[stat_name] as Dictionary
	var op: String = String(effect.get("op", "add"))
	var val: float = float(effect.get("value", 0.0))

	match op:
		"add":
			entry["add"] = float(entry["add"]) + val
		"mul":
			entry["mul"] = float(entry["mul"]) * val
		"override":
			entry["has_override"] = true
			entry["override"] = val
		_:
			pass
