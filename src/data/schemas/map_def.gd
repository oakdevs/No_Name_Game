class_name MapDef
extends RefCounted
## Typed tactical map layout and unit spawn definition (maps/<map_id>.json).

var id: String = ""
var name: String = ""
## Place in the pack's map list; maps with the same order are listed by name.
var order: int = 0
var width: int = 0
var height: int = 0
var default_terrain: String = "plains"
var backdrop_id: String = ""
var fog_of_war: bool = false
var factions: Array[String] = []
var tiles: Array[Dictionary] = []
var spawns: Array[Dictionary] = []
var objective: Dictionary = {
	"type": "rout",
	"boss_id": "",
	"turns": 0,
	"tile_x": -1,
	"tile_y": -1,
	"label": "",
}
var reinforcements: Array[Dictionary] = []
var intro_cutscene: Array[Dictionary] = []
var outro_victory: Array[Dictionary] = []
var outro_defeat: Array[Dictionary] = []


func get_tile_map() -> Dictionary:
	var tile_map: Dictionary = {}
	for tile: Dictionary in tiles:
		var pos: Vector2i = Vector2i(int(tile.get("x", 0)), int(tile.get("y", 0)))
		tile_map[pos] = tile
	return tile_map


static func from_dict(d: Dictionary) -> MapDef:
	var m: MapDef = MapDef.new()
	m.id = String(d.get("id", ""))
	m.name = String(d.get("name", m.id))
	m.order = int(d.get("order", 0))
	m.width = int(d.get("width", 0))
	m.height = int(d.get("height", 0))
	m.default_terrain = String(d.get("default_terrain", "plains"))
	var raw_backdrop: String = _to_string_safe(d.get("backdrop_id", ""), "")
	m.backdrop_id = raw_backdrop if raw_backdrop != "" else m.id
	m.fog_of_war = _to_bool_safe(d.get("fog_of_war", false), false)

	var raw_factions: Variant = d.get("factions", ["player", "enemy"])
	if raw_factions is Array:
		for fac: Variant in raw_factions:
			m.factions.append(String(fac))

	var raw_tiles: Variant = d.get("tiles", [])
	if raw_tiles is Array:
		for raw_tile: Variant in raw_tiles:
			if raw_tile is Dictionary:
				var norm_tile: Dictionary = {
					"x": int(raw_tile.get("x", 0)),
					"y": int(raw_tile.get("y", 0)),
					"terrain": String(raw_tile.get("terrain", m.default_terrain)),
				}
				if raw_tile.has("elevation"):
					norm_tile["elevation"] = float(raw_tile["elevation"])
				m.tiles.append(norm_tile)

	var raw_spawns: Variant = d.get("spawns", [])
	if raw_spawns is Array:
		for raw_spawn: Variant in raw_spawns:
			if raw_spawn is Dictionary:
				m.spawns.append(_normalize_spawn(raw_spawn as Dictionary))

	m.objective = _normalize_objective(d.get("objective", {}))
	m.reinforcements = _normalize_reinforcements(d.get("reinforcements", []))
	m.intro_cutscene = _normalize_cutscene(d.get("intro_cutscene", []))
	m.outro_victory = _normalize_cutscene(d.get("outro_victory", []))
	m.outro_defeat = _normalize_cutscene(d.get("outro_defeat", []))

	return m


static func normalize_spawn(raw_spawn: Dictionary) -> Dictionary:
	return _normalize_spawn(raw_spawn)


static func _normalize_spawn(raw_spawn: Dictionary) -> Dictionary:
	var spawn_entry: Dictionary = {
		"unit_id": _to_string_safe(raw_spawn.get("unit_id", ""), ""),
		"character_id": _to_string_safe(raw_spawn.get("character_id", ""), ""),
		"faction": _to_string_safe(raw_spawn.get("faction", ""), ""),
		"x": int(raw_spawn.get("x", 0)),
		"y": int(raw_spawn.get("y", 0)),
	}
	for opt_key: String in ["display_name", "class_id", "active_class_id", "sprite_id", "portrait_id", "model_id", "ai_profile"]:
		if raw_spawn.has(opt_key):
			spawn_entry[opt_key] = _to_string_safe(raw_spawn[opt_key], "")
	return spawn_entry


