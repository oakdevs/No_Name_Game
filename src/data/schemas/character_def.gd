class_name CharacterDef
extends RefCounted
## Typed character identity and personal modifiers layered onto the active class (characters.json).

var id: String = ""
var name: String = ""
var faction: String = "player"
var starting_class_id: String = ""
var stat_mods: Dictionary = {}
var personal_skills: Array[String] = []
var starting_equipment: Dictionary = {}
var starting_bag: Array[String] = []
var portrait_id: String = ""
var sprite_id: String = ""
var model_id: String = ""          # board figure mini_<model_id>.glb; empty = the one named after the character
var ai_profile: String = "aggressive"
## Optional way to fight in the 3D duel (DuelStyles); empty means the usual one for the weapon.
var duel_style: String = ""


## Key of the figure this character shows in its starting class.
func get_model_key() -> String:
	return model_id if model_id != "" else id.strip_edges().to_lower()


func get_stat_mod(stat_name: String) -> int:
	return int(stat_mods.get(stat_name, 0))


static func from_dict(d: Dictionary) -> CharacterDef:
	var c: CharacterDef = CharacterDef.new()
	c.id = String(d.get("id", ""))
	c.name = String(d.get("name", c.id))
	c.faction = String(d.get("faction", "player"))
	c.starting_class_id = String(d.get("starting_class_id", ""))
	c.portrait_id = String(d.get("portrait_id", ""))
	c.sprite_id = String(d.get("sprite_id", ""))
	c.duel_style = String(d.get("duel_style", ""))
	c.model_id = String(d.get("model_id", "")).strip_edges().to_lower()
	c.ai_profile = String(d.get("ai_profile", "aggressive"))

	var raw_mods: Variant = d.get("stat_mods", {})
	if raw_mods is Dictionary:
		for stat_key: Variant in raw_mods.keys():
			c.stat_mods[String(stat_key)] = int(raw_mods[stat_key])

	var raw_skills: Variant = d.get("personal_skills", [])
	if raw_skills is Array:
		for s: Variant in raw_skills:
			c.personal_skills.append(String(s))

	var raw_equip: Variant = d.get("starting_equipment", {})
	if raw_equip is Dictionary:
		for slot_key: Variant in raw_equip.keys():
			var item_id: String = String(raw_equip[slot_key])
			if item_id != "":
				c.starting_equipment[String(slot_key)] = item_id

	var raw_bag: Variant = d.get("starting_bag", [])
	if raw_bag is Array:
		for item_id: Variant in raw_bag:
			c.starting_bag.append(String(item_id))

	return c
