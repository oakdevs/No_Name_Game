class_name TerrainDef
extends RefCounted
## Typed terrain tile definition (terrains.json).

var id: String = ""
var name: String = ""
var avoid: int = 0
var def: int = 0
var res: int = 0
var heal_pct: int = 0
var move_cost: Dictionary = {}
var color: String = "#6b8e4e"
var default_elevation: float = 0.0
var max_hp: int = 0
var destroyed_terrain: String = ""
var has_destroyed_elevation: bool = false
var destroyed_elevation: float = 0.0
var terrain_transitions: Dictionary = {}


func get_move_cost(movement_type: String) -> int:
	if not move_cost.has(movement_type):
		return -1
	var cost: int = int(move_cost[movement_type])
	if cost < 0 or cost >= 99:
		return -1
	return cost


func get_color() -> Color:
	return Color.from_string(color, Color(0.42, 0.56, 0.31, 1.0))


func is_destructible() -> bool:
	return max_hp > 0 and destroyed_terrain != ""


func can_be_impacted() -> bool:
	return is_destructible() or not terrain_transitions.is_empty()


func get_transition_for_weapon(weapon_def: ItemDef) -> Dictionary:
	if weapon_def == null:
		return {}
	for tag: String in weapon_def.terrain_tags:
		if tag != "" and terrain_transitions.has(tag):
			var matched: Variant = terrain_transitions[tag]
			if matched is Dictionary:
				return (matched as Dictionary).duplicate(true)
	if weapon_def.weapon_category != "" and terrain_transitions.has(weapon_def.weapon_category):
		var cat_matched: Variant = terrain_transitions[weapon_def.weapon_category]
		if cat_matched is Dictionary:
			return (cat_matched as Dictionary).duplicate(true)
	return {}


static func from_dict(d: Dictionary) -> TerrainDef:
	var t: TerrainDef = TerrainDef.new()
	t.id = String(d.get("id", ""))
	t.name = String(d.get("name", t.id))
	t.avoid = int(d.get("avoid", 0))
	t.def = int(d.get("def", 0))
	t.res = int(d.get("res", 0))
	t.heal_pct = int(d.get("heal_pct", 0))
	t.color = String(d.get("color", "#6b8e4e"))
	t.default_elevation = float(d.get("default_elevation", 0.0))
	t.max_hp = int(d.get("max_hp", 0))
	t.destroyed_terrain = String(d.get("destroyed_terrain", ""))
	if d.has("destroyed_elevation") and d["destroyed_elevation"] != null:
		t.has_destroyed_elevation = true
		t.destroyed_elevation = float(d["destroyed_elevation"])

	var raw_costs: Variant = d.get("move_cost", {})
	if raw_costs is Dictionary:
		for mv_type: Variant in raw_costs.keys():
			t.move_cost[String(mv_type)] = int(raw_costs[mv_type])

	var raw_transitions: Variant = d.get("terrain_transitions", {})
	if raw_transitions is Dictionary:
		for tag_key: Variant in raw_transitions.keys():
			var raw_rule: Variant = raw_transitions[tag_key]
			if raw_rule is Dictionary:
				var rule_dict: Dictionary = raw_rule as Dictionary
				t.terrain_transitions[String(tag_key)] = {
					"target_terrain": String(rule_dict.get("target_terrain", "")),
					"instant": bool(rule_dict.get("instant", false)),
					"damage_mult": float(rule_dict.get("damage_mult", 1.0)),
				}

	return t