static func _normalize_objective(raw_objective: Variant) -> Dictionary:
	var objective: Dictionary = {
		"type": "rout",
		"boss_id": "",
		"turns": 0,
		"tile_x": -1,
		"tile_y": -1,
		"label": "",
	}
	if raw_objective is Dictionary:
		var raw: Dictionary = raw_objective as Dictionary
		objective["type"] = _to_string_safe(raw.get("type", "rout"), "rout")
		objective["boss_id"] = _to_string_safe(raw.get("boss_id", ""), "")
		objective["turns"] = int(raw.get("turns", 0))
		objective["tile_x"] = int(raw.get("tile_x", -1))
		objective["tile_y"] = int(raw.get("tile_y", -1))
		objective["label"] = _to_string_safe(raw.get("label", ""), "")
	return objective


static func _normalize_reinforcements(raw_reinforcements: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if raw_reinforcements is Array:
		for raw_entry: Variant in raw_reinforcements:
			if not (raw_entry is Dictionary):
				continue
			var entry_dict: Dictionary = raw_entry as Dictionary
			var entry_spawns: Array[Dictionary] = []
			var raw_spawns: Variant = entry_dict.get("spawns", [])
			if raw_spawns is Array:
				for raw_spawn: Variant in raw_spawns:
					if raw_spawn is Dictionary:
						entry_spawns.append(_normalize_spawn(raw_spawn as Dictionary))
			result.append({
				"turn": int(entry_dict.get("turn", 0)),
				"phase": _to_string_safe(entry_dict.get("phase", ""), ""),
				"faction": _to_string_safe(entry_dict.get("faction", ""), ""),
				"spawns": entry_spawns,
			})
	return result


static func _normalize_cutscene(raw_beats: Variant) -> Array[Dictionary]:
	var beats: Array[Dictionary] = []
	if raw_beats is Array:
		for raw_beat: Variant in raw_beats:
			if raw_beat is Dictionary:
				beats.append(_normalize_beat(raw_beat as Dictionary))
	return beats


static func _normalize_beat(raw: Dictionary) -> Dictionary:
	var kind: String = _to_string_safe(raw.get("kind", "dialogue"), "dialogue")
	var speaker: String = _to_string_safe(raw.get("speaker", ""), "")
	if speaker == "" and kind == "narration":
		speaker = "Narrator"
	var raw_side: String = _to_string_safe(raw.get("side", "left"), "left")
	var side: String = "right" if raw_side.to_lower() == "right" else "left"
	return {
		"kind": kind,
		"speaker": speaker,
		"portrait_id": _to_string_safe(raw.get("portrait_id", ""), ""),
		"side": side,
		"text": _to_string_safe(raw.get("text", ""), ""),
		"title": _to_string_safe(raw.get("title", ""), ""),
		"subtitle": _to_string_safe(raw.get("subtitle", ""), ""),
		"background": _to_string_safe(raw.get("background", ""), ""),
		"sfx": _to_string_safe(raw.get("sfx", ""), ""),
	}


static func _to_string_safe(value: Variant, fallback: String) -> String:
	if value == null:
		return fallback
	return String(value)


static func _to_bool_safe(value: Variant, fallback: bool = false) -> bool:
	if value is bool:
		return value as bool
	if value is int:
		return int(value) != 0
	if value is float:
		return not is_zero_approx(float(value))
	if value is String:
		var text: String = (value as String).strip_edges().to_lower()
		if text == "true" or text == "1":
			return true
		if text == "false" or text == "0":
			return false
	return fallback
