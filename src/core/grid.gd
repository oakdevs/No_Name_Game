class_name TacticalGrid
extends RefCounted
## Pure spatial representation of a tactical map's tiles, terrain IDs, and elevations.
## Holds zero scene-tree dependencies and queries TerrainDef via DataRegistry.

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
]

var map_id: String = ""
var width: int = 0
var height: int = 0

var _registry: DataRegistry = null
var _terrain_ids: PackedStringArray = PackedStringArray()
var _elevations: PackedFloat64Array = PackedFloat64Array()
var _base_terrain_ids: PackedStringArray = PackedStringArray()
var _base_elevations: PackedFloat64Array = PackedFloat64Array()
var _tile_hp: PackedInt32Array = PackedInt32Array()
var _tile_max_hp: PackedInt32Array = PackedInt32Array()


func setup(map_def: MapDef, registry: DataRegistry) -> void:
	_registry = registry
	_terrain_ids = PackedStringArray()
	_elevations = PackedFloat64Array()
	_base_terrain_ids = PackedStringArray()
	_base_elevations = PackedFloat64Array()
	_tile_hp = PackedInt32Array()
	_tile_max_hp = PackedInt32Array()

	if map_def == null:
		map_id = ""
		width = 0
		height = 0
		return

	map_id = map_def.id
	width = maxi(0, map_def.width)
	height = maxi(0, map_def.height)

	var tile_count: int = width * height
	if tile_count == 0:
		return

	var default_terrain_id: String = map_def.default_terrain
	var default_elev: float = 0.0
	if _registry != null:
		var default_def: TerrainDef = _registry.get_terrain(default_terrain_id)
		if default_def != null:
			default_elev = default_def.default_elevation

	_terrain_ids.resize(tile_count)
	_elevations.resize(tile_count)
	_base_terrain_ids.resize(tile_count)
	_base_elevations.resize(tile_count)
	_tile_hp.resize(tile_count)
	_tile_max_hp.resize(tile_count)
	for i: int in range(tile_count):
		_terrain_ids[i] = default_terrain_id
		_elevations[i] = default_elev

	for tile: Dictionary in map_def.tiles:
		var pos: Vector2i = Vector2i(int(tile.get("x", -1)), int(tile.get("y", -1)))
		if not is_in_bounds(pos):
			continue
		var idx: int = _index(pos)
		var terrain_id: String = String(tile.get("terrain", default_terrain_id))
		_terrain_ids[idx] = terrain_id

		if tile.has("elevation"):
			_elevations[idx] = float(tile["elevation"])
		elif _registry != null:
			var tdef: TerrainDef = _registry.get_terrain(terrain_id)
			_elevations[idx] = tdef.default_elevation if tdef != null else 0.0
		else:
			_elevations[idx] = 0.0

	for i: int in range(tile_count):
		var tid: String = _terrain_ids[i]
		_base_terrain_ids[i] = tid
		_base_elevations[i] = _elevations[i]
		var tdef: TerrainDef = _registry.get_terrain(tid) if _registry != null else null
		var mhp: int = tdef.max_hp if tdef != null else 0
		_tile_hp[i] = mhp
		_tile_max_hp[i] = mhp


