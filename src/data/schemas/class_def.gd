class_name ClassDef
extends RefCounted
## Typed class/job definition providing core stats, weapon permissions, and mastery skills (classes.json).

var id: String = ""
var name: String = ""
var movement_type: String = "infantry"
var weapon_categories: Array[String] = []
var assist_skills: PackedStringArray = PackedStringArray()
var tags: Array[String] = []
var base_stats: Dictionary = {}
var mastery_xp: int = 100
var class_skills: Array[Dictionary] = []
var sight_bonus: int = 0
var sprite_id: String = ""
## Optional way to fight in the 3D duel (DuelStyles); empty means the usual one for the weapon.
var duel_style: String = ""


func get_base_stat(stat_name: String) -> int:
	return int(base_stats.get(stat_name, 0))


func can_use_weapon(category: String) -> bool:
	return weapon_categories.has(category)


func get_unlocked_skills(job_xp: int) -> Array[String]:
	var unlocked: Array[String] = []
	for entry: Dictionary in class_skills:
		var req_xp: int = int(entry.get("unlock_job_xp", 0))
		var skill_id: String = String(entry.get("skill_id", ""))
		if skill_id != "" and job_xp >= req_xp:
			unlocked.append(skill_id)
	return unlocked


static func from_dict(d: Dictionary) -> ClassDef:
	var c: ClassDef = ClassDef.new()
	c.id = String(d.get("id", ""))
	c.name = String(d.get("name", c.id))
	c.movement_type = String(d.get("movement_type", "infantry"))
	c.mastery_xp = int(d.get("mastery_xp", 100))
	c.sprite_id = String(d.get("sprite_id", ""))
	c.duel_style = String(d.get("duel_style", ""))

	var raw_sight: Variant = d.get("sight_bonus", 0)
	var parsed_sight: int = 0
	if raw_sight is int:
		parsed_sight = int(raw_sight)
	elif raw_sight is float:
		var sight_float: float = float(raw_sight)
		if not is_nan(sight_float) and not is_inf(sight_float):
			parsed_sight = int(sight_float)
	elif raw_sight is String:
		var sight_text: String = (raw_sight as String).strip_edges()
		if sight_text.is_valid_int():
			parsed_sight = sight_text.to_int()
	c.sight_bonus = clampi(parsed_sight, -2, 4)

	var raw_weapons: Variant = d.get("weapon_categories", [])
	if raw_weapons is Array:
		for w: Variant in raw_weapons:
			c.weapon_categories.append(String(w))

	var raw_assists: Variant = d.get("assist_skills", [])
	if raw_assists is Array:
		for assist: Variant in raw_assists:
			var assist_id: String = String(assist).strip_edges()
			if assist_id != "":
				c.assist_skills.append(assist_id)
	elif raw_assists is PackedStringArray:
		for assist: String in (raw_assists as PackedStringArray):
			var assist_id: String = assist.strip_edges()
			if assist_id != "":
				c.assist_skills.append(assist_id)

	var raw_tags: Variant = d.get("tags", [])
	if raw_tags is Array:
		for tag: Variant in raw_tags:
			c.tags.append(String(tag))

	var raw_stats: Variant = d.get("base_stats", {})
	if raw_stats is Dictionary:
		for stat_key: Variant in raw_stats.keys():
			c.base_stats[String(stat_key)] = int(raw_stats[stat_key])

	var raw_skills: Variant = d.get("class_skills", [])
	if raw_skills is Array:
		for raw_entry: Variant in raw_skills:
			if raw_entry is Dictionary:
				c.class_skills.append({
					"skill_id": String(raw_entry.get("skill_id", "")),
					"unlock_job_xp": int(raw_entry.get("unlock_job_xp", 0)),
				})

	return c
