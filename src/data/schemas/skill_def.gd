class_name SkillDef
extends RefCounted
## Typed declarative trigger/condition/effect skill definition (skills.json).

var id: String = ""
var name: String = ""
var description: String = ""
var trigger: String = ""
var conditions: Array[Dictionary] = []
var effects: Array[Dictionary] = []


static func from_dict(d: Dictionary) -> SkillDef:
	var s: SkillDef = SkillDef.new()
	s.id = String(d.get("id", ""))
	s.name = String(d.get("name", s.id))
	s.description = String(d.get("description", ""))
	s.trigger = String(d.get("trigger", ""))

	var raw_conds: Variant = d.get("conditions", [])
	if raw_conds is Array:
		for cond: Variant in raw_conds:
			if cond is Dictionary:
				s.conditions.append(cond.duplicate(true))

	var raw_effects: Variant = d.get("effects", [])
	if raw_effects is Array:
		for eff: Variant in raw_effects:
			if eff is Dictionary:
				s.effects.append(eff.duplicate(true))

	return s