func is_in_bounds(pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.x < width and pos.y >= 0 and pos.y < height


func get_terrain_id(pos: Vector2i) -> String:
	if not is_in_bounds(pos):
		return ""
	return _terrain_ids[_index(pos)]


func get_terrain(pos: Vector2i) -> TerrainDef:
	if not is_in_bounds(pos) or _registry == null:
		return null
	return _registry.get_terrain(_terrain_ids[_index(pos)])


func get_elevation(pos: Vector2i) -> float:
	if not is_in_bounds(pos):
		return 0.0
	return _elevations[_index(pos)]


func get_move_cost(pos: Vector2i, movement_type: String) -> int:
	var tdef: TerrainDef = get_terrain(pos)
	if tdef == null:
		return -1
	return tdef.get_move_cost(movement_type)


func get_tile_hp(pos: Vector2i) -> int:
	if not is_in_bounds(pos):
		return 0
	return _tile_hp[_index(pos)]


func get_tile_max_hp(pos: Vector2i) -> int:
	if not is_in_bounds(pos):
		return 0
	return _tile_max_hp[_index(pos)]


func is_tile_targetable(pos: Vector2i, weapon_def: ItemDef = null) -> bool:
	if not is_in_bounds(pos):
		return false
	if weapon_def != null and not weapon_def.can_target_terrain:
		return false
	var tdef: TerrainDef = get_terrain(pos)
	if tdef == null:
		return false
	if tdef.is_destructible() and get_tile_hp(pos) > 0:
		return true
	if weapon_def != null:
		var trans: Dictionary = tdef.get_transition_for_weapon(weapon_def)
		if not trans.is_empty():
			var target_tid: String = String(trans.get("target_terrain", ""))
			if target_tid != "" and target_tid != tdef.id:
				return true
	return false


func set_tile_terrain(pos: Vector2i, new_terrain_id: String, new_elevation: float = NAN) -> bool:
	if not is_in_bounds(pos) or _registry == null or new_terrain_id == "":
		return false
	var new_def: TerrainDef = _registry.get_terrain(new_terrain_id)
	if new_def == null:
		return false
	var idx: int = _index(pos)
	if is_nan(new_elevation):
		var old_def: TerrainDef = _registry.get_terrain(_terrain_ids[idx])
		var old_default: float = old_def.default_elevation if old_def != null else 0.0
		new_elevation = _elevations[idx] + new_def.default_elevation - old_default
	_elevations[idx] = new_elevation
	_terrain_ids[idx] = new_terrain_id
	_tile_hp[idx] = new_def.max_hp
	_tile_max_hp[idx] = new_def.max_hp
	return true


func damage_tile(pos: Vector2i, amount: int) -> Dictionary:
	if not is_in_bounds(pos):
		return {
			"hp_before": 0,
			"hp_after": 0,
			"max_hp": 0,
			"destroyed": false,
		}
	var idx: int = _index(pos)
	var hp_before: int = _tile_hp[idx]
	var max_hp: int = _tile_max_hp[idx]
	var hp_after: int = maxi(0, hp_before - maxi(0, amount))
	_tile_hp[idx] = hp_after
	return {
		"hp_before": hp_before,
		"hp_after": hp_after,
		"max_hp": max_hp,
		"destroyed": max_hp > 0 and hp_after <= 0,
	}


func serialize_overrides() -> Dictionary:
	var tiles_out: Array[Dictionary] = []
	var tile_count: int = width * height
	for i: int in range(tile_count):
		var cur_tid: String = _terrain_ids[i]
		var base_tid: String = _base_terrain_ids[i] if i < _base_terrain_ids.size() else cur_tid
		var cur_elev: float = _elevations[i]
		var base_elev: float = _base_elevations[i] if i < _base_elevations.size() else cur_elev
		var cur_hp: int = _tile_hp[i]
		var base_def: TerrainDef = _registry.get_terrain(base_tid) if _registry != null else null
		var initial_max_hp: int = base_def.max_hp if base_def != null else 0

		if cur_tid != base_tid or not is_equal_approx(cur_elev, base_elev) or cur_hp != initial_max_hp:
			var x: int = i % width
			var y: int = int(i / width)
			tiles_out.append({
				"x": x,
				"y": y,
				"terrain": cur_tid,
				"elevation": cur_elev,
				"hp": cur_hp,
			})
	return { "tiles": tiles_out }


func deserialize_overrides(data: Dictionary) -> void:
	var tile_count: int = mini(_terrain_ids.size(), _base_terrain_ids.size())
	for i: int in range(tile_count):
		var base_tid: String = _base_terrain_ids[i]
		_terrain_ids[i] = base_tid
		_elevations[i] = _base_elevations[i] if i < _base_elevations.size() else 0.0
		var base_def: TerrainDef = _registry.get_terrain(base_tid) if _registry != null else null
		var base_mhp: int = base_def.max_hp if base_def != null else 0
		_tile_hp[i] = base_mhp
		_tile_max_hp[i] = base_mhp

	if data.is_empty():
		return
	var raw_tiles: Variant = data.get("tiles", [])
	if not (raw_tiles is Array):
		return
	for entry: Variant in (raw_tiles as Array):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var pos: Vector2i = Vector2i(int(d.get("x", -1)), int(d.get("y", -1)))
		if not is_in_bounds(pos):
			continue
		var idx: int = _index(pos)
		var tid: String = String(d.get("terrain", _terrain_ids[idx]))
		var tdef: TerrainDef = _registry.get_terrain(tid) if _registry != null else null
		if tdef != null:
			_terrain_ids[idx] = tid
			_tile_max_hp[idx] = tdef.max_hp
		elif tid != "":
			_terrain_ids[idx] = tid
		if d.has("elevation"):
			_elevations[idx] = float(d["elevation"])
		if d.has("hp"):
			_tile_hp[idx] = maxi(0, int(d["hp"]))
		elif tdef != null:
			_tile_hp[idx] = tdef.max_hp


func get_neighbors(pos: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	if not is_in_bounds(pos):
		return neighbors
	for dir: Vector2i in CARDINAL_DIRS:
		var candidate: Vector2i = pos + dir
		if is_in_bounds(candidate):
			neighbors.append(candidate)
	return neighbors


static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _index(pos: Vector2i) -> int:
	return pos.y * width + pos.x
