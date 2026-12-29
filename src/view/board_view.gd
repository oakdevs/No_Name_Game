class_name BoardView
extends Node3D
## Read-only 2.5D tactical diorama board presenter.
## Builds sculpted elevated terrain tiles via TerrainProps, diorama lighting & sky,
## outer stone plinth framing, rotatable TacticalCamera, UnitView instances,
## tactical tile overlays (move, attack, danger zone, path preview), and an
## animated golden 3D tile cursor.
## Strictly read-only observer: never mutates BattleState or UnitInstance.

const TILE_SIZE: float = 1.0
const INVALID_TILE: Vector2i = Vector2i(-1, -1)
## From a unit's feet to just above its health bar.
const UNIT_VIEW_HEIGHT: float = 1.35
const SEIZE_SHRINE_GLB_PATH: String = "res://assets/models/props/prop_seize_shrine.glb"

const OVERLAY_Y_OFFSET: float = 0.016
const DANGER_Y_OFFSET: float = 0.014
const MOVE_Y_OFFSET: float = 0.016
const ATTACK_Y_OFFSET: float = 0.019
const ASSIST_Y_OFFSET: float = 0.020
const TERRAIN_TARGET_Y_OFFSET: float = 0.021
const WAVE_Y_OFFSET: float = 0.015
const WAVE_SIGN_HEIGHT: float = 0.60
const PATH_Y_OFFSET: float = 0.012
const CURSOR_Y_OFFSET: float = 0.014
## Fog sits above terrain but below tactical overlays (path 0.012 / danger 0.014 / move 0.016 / attack 0.019).
const FOG_Y_OFFSET: float = 0.008
const FOG_QUAD_HALF_EXTENT: float = 0.496
const FOG_UNREVEALED_ALPHA: float = 0.88
const FOG_EXPLORED_ALPHA: float = 0.48

const COLOR_MOVE_OVERLAY: Color = Color(0.20, 0.58, 1.0, 0.62)
const COLOR_ATTACK_OVERLAY: Color = Color(1.0, 0.26, 0.24, 0.66)
const COLOR_OVERLAY_ASSIST: Color = Color(0.18, 0.85, 0.68, 0.44)
const COLOR_TERRAIN_TARGET_OVERLAY: Color = Color(1.0, 0.58, 0.14, 0.68)
const COLOR_DANGER_OVERLAY: Color = Color(0.92, 0.16, 0.58, 0.48)
const COLOR_WAVE_OVERLAY: Color = Color(1.0, 0.55, 0.12, 0.88)
const COLOR_PATH_GOLD: Color = Color(1.0, 0.83, 0.24, 0.97)
const COLOR_PATH_CREAM: Color = Color(1.0, 0.96, 0.78, 1.0)
const COLOR_PATH_ALT: Color = Color(1.0, 0.91, 0.46, 0.97)
const COLOR_CURSOR_GOLD: Color = Color(1.0, 0.84, 0.22, 1.0)
const COLOR_CURSOR_RIM: Color = Color(1.0, 0.88, 0.42, 0.72)
const COLOR_CURSOR_GLOW: Color = Color(1.0, 0.88, 0.35, 0.22)

## Cursor stays anchored to the tile: tiny pulse-only bob keeps it crisp and grounded.
const CURSOR_BOB_AMPLITUDE: float = 0.005
const CURSOR_BOB_SPEED: float = 3.4
const CURSOR_PULSE_SPEED: float = 4.8
const PATH_RIBBON_OFFSET: float = 0.0085
const PATH_ACCENT_OFFSET: float = 0.0125

const WATER_SHIMMER_SPEED: float = 2.1
const WATER_DRIFT_SPEED_X: float = 0.48
const WATER_DRIFT_SPEED_Y: float = 0.022
const WATER_GLINT_COLOR: Color = Color(0.32, 0.68, 0.92, 1.0)

const WEATHER_FOCUS_HEIGHT: float = 2.2
const WEATHER_BOX_EXTENTS: Vector3 = Vector3(10.5, 2.3, 10.5)
const WEATHER_DOT_TEXTURE_SIZE: int = 16
const AMBIENT_FLICKER_NAMES: PackedStringArray = [
	"burn_flame_outer",
	"burn_flame_mid",
	"burn_flame_core",
	"burn_ember_patch",
	"scorched_ember_crack",
	"fort_torch_flame",
]

static var _weather_dot_texture: ImageTexture = null

var _initialized: bool = false
var _terrain_props: TerrainProps = TerrainProps.new()

var _lighting_root: Node3D = null
var _world_env: WorldEnvironment = null
var _sky_mat: ProceduralSkyMaterial = null
var _sun_light: DirectionalLight3D = null
var _fill_light: DirectionalLight3D = null
var _rim_light: DirectionalLight3D = null
var _camera: TacticalCamera = null
var _weather_root: Node3D = null
var _weather_particles: Array[CPUParticles3D] = []
var _weather_material: StandardMaterial3D = null
var _weather_quad_mesh: QuadMesh = null
var _weather_biome: String = ""
var _flicker_materials: Dictionary = {}

var _plinth_root: Node3D = null
var _tiles_root: Node3D = null
var _overlays_root: Node3D = null
var _danger_overlay_root: Node3D = null
var _move_overlay_root: Node3D = null
var _attack_overlay_root: Node3D = null
var _assist_overlay_root: Node3D = null
var _terrain_target_overlay_root: Node3D = null
var _wave_overlay_root: Node3D = null
var _path_preview_root: Node3D = null
var _cursor_root: Node3D = null
var _cursor_frame: Node3D = null
var _cursor_mat: StandardMaterial3D = null
var _units_root: Node3D = null
var _effects_root: Node3D = null

var _board_width: int = 0
var _board_height: int = 0
var _tile_nodes: Dictionary = {}
var _tile_terrain_ids: Dictionary = {}
var _tile_top_y: Dictionary = {}
var _average_top_y: float = 0.53
var _max_top_y: float = 0.53

var _unit_views: Dictionary = {}
var _cursor_tile: Vector2i = Vector2i.ZERO
var _has_valid_cursor: bool = false
var _selected_unit_id: String = ""
var _hovered_unit_id: String = ""

var _danger_zone_tiles: Array[Vector2i] = []
var _danger_zone_visible: bool = false
var _wave_tiles: Array[Vector2i] = []

var _fog_root: Node3D = null
var _seize_marker_root: Node3D = null
var _seize_shrine_scene: PackedScene = null
var _seize_shrine_probed: bool = false
var _fog_unrevealed_mat: StandardMaterial3D = null
var _fog_explored_mat: StandardMaterial3D = null
var _fog_enabled: bool = false
var _fog_visible_tiles: Array[Vector2i] = []
var _fog_explored_tiles: Array[Vector2i] = []
var _fog_visible_lookup: Dictionary = {}
var _fog_explored_lookup: Dictionary = {}

var _overlay_plane_mesh: PlaneMesh = null
var _move_overlay_mat: StandardMaterial3D = null
var _attack_overlay_mat: StandardMaterial3D = null
var _assist_overlay_mat: StandardMaterial3D = null
var _terrain_target_overlay_mat: StandardMaterial3D = null
var _danger_overlay_mat: StandardMaterial3D = null
var _wave_overlay_mat: StandardMaterial3D = null
var _path_gold_mat: StandardMaterial3D = null
var _path_alt_mat: StandardMaterial3D = null
var _path_core_mat: StandardMaterial3D = null
var _cached_move_overlay: Array[Vector2i] = []
var _cached_attack_overlay: Array[Vector2i] = []
var _assist_overlay_tiles: Array[Vector2i] = []
var _assist_requested_tiles: Array[Vector2i] = []
var _cached_terrain_target_overlay: Array[Vector2i] = []
var _cached_path_preview: Array[Vector2i] = []
var _unit_box_mesh: BoxMesh = null
var _path_disc_mesh: CylinderMesh = null
var _path_chevron_mesh: ArrayMesh = null
var _path_ring_mesh: ArrayMesh = null
var _path_arrow_mesh: ArrayMesh = null

var _water_materials: Array[StandardMaterial3D] = []
var _anim_time: float = 0.0


func _ready() -> void:
	_ensure_scene_rig()


func _process(delta: float) -> void:
	if not _initialized:
		return

	_anim_time += delta
	_animate_cursor()
	_animate_overlay_pulses()
	_animate_water_shimmer()
	_animate_ambient_flicker()
	_animate_weather_follow()


func build_from_state(state: BattleState) -> void:
	_ensure_scene_rig()

	_clear_weather()
	_clear_ambient_flicker()
	_reset_fog_state()
	_clear_children(_plinth_root)
	_clear_children(_tiles_root)
	_clear_children(_units_root)
	_clear_children(_effects_root)
	_clear_children(_seize_marker_root)
	_unit_views.clear()
	_tile_nodes.clear()
	_tile_terrain_ids.clear()
	_tile_top_y.clear()
	_water_materials.clear()
	_selected_unit_id = ""
	_hovered_unit_id = ""
	clear_action_overlays()
	set_danger_zone_overlay([], false)
	set_wave_overlay([])

	if state == null or state.grid == null or state.grid.width <= 0 or state.grid.height <= 0:
		_board_width = 0
		_board_height = 0
		_average_top_y = TerrainProps.compute_tile_top_y("plains", 0.0)
		_max_top_y = _average_top_y
		_has_valid_cursor = false
		if _cursor_root != null:
			_cursor_root.visible = false
		_apply_biome_mood("plains")
		return

	var grid: TacticalGrid = state.grid
	_board_width = grid.width
	_board_height = grid.height

	if _sun_light != null:
		_sun_light.directional_shadow_max_distance = clampf(float(maxi(_board_width, _board_height)) * 2.8, 65.0, 145.0)

	var sum_top_y: float = 0.0
	var tile_count: int = 0
	_max_top_y = 0.0

	for y: int in range(_board_height):
		for x: int in range(_board_width):
			var tile_pos: Vector2i = Vector2i(x, y)
			var terrain_id: String = grid.get_terrain_id(tile_pos)
			var terrain_def: TerrainDef = grid.get_terrain(tile_pos)
			var elevation: float = grid.get_elevation(tile_pos)

			var tile_node: Node3D = _terrain_props.build_tile_node(
				tile_pos,
				terrain_def,
				elevation,
				TILE_SIZE,
				true
			)
			tile_node.position = Vector3(
				(float(x) + 0.5) * TILE_SIZE,
				0.0,
				(float(y) + 0.5) * TILE_SIZE
			)
			_tiles_root.add_child(tile_node)
			_tile_nodes[tile_pos] = tile_node
			_tile_terrain_ids[tile_pos] = terrain_id
			if terrain_id == "water" or terrain_id == "bridge":
				_register_water_material_from_tile(tile_node)
			_collect_flicker_from_node(tile_node)

			var top_y: float = TerrainProps.compute_tile_top_y(terrain_id, elevation)
			_tile_top_y[tile_pos] = top_y
			sum_top_y += top_y
			tile_count += 1
			if top_y > _max_top_y:
				_max_top_y = top_y

	_average_top_y = sum_top_y / float(maxi(1, tile_count))

	_build_diorama_plinth(_board_width, _board_height)

	_camera.tile_origin_offset = Vector2(0.5, 0.5)
	_camera.configure_bounds(_board_width, _board_height, TILE_SIZE)
	var center_world: Vector3 = Vector3(
		float(_board_width) * TILE_SIZE * 0.5,
		_average_top_y,
		float(_board_height) * TILE_SIZE * 0.5
	)
	_camera.focus_world_pos(center_world, true)

	sync_units(state, true)
	_build_seize_objective_marker(state)

	var initial_cursor: Vector2i = Vector2i(_board_width / 2, _board_height / 2)
	var player_units: Array[UnitInstance] = state.get_faction_units("player", true)
	if not player_units.is_empty():
		initial_cursor = player_units[0].pos
	set_cursor_tile(initial_cursor)

	var biome: String = _determine_biome(state)
	_apply_biome_mood(biome)
	_build_biome_weather(biome)
	_position_weather_root()


func sync_units(state: BattleState, snap_positions: bool = true) -> void:
	_ensure_scene_rig()
	if state == null:
		return

	var seen_ids: Dictionary = {}
	var boss_unit_id: String = ""
	if state.registry != null and state.map_id != "":
		var mdef: MapDef = state.registry.get_map_def(state.map_id)
		if mdef != null and String(mdef.objective.get("type", "")) == "defeat_boss":
			boss_unit_id = String(mdef.objective.get("boss_id", ""))
	var all_units: Array[UnitInstance] = state.get_all_units(false)
	for unit: UnitInstance in all_units:
		if unit == null or unit.unit_id == "":
			continue
		seen_ids[unit.unit_id] = true
		var world_pos: Vector3 = get_tile_surface_world_pos(unit.pos)
		var uv: UnitView = get_unit_view(unit.unit_id)
		if uv == null:
			uv = UnitView.new()
			_units_root.add_child(uv)
			uv.setup(unit, state.registry, world_pos)
			_unit_views[unit.unit_id] = uv
		else:
			uv.sync_from_unit(unit, state.registry, world_pos, snap_positions)
		uv.set_acted_display(unit.faction == state.get_current_faction())
		if uv.has_method("set_boss_marker"):
			uv.set_boss_marker(boss_unit_id != "" and unit.unit_id == boss_unit_id)

	var stale_ids: Array[String] = []
	for uid_key: Variant in _unit_views.keys():
		var uid: String = String(uid_key)
		if not seen_ids.has(uid):
			stale_ids.append(uid)

	for stale_id: String in stale_ids:
		var stale_view: UnitView = _unit_views[stale_id] as UnitView
		_unit_views.erase(stale_id)
		if is_instance_valid(stale_view):
			if stale_view.get_parent() != null:
				stale_view.get_parent().remove_child(stale_view)
			stale_view.queue_free()

	set_wave_overlay(get_incoming_wave_tiles(state))
	_apply_unit_highlights()
	if _fog_enabled:
		_apply_fog_to_unit_views()


## Tiles where the next reinforcement wave will appear, from one turn before it is due.
## In fog, only tiles the player can see right now are listed. Also meant for the minimap.
static func get_incoming_wave_tiles(state: BattleState) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	if state == null or state.registry == null or state.battle_over:
		return tiles
	var map_def: MapDef = state.registry.get_map_def(state.map_id)
	if map_def == null:
		return tiles

	# Same rule as BattleState: a wave has arrived once any of its units exists.
	var next_turn: int = state.get_turn_number() + 1
	var pending: Array[Dictionary] = []
	for wave: Dictionary in map_def.reinforcements:
		var wave_turn: int = int(wave.get("turn", 0))
		if wave_turn > next_turn or _has_wave_arrived(state, wave):
			continue
		if not pending.is_empty() and wave_turn < int(pending[0].get("turn", 0)):
			pending.clear()
		if pending.is_empty() or wave_turn == int(pending[0].get("turn", 0)):
			pending.append(wave)

	for wave: Dictionary in pending:
		for spawn: Variant in (wave.get("spawns", []) as Array):
			var entry: Dictionary = spawn as Dictionary
			var tile: Vector2i = Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
			if state.is_tile_visible(tile, "player") and not tiles.has(tile):
				tiles.append(tile)
	return tiles


static func _has_wave_arrived(state: BattleState, wave: Dictionary) -> bool:
	for spawn: Variant in (wave.get("spawns", []) as Array):
		if state.get_unit(String((spawn as Dictionary).get("unit_id", ""))) != null:
			return true
	return false


## Moves the camera to where the most units can be seen beside the HUD's panels: all of the
## player's if possible, and as many others as fit.
func frame_units(state: BattleState, covered: Array[Rect2], immediate: bool = false) -> void:
	_ensure_scene_rig()
	if state == null or not is_inside_tree():
		return
	var own: Array[Vector3] = []
	var others: Array[Vector3] = []
	for unit: UnitInstance in state.get_all_units():
		if not unit.alive:
			continue
		if unit.faction == "player":
			own.append(get_tile_surface_world_pos(unit.pos))
		elif state.is_unit_visible_to_player(unit.unit_id):
			others.append(get_tile_surface_world_pos(unit.pos))
	_camera.apply_framing(
		_camera.find_framing(own, others, covered, get_viewport().get_visible_rect().size), immediate
	)


## Starts the short pan from the objective to end_tile, or to the given place instead of its
## middle. Returns false if there is nothing to show.
func play_opening_pan(state: BattleState, end_tile: Vector2i, end_focus: Variant = null) -> bool:
	_ensure_scene_rig()
	var start_tile: Vector2i = _get_opening_pan_start(state)
	if start_tile == INVALID_TILE:
		return false
	var end: Vector3 = end_focus as Vector3 if end_focus is Vector3 else get_tile_surface_world_pos(end_tile)
	return _camera.start_opening_pan(get_tile_surface_world_pos(start_tile), end)


## The seize tile, else the boss, else the middle of the enemies. Never anything hidden by fog.
func _get_opening_pan_start(state: BattleState) -> Vector2i:
	if state == null or state.registry == null:
		return INVALID_TILE
	var map_def: MapDef = state.registry.get_map_def(state.map_id)
	var objective: Dictionary = map_def.objective if map_def != null else {}
	match String(objective.get("type", "")):
		"seize":
			return state.get_objective_target_tile()
		"defeat_boss":
			var boss: UnitInstance = state.get_unit(String(objective.get("boss_id", "")))
			if boss != null and state.is_unit_visible_to_player(boss.unit_id):
				return boss.pos
			return INVALID_TILE

	var sum: Vector2i = Vector2i.ZERO
	var count: int = 0
	for unit: UnitInstance in state.get_faction_units("enemy", true):
		if state.is_unit_visible_to_player(unit.unit_id):
			sum += unit.pos
			count += 1
	return sum / count if count > 0 else INVALID_TILE


## Brings the units standing on these tiles comfortably into view, from the feet to the health
## bar, with one smooth camera move. Returns its seconds, 0 when all of them are in view already.
func show_tiles(tiles: Array[Vector2i], speed_scale: float = 1.0) -> float:
	return get_camera().show_points(_get_unit_points(tiles), speed_scale)


func are_tiles_in_view(tiles: Array[Vector2i]) -> bool:
	return get_camera().are_points_in_view(_get_unit_points(tiles))


func can_show_tiles_together(tiles: Array[Vector2i]) -> bool:
	return get_camera().can_show_together(_get_unit_points(tiles))


func _get_unit_points(tiles: Array[Vector2i]) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for tile: Vector2i in tiles:
		var feet: Vector3 = get_tile_surface_world_pos(tile)
		points.append(feet)
		points.append(feet + Vector3.UP * UNIT_VIEW_HEIGHT)
	return points


func get_unit_view(unit_id: String) -> UnitView:
	if not _unit_views.has(unit_id):
		return null
	var raw: Variant = _unit_views[unit_id]
	if raw is UnitView and is_instance_valid(raw as UnitView):
		return raw as UnitView
	return null


## The land of the current map ("plains", "frost", ...), empty before a battle is shown.
func get_biome() -> String:
	return _weather_biome


func get_camera() -> TacticalCamera:
	_ensure_scene_rig()
	return _camera


func get_effects_root() -> Node3D:
	_ensure_scene_rig()
	return _effects_root


func get_tile_surface_world_pos(tile: Vector2i) -> Vector3:
	var top_y: float = _average_top_y
	if _tile_top_y.has(tile):
		top_y = float(_tile_top_y[tile])
	return Vector3(
		(float(tile.x) + 0.5) * TILE_SIZE,
		top_y,
		(float(tile.y) + 0.5) * TILE_SIZE
	)


func set_cursor_tile(tile: Vector2i) -> void:
	_ensure_scene_rig()
	if not _is_tile_in_bounds(tile):
		_has_valid_cursor = false
		if _cursor_root != null:
			_cursor_root.visible = false
		return

	_cursor_tile = tile
	_has_valid_cursor = true
	var surface: Vector3 = get_tile_surface_world_pos(tile)
	_cursor_root.position = Vector3(surface.x, surface.y + CURSOR_Y_OFFSET, surface.z)
	_cursor_frame.position.y = 0.0
	_cursor_root.visible = true


func get_cursor_tile() -> Vector2i:
	return _cursor_tile


func set_selected_unit(unit_id: String) -> void:
	_ensure_scene_rig()
	if _selected_unit_id == unit_id:
		return
	var prev: UnitView = get_unit_view(_selected_unit_id)
	if prev != null:
		prev.set_selected(false)
	_selected_unit_id = unit_id
	var next_uv: UnitView = get_unit_view(_selected_unit_id)
	if next_uv != null:
		next_uv.set_selected(true)


func set_hovered_unit(unit_id: String) -> void:
	_ensure_scene_rig()
	if _hovered_unit_id == unit_id:
		return
	var prev: UnitView = get_unit_view(_hovered_unit_id)
	if prev != null:
		prev.set_hovered(false)
	_hovered_unit_id = unit_id
	var next_uv: UnitView = get_unit_view(_hovered_unit_id)
	if next_uv != null:
		next_uv.set_hovered(true)


func set_fog_visibility(
	visible_tiles: Array[Vector2i],
	explored_tiles: Array[Vector2i],
	enabled: bool
) -> void:
	_ensure_scene_rig()

	if not enabled or visible_tiles.is_empty():
		_disable_fog_and_restore_units()
		return

	if enabled and _fog_enabled and visible_tiles == _fog_visible_tiles and explored_tiles == _fog_explored_tiles:
		_apply_fog_to_unit_views()
		_apply_fog_to_tile_props()
		return

	_fog_enabled = true
	_fog_visible_tiles.clear()
	_fog_explored_tiles.clear()
	_fog_visible_lookup.clear()
	_fog_explored_lookup.clear()
	for tile: Vector2i in visible_tiles:
		_fog_visible_tiles.append(tile)
		_fog_visible_lookup[tile] = true
	for tile: Vector2i in explored_tiles:
		_fog_explored_tiles.append(tile)
		_fog_explored_lookup[tile] = true
	_rebuild_fog_overlay()
	_apply_fog_to_unit_views()
	_refresh_fog_dependent_overlays()


func is_fog_enabled() -> bool:
	return _fog_enabled


func get_fog_visible_tiles() -> Array[Vector2i]:
	return _copy_tile_array(_fog_visible_tiles)


func get_fog_explored_tiles() -> Array[Vector2i]:
	return _copy_tile_array(_fog_explored_tiles)


func get_fog_overlay_child_count() -> int:
	if _fog_root == null:
		return 0
	return _fog_root.get_child_count()


func set_move_overlay(tiles: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	_apply_cached_tile_overlay(
		_cached_move_overlay,
		_move_overlay_root,
		tiles,
		_move_overlay_mat,
		MOVE_Y_OFFSET,
		"MoveTile"
	)


func set_attack_overlay(tiles: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	_apply_cached_tile_overlay(
		_cached_attack_overlay,
		_attack_overlay_root,
		tiles,
		_attack_overlay_mat,
		ATTACK_Y_OFFSET,
		"AttackTile"
	)


func set_assist_overlay(tiles: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	_assist_requested_tiles.clear()
	for tile: Vector2i in tiles:
		_assist_requested_tiles.append(tile)
	var filtered: Array[Vector2i] = _normalize_overlay_tiles(tiles)
	if filtered == _assist_overlay_tiles:
		return
	_assist_overlay_tiles.clear()
	for tile: Vector2i in filtered:
		_assist_overlay_tiles.append(tile)
	_rebuild_tile_overlay(
		_assist_overlay_root,
		_assist_overlay_tiles,
		_assist_overlay_mat,
		ASSIST_Y_OFFSET,
		"AssistTile"
	)


func get_assist_overlay_tiles() -> Array[Vector2i]:
	return _copy_tile_array(_assist_overlay_tiles)


func set_terrain_target_overlay(tiles: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	_apply_cached_tile_overlay(
		_cached_terrain_target_overlay,
		_terrain_target_overlay_root,
		tiles,
		_terrain_target_overlay_mat,
		TERRAIN_TARGET_Y_OFFSET,
		"TerrainTargetTile"
	)


## Marks the tiles where reinforcements will appear, with a warning sign above each.
func set_wave_overlay(tiles: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	if tiles == _wave_tiles:
		return
	_apply_cached_tile_overlay(
		_wave_tiles, _wave_overlay_root, tiles, _wave_overlay_mat, WAVE_Y_OFFSET, "WaveTile"
	)
	for marker: Node in _wave_overlay_root.get_children():
		var sign_label: Label3D = Label3D.new()
		sign_label.name = "WaveSign"
		sign_label.text = "!"
		sign_label.font_size = 150
		sign_label.pixel_size = 0.0052
		sign_label.outline_size = 26
		sign_label.modulate = Color(COLOR_WAVE_OVERLAY, 1.0)
		sign_label.outline_modulate = Color(0.05, 0.07, 0.12, 1.0)
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.position = Vector3(0.0, WAVE_SIGN_HEIGHT, 0.0)
		marker.add_child(sign_label)


func get_wave_overlay_tiles() -> Array[Vector2i]:
	return _copy_tile_array(_wave_tiles)


func set_danger_zone_overlay(tiles: Array[Vector2i], show: bool) -> void:
	_ensure_scene_rig()
	var same_tiles: bool = (tiles == _danger_zone_tiles)

	if show and _danger_zone_visible and same_tiles and not tiles.is_empty():
		return
	if (
		not show
		and not _danger_zone_visible
		and same_tiles
		and (_danger_overlay_root == null or _danger_overlay_root.get_child_count() == 0)
	):
		return

	_danger_zone_tiles.clear()
	for tile: Vector2i in tiles:
		_danger_zone_tiles.append(tile)
	_danger_zone_visible = show
	if not show or _danger_zone_tiles.is_empty():
		_clear_children(_danger_overlay_root)
		_danger_overlay_root.visible = false
		return

	_rebuild_tile_overlay(_danger_overlay_root, _danger_zone_tiles, _danger_overlay_mat, DANGER_Y_OFFSET, "DangerTile")
	_danger_overlay_root.visible = true


func set_move_path_preview(path: Array[Vector2i]) -> void:
	_ensure_scene_rig()
	if path == _cached_path_preview:
		return
	_cached_path_preview.clear()
	for tile: Vector2i in path:
		_cached_path_preview.append(tile)
	_clear_children(_path_preview_root)
	if path.size() < 2:
		return

	var valid_tiles: Array[Vector2i] = []
	var valid_points: Array[Vector3] = []
	for tile: Vector2i in path:
		if not _is_tile_in_bounds(tile):
			continue
		var p: Vector3 = get_tile_surface_world_pos(tile)
		valid_tiles.append(tile)
		valid_points.append(Vector3(p.x, p.y + PATH_Y_OFFSET, p.z))

	if valid_points.size() < 2:
		return

	# Grounded flat tactical route: low-profile discs hugging each tile top with
	# alternating gold/cream core, connected by flat ribbons split at elevation steps.
	for i: int in range(valid_points.size()):
		var pt: Vector3 = valid_points[i]
		var is_start: bool = (i == 0)
		var is_end: bool = (i == valid_points.size() - 1)

		var node_disc: MeshInstance3D = MeshInstance3D.new()
		node_disc.name = "PathNode_%d" % i
		node_disc.mesh = _path_disc_mesh
		var disc_mat: StandardMaterial3D = _path_core_mat
		if not is_end:
			disc_mat = _path_gold_mat if (i % 2) == 0 else _path_alt_mat
		node_disc.material_override = disc_mat
		node_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node_disc.position = pt
		var disc_r: float = 0.112 if is_end else (0.078 if is_start else 0.064)
		node_disc.scale = Vector3(disc_r, 0.006, disc_r)
		node_disc.set_meta("path_tile", valid_tiles[i])
		node_disc.set_meta("surface_y", pt.y - PATH_Y_OFFSET)
		_path_preview_root.add_child(node_disc)

		if i < valid_points.size() - 1:
			_add_path_segment(valid_tiles[i], valid_tiles[i + 1], i)

	# Flat destination ring + directional arrowhead/chevron pointing along the final step.
	var prev_pt: Vector3 = valid_points[valid_points.size() - 2]
	var end_pt: Vector3 = valid_points[valid_points.size() - 1]
	var end_tile: Vector2i = valid_tiles[valid_tiles.size() - 1]
	var end_surface_y: float = end_pt.y - PATH_Y_OFFSET
	var flat_dir: Vector3 = Vector3(end_pt.x - prev_pt.x, 0.0, end_pt.z - prev_pt.z)
	if flat_dir.length_squared() > 0.0001:
		var yaw: float = atan2(flat_dir.x, flat_dir.z)
		_add_path_destination_marker(end_pt, end_surface_y, end_tile, yaw)


func clear_action_overlays() -> void:
	_ensure_scene_rig()
	_clear_children(_move_overlay_root)
	_clear_children(_attack_overlay_root)
	_clear_children(_assist_overlay_root)
	_clear_children(_terrain_target_overlay_root)
	_clear_children(_path_preview_root)
	_cached_move_overlay.clear()
	_cached_attack_overlay.clear()
	_assist_overlay_tiles.clear()
	_assist_requested_tiles.clear()
	_cached_terrain_target_overlay.clear()
	_cached_path_preview.clear()


func rebuild_tile(tile_pos: Vector2i, state: BattleState) -> void:
	_ensure_scene_rig()
	if state == null or state.grid == null or not _is_tile_in_bounds(tile_pos):
		return

	if _tile_nodes.has(tile_pos):
		var old_node: Node3D = _tile_nodes[tile_pos] as Node3D
		_tile_nodes.erase(tile_pos)
		if is_instance_valid(old_node):
			if old_node.get_parent() != null:
				old_node.get_parent().remove_child(old_node)
			old_node.queue_free()

	var grid: TacticalGrid = state.grid
	var terrain_id: String = grid.get_terrain_id(tile_pos)
	var terrain_def: TerrainDef = grid.get_terrain(tile_pos)
	var elevation: float = grid.get_elevation(tile_pos)

	var tile_node: Node3D = _terrain_props.build_tile_node(
		tile_pos,
		terrain_def,
		elevation,
		TILE_SIZE,
		true
	)
	tile_node.position = Vector3(
		(float(tile_pos.x) + 0.5) * TILE_SIZE,
		0.0,
		(float(tile_pos.y) + 0.5) * TILE_SIZE
	)
	_tiles_root.add_child(tile_node)
	_tile_nodes[tile_pos] = tile_node
	_tile_terrain_ids[tile_pos] = terrain_id

	var top_y: float = TerrainProps.compute_tile_top_y(terrain_id, elevation)
	_tile_top_y[tile_pos] = top_y
	if top_y > _max_top_y:
		_max_top_y = top_y

	if terrain_id == "water" or terrain_id == "bridge":
		_register_water_material_from_tile(tile_node)
	_collect_flicker_from_node(tile_node)

	if _has_valid_cursor and _cursor_tile == tile_pos:
		set_cursor_tile(_cursor_tile)

	_refresh_overlays_for_rebuilt_tile(tile_pos)
	if _fog_enabled:
		_rebuild_fog_overlay()
		_apply_fog_to_unit_views()


func sync_tiles_from_state(state: BattleState) -> void:
	_ensure_scene_rig()
	if state == null or state.grid == null:
		return
	var max_w: int = mini(_board_width, state.grid.width)
	var max_h: int = mini(_board_height, state.grid.height)
	for y: int in range(max_h):
		for x: int in range(max_w):
			var pos: Vector2i = Vector2i(x, y)
			var desired_id: String = state.grid.get_terrain_id(pos)
			if desired_id != String(_tile_terrain_ids.get(pos, "")):
				rebuild_tile(pos, state)


func play_terrain_impact_effect(
	tile: Vector2i,
	popup_text: String,
	color: Color,
	transformed: bool = false
) -> void:
	_ensure_scene_rig()
	if not _is_tile_in_bounds(tile) or not is_inside_tree():
		return

	var surface: Vector3 = get_tile_surface_world_pos(tile)

	# 1. Billboarded floating impact popup over the target tile.
	if popup_text != "":
		var label: Label3D = Label3D.new()
		label.name = "TerrainImpactPopup"
		label.text = popup_text
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = color
		label.outline_modulate = Color(0.06, 0.05, 0.09, 1.0)
		label.outline_size = 10
		label.font_size = 48 if transformed else 42
		label.pixel_size = 0.0054
		label.no_depth_test = true
		label.render_priority = 11
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		var start_pos: Vector3 = surface + Vector3(0.0, 0.72, 0.0)
		var end_pos: Vector3 = start_pos + Vector3(0.0, 0.48, 0.0)
		label.position = start_pos
		label.scale = Vector3(0.72, 0.72, 0.72)
		_effects_root.add_child(label)

		var fade_col: Color = Color(color.r, color.g, color.b, 0.0)
		var fade_out: Color = Color(0.06, 0.05, 0.09, 0.0)
		var lbl_tween: Tween = label.create_tween()
		lbl_tween.tween_property(label, "scale", Vector3(1.16, 1.16, 1.16), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		lbl_tween.parallel().tween_property(label, "position", start_pos + Vector3(0.0, 0.16, 0.0), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lbl_tween.tween_property(label, "scale", Vector3.ONE, 0.08)
		lbl_tween.tween_interval(0.28 if transformed else 0.18)
		lbl_tween.tween_property(label, "position", end_pos, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lbl_tween.parallel().tween_property(label, "modulate", fade_col, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		lbl_tween.parallel().tween_property(label, "outline_modulate", fade_out, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		lbl_tween.tween_callback(func() -> void:
			if is_instance_valid(label):
				label.queue_free()
		)

	# 2. Expanding 3D stone/ember burst ring + outward debris sparks.
	var burst_root: Node3D = Node3D.new()
	burst_root.name = "TerrainBurstRing"
	burst_root.position = surface + Vector3(0.0, 0.12, 0.0)
	_effects_root.add_child(burst_root)

	var ring_mesh: TorusMesh = TorusMesh.new()
	ring_mesh.inner_radius = 0.14
	ring_mesh.outer_radius = 0.24
	ring_mesh.rings = 16
	ring_mesh.ring_segments = 8

	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.88)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(color.r, color.g, color.b, 1.0)
	ring_mat.emission_energy_multiplier = 2.4 if transformed else 1.7
	ring_mat.render_priority = 6

	var ring_inst: MeshInstance3D = MeshInstance3D.new()
	ring_inst.name = "ImpactRing"
	ring_inst.mesh = ring_mesh
	ring_inst.material_override = ring_mat
	ring_inst.scale = Vector3(0.35, 0.24, 0.35)
	ring_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst_root.add_child(ring_inst)

	var duration: float = 0.42 if transformed else 0.30
	var end_scale: float = 2.35 if transformed else 1.75
	var burst_tween: Tween = burst_root.create_tween()
	burst_tween.set_parallel(true)
	burst_tween.tween_property(ring_inst, "scale", Vector3(end_scale, 0.16, end_scale), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	burst_tween.tween_property(ring_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var shard_count: int = 6 if transformed else 4
	var shard_mat: StandardMaterial3D = StandardMaterial3D.new()
	shard_mat.albedo_color = color.lightened(0.18)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_mat.emission_enabled = true
	shard_mat.emission = color
	shard_mat.emission_energy_multiplier = 1.6 if transformed else 1.1
	burst_tween.tween_property(shard_mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	for i: int in range(shard_count):
		var ang: float = TAU * float(i) / float(shard_count) + 0.35
		var dist: float = (0.58 if transformed else 0.40) * TILE_SIZE
		var lift: float = (0.34 if transformed else 0.22) * TILE_SIZE
		var sz: float = 0.085 if transformed else 0.065
		var shard: MeshInstance3D = _make_box_instance(
			"ImpactShard_%d" % i,
			shard_mat,
			Vector3.ZERO,
			Vector3(sz, sz, sz),
			false
		)
		burst_root.add_child(shard)
		var dest: Vector3 = Vector3(cos(ang) * dist, lift, sin(ang) * dist)
		burst_tween.tween_property(shard, "position", dest, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		burst_tween.tween_property(shard, "scale", Vector3(0.01, 0.01, 0.01), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	burst_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(burst_root):
			burst_root.queue_free()
	)


func screen_to_tile(screen_pos: Vector2) -> Vector2i:
	_ensure_scene_rig()
	if _board_width <= 0 or _board_height <= 0:
		return INVALID_TILE

	var cam3d: Camera3D = _camera.get_camera()
	if cam3d == null or not cam3d.is_inside_tree() or cam3d.get_viewport() == null:
		return INVALID_TILE

	var ray_origin: Vector3 = cam3d.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = cam3d.project_ray_normal(screen_pos)
	if ray_dir.length_squared() < 0.000001:
		return INVALID_TILE

	# Broad-phase interval clip against the full board volume.
	var board_w: float = float(_board_width) * TILE_SIZE
	var board_h: float = float(_board_height) * TILE_SIZE
	var slab_max_y: float = _max_top_y + 0.15
	var board_min: Vector3 = Vector3(0.0, 0.0, 0.0)
	var board_max: Vector3 = Vector3(board_w, slab_max_y, board_h)
	var board_interval: Vector2 = _ray_intersect_aabb_interval(ray_origin, ray_dir, board_min, board_max)
	if board_interval.x < 0.0:
		return _camera.screen_to_tile(screen_pos, _average_top_y)

	# Compute tight ray-footprint segment [t_enter, t_exit] through the board's vertical slab.
	var t_enter: float = board_interval.x
	var t_exit: float = board_interval.y
	if absf(ray_dir.y) > 0.0001:
		var t_y0: float = (0.0 - ray_origin.y) / ray_dir.y
		var t_y1: float = (slab_max_y - ray_origin.y) / ray_dir.y
		var slab_enter: float = maxf(0.0, minf(t_y0, t_y1))
		var slab_exit: float = maxf(0.0, maxf(t_y0, t_y1))
		t_enter = maxf(t_enter, slab_enter)
		t_exit = minf(t_exit, slab_exit)
		if t_enter > t_exit:
			return _camera.screen_to_tile(screen_pos, _average_top_y)

	var p_enter: Vector3 = ray_origin + ray_dir * t_enter
	var p_exit: Vector3 = ray_origin + ray_dir * t_exit
	var inv_tile: float = 1.0 / TILE_SIZE
	var min_x: int = clampi(floori(minf(p_enter.x, p_exit.x) * inv_tile) - 1, 0, _board_width - 1)
	var max_x: int = clampi(floori(maxf(p_enter.x, p_exit.x) * inv_tile) + 1, 0, _board_width - 1)
	var min_y: int = clampi(floori(minf(p_enter.z, p_exit.z) * inv_tile) - 1, 0, _board_height - 1)
	var max_y: int = clampi(floori(maxf(p_enter.z, p_exit.z) * inv_tile) + 1, 0, _board_height - 1)

	# Narrow-phase exact elevated tile picking (closest hit along camera ray inside window).
	var best_t: float = INF
	var best_tile: Vector2i = INVALID_TILE

	for y: int in range(min_y, max_y + 1):
		var z0: float = float(y) * TILE_SIZE
		var z1: float = z0 + TILE_SIZE
		for x: int in range(min_x, max_x + 1):
			var tile: Vector2i = Vector2i(x, y)
			var top_y: float = float(_tile_top_y.get(tile, _average_top_y))
			var x0: float = float(x) * TILE_SIZE
			var x1: float = x0 + TILE_SIZE

			var hit_t: float = _ray_intersect_aabb(
				ray_origin,
				ray_dir,
				Vector3(x0, 0.0, z0),
				Vector3(x1, top_y, z1)
			)
			if hit_t >= 0.0 and hit_t < best_t:
				best_t = hit_t
				best_tile = tile

	if best_tile != INVALID_TILE:
		return best_tile

	return _camera.screen_to_tile(screen_pos, _average_top_y)


func tile_to_screen_pos(tile: Vector2i, height: float = 0.0) -> Vector2:
	_ensure_scene_rig()
	var cam3d: Camera3D = _camera.get_camera()
	if cam3d == null or not cam3d.is_inside_tree() or cam3d.get_viewport() == null:
		return Vector2.ZERO
	var world_pos: Vector3 = get_tile_surface_world_pos(tile) + Vector3.UP * height
	return cam3d.unproject_position(world_pos)


# ==============================================================================
# Internal Scene Rig, Lighting, Plinth & Overlays
# ==============================================================================

func _ensure_scene_rig() -> void:
	if _initialized:
		return
	_initialized = true

	_setup_shared_resources()
	_setup_lighting_and_environment()

	_camera = TacticalCamera.new()
	_camera.name = "TacticalCamera"
	_camera.tile_origin_offset = Vector2(0.5, 0.5)
	add_child(_camera)

	_plinth_root = Node3D.new()
	_plinth_root.name = "PlinthRoot"
	add_child(_plinth_root)

	_tiles_root = Node3D.new()
	_tiles_root.name = "TilesRoot"
	add_child(_tiles_root)

	_overlays_root = Node3D.new()
	_overlays_root.name = "OverlaysRoot"
	add_child(_overlays_root)

	_danger_overlay_root = Node3D.new()
	_danger_overlay_root.name = "DangerZoneOverlay"
	_danger_overlay_root.visible = false
	_overlays_root.add_child(_danger_overlay_root)

	_move_overlay_root = Node3D.new()
	_move_overlay_root.name = "MoveOverlay"
	_overlays_root.add_child(_move_overlay_root)

	_attack_overlay_root = Node3D.new()
	_attack_overlay_root.name = "AttackOverlay"
	_overlays_root.add_child(_attack_overlay_root)

	_assist_overlay_root = Node3D.new()
	_assist_overlay_root.name = "AssistOverlay"
	_overlays_root.add_child(_assist_overlay_root)

	_terrain_target_overlay_root = Node3D.new()
	_terrain_target_overlay_root.name = "TerrainTargetOverlay"
	_overlays_root.add_child(_terrain_target_overlay_root)

	_wave_overlay_root = Node3D.new()
	_wave_overlay_root.name = "WaveOverlay"
	_overlays_root.add_child(_wave_overlay_root)

	_path_preview_root = Node3D.new()
	_path_preview_root.name = "PathPreviewOverlay"
	_overlays_root.add_child(_path_preview_root)

	_fog_root = Node3D.new()
	_fog_root.name = "FogOverlay"
	_fog_root.visible = false
	_overlays_root.add_child(_fog_root)

	_seize_marker_root = Node3D.new()
	_seize_marker_root.name = "SeizeObjectiveMarker"
	_overlays_root.add_child(_seize_marker_root)

	if _camera != null and _camera.has_signal("yaw_quarter_changed"):
		if not _camera.yaw_quarter_changed.is_connected(_on_camera_yaw_changed):
			_camera.yaw_quarter_changed.connect(_on_camera_yaw_changed)

	_build_cursor_rig()

	_units_root = Node3D.new()
	_units_root.name = "UnitsRoot"
	add_child(_units_root)

	_effects_root = Node3D.new()
	_effects_root.name = "EffectsRoot"
	add_child(_effects_root)

	_weather_root = Node3D.new()
	_weather_root.name = "BiomeWeather"
	add_child(_weather_root)


func _setup_shared_resources() -> void:
	_overlay_plane_mesh = PlaneMesh.new()
	_overlay_plane_mesh.size = Vector2(TILE_SIZE * 0.90, TILE_SIZE * 0.90)

	_unit_box_mesh = BoxMesh.new()
	_unit_box_mesh.size = Vector3.ONE

	# Flat tactical route markers: low-profile discs, chevrons, destination ring/arrow.
	_path_disc_mesh = CylinderMesh.new()
	_path_disc_mesh.top_radius = 1.0
	_path_disc_mesh.bottom_radius = 1.0
	_path_disc_mesh.height = 1.0
	_path_disc_mesh.radial_segments = 12
	_path_disc_mesh.rings = 1
	_path_chevron_mesh = _build_path_chevron_mesh()
	_path_ring_mesh = _build_path_ring_mesh(0.215, 0.150, 20)
	_path_arrow_mesh = _build_path_arrow_mesh()

	var border_tex: ImageTexture = _create_overlay_tile_texture()
	_danger_overlay_mat = _create_overlay_material(COLOR_DANGER_OVERLAY, border_tex, 2, 0.65)
	_move_overlay_mat = _create_overlay_material(COLOR_MOVE_OVERLAY, border_tex, 3, 0.85)
	_attack_overlay_mat = _create_overlay_material(COLOR_ATTACK_OVERLAY, border_tex, 4, 0.90)
	_assist_overlay_mat = _create_overlay_material(COLOR_OVERLAY_ASSIST, border_tex, 4, 0.88)
	_terrain_target_overlay_mat = _create_overlay_material(COLOR_TERRAIN_TARGET_OVERLAY, border_tex, 4, 0.95)

	_wave_overlay_mat = _create_overlay_material(COLOR_WAVE_OVERLAY, border_tex, 2, 0.90)

	_path_gold_mat = _create_path_material(COLOR_PATH_GOLD, COLOR_PATH_GOLD, 1.35)
	_path_alt_mat = _create_path_material(COLOR_PATH_ALT, COLOR_PATH_ALT, 1.45)
	_path_core_mat = _create_path_material(COLOR_PATH_CREAM, Color(1.0, 0.93, 0.55, 1.0), 1.80)

	var fog_unrevealed: Color = Color(0.035, 0.045, 0.095, FOG_UNREVEALED_ALPHA)
	var fog_explored: Color = Color(0.070, 0.085, 0.160, FOG_EXPLORED_ALPHA)
	_fog_unrevealed_mat = _create_fog_material(fog_unrevealed, 1)
	_fog_explored_mat = _create_fog_material(fog_explored, 1)


func _create_fog_material(color: Color, render_prio: int) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	mat.render_priority = render_prio
	return mat


func _setup_lighting_and_environment() -> void:
	_lighting_root = Node3D.new()
	_lighting_root.name = "DioramaLighting"
	add_child(_lighting_root)

	# 1. Warm golden-daylight primary key light with crisp, softly feathered shadows.
	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "SunKeyLight"
	_sun_light.light_color = Color(1.0, 0.94, 0.82, 1.0)
	_sun_light.light_energy = 0.95
	_sun_light.light_specular = 0.85
	_sun_light.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	_sun_light.shadow_enabled = true
	_sun_light.shadow_bias = 0.03
	_sun_light.shadow_normal_bias = 0.70
	_sun_light.shadow_blur = 1.35
	_sun_light.shadow_opacity = 0.88
	_sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun_light.directional_shadow_max_distance = 60.0
	_lighting_root.add_child(_sun_light)

	# 2. Cool fill light (no shadows) so cliff walls and props keep crisp cool-vs-warm depth.
	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "CoolFillLight"
	_fill_light.light_color = Color(0.62, 0.80, 1.0, 1.0)
	_fill_light.light_energy = 0.24
	_fill_light.light_specular = 0.35
	_fill_light.rotation_degrees = Vector3(-28.0, 146.0, 0.0)
	_fill_light.shadow_enabled = false
	_lighting_root.add_child(_fill_light)

	# 3. Subtle warm rim/back light to lift silhouettes of trees, cliffs, and units.
	_rim_light = DirectionalLight3D.new()
	_rim_light.name = "WarmRimLight"
	_rim_light.light_color = Color(1.0, 0.84, 0.64, 1.0)
	_rim_light.light_energy = 0.16
	_rim_light.light_specular = 0.55
	_rim_light.rotation_degrees = Vector3(-22.0, 118.0, 0.0)
	_rim_light.shadow_enabled = false
	_lighting_root.add_child(_rim_light)

	# 4. Deeper blue zenith / warm horizon ProceduralSky + contrasty ambient.
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.42, 0.74, 1.0)
	sky_mat.sky_horizon_color = Color(0.62, 0.66, 0.66, 1.0)
	sky_mat.sky_curve = 0.18
	sky_mat.ground_bottom_color = Color(0.06, 0.08, 0.12, 1.0)
	sky_mat.ground_horizon_color = Color(0.18, 0.21, 0.28, 1.0)
	sky_mat.sun_angle_max = 30.0
	sky_mat.sun_curve = 0.12
	_sky_mat = sky_mat

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_color = Color(0.84, 0.89, 0.98, 1.0)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.74
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.06
	env.fog_sky_affect = 0.0

	_world_env = WorldEnvironment.new()
	_world_env.name = "DioramaWorldEnvironment"
	_world_env.environment = env
	_lighting_root.add_child(_world_env)


func _build_diorama_plinth(width: int, height: int) -> void:
	var board_w: float = float(width) * TILE_SIZE
	var board_h: float = float(height) * TILE_SIZE
	var cx: float = board_w * 0.5
	var cz: float = board_h * 0.5

	var stone_dark: StandardMaterial3D = StandardMaterial3D.new()
	stone_dark.albedo_color = Color(0.12, 0.14, 0.19, 1.0)
	stone_dark.roughness = 0.88
	stone_dark.metallic = 0.08

	var stone_mid: StandardMaterial3D = StandardMaterial3D.new()
	stone_mid.albedo_color = Color(0.20, 0.23, 0.29, 1.0)
	stone_mid.roughness = 0.82
	stone_mid.metallic = 0.10

	var stone_trim: StandardMaterial3D = StandardMaterial3D.new()
	stone_trim.albedo_color = Color(0.31, 0.34, 0.41, 1.0)
	stone_trim.roughness = 0.68
	stone_trim.metallic = 0.18

	var bronze_mat: StandardMaterial3D = StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.76, 0.59, 0.28, 1.0)
	bronze_mat.roughness = 0.32
	bronze_mat.metallic = 0.72

	# Upper stone plinth slab directly beneath all tile columns.
	var upper_h: float = 0.32
	var upper_slab: MeshInstance3D = _make_box_instance(
		"PlinthUpperSlab",
		stone_mid,
		Vector3(cx, -upper_h * 0.5 + 0.01, cz),
		Vector3(board_w + 0.34, upper_h, board_h + 0.34),
		true
	)
	_plinth_root.add_child(upper_slab)

	# Stepped lower pedestal base for architectural tabletop weight.
	var lower_h: float = 0.22
	var lower_slab: MeshInstance3D = _make_box_instance(
		"PlinthLowerSlab",
		stone_dark,
		Vector3(cx, -upper_h - lower_h * 0.5 + 0.01, cz),
		Vector3(board_w + 0.62, lower_h, board_h + 0.62),
		true
	)
	_plinth_root.add_child(lower_slab)

	# Carved bevel band sandwiched between the stepped slabs adds a richer trim line.
	_plinth_root.add_child(_make_box_instance(
		"PlinthTrimBand",
		stone_trim,
		Vector3(cx, -upper_h + 0.01, cz),
		Vector3(board_w + 0.50, 0.055, board_h + 0.50),
		true
	))

	# 4 sculpted perimeter curb rails hugging the outer board edges (visible from all 4 rotations).
	var rail_t: float = 0.14
	var rail_h: float = 0.18
	var rail_y: float = 0.04
	var half_rail_t: float = rail_t * 0.5

	_plinth_root.add_child(_make_box_instance(
		"CurbNorth", stone_trim,
		Vector3(cx, rail_y, -half_rail_t),
		Vector3(board_w + rail_t * 2.0, rail_h, rail_t), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbSouth", stone_trim,
		Vector3(cx, rail_y, board_h + half_rail_t),
		Vector3(board_w + rail_t * 2.0, rail_h, rail_t), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbWest", stone_trim,
		Vector3(-half_rail_t, rail_y, cz),
		Vector3(rail_t, rail_h, board_h), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbEast", stone_trim,
		Vector3(board_w + half_rail_t, rail_y, cz),
		Vector3(rail_t, rail_h, board_h), true
	))

	# 4 corner bronze-capped diorama plinth studs.
	var corner_coords: Array[Vector2] = [
		Vector2(-half_rail_t, -half_rail_t),
		Vector2(board_w + half_rail_t, -half_rail_t),
		Vector2(-half_rail_t, board_h + half_rail_t),
		Vector2(board_w + half_rail_t, board_h + half_rail_t),
	]
	for i: int in range(corner_coords.size()):
		var cc: Vector2 = corner_coords[i]
		_plinth_root.add_child(_make_box_instance(
			"PlinthCornerCap_%d" % i,
			bronze_mat,
			Vector3(cc.x, rail_y + rail_h * 0.5 + 0.015, cc.y),
			Vector3(rail_t * 1.25, 0.03, rail_t * 1.25),
			true
		))

	# Slim bronze inlay strips along each curb top for a refined tabletop frame.
	var inlay_h: float = 0.016
	var inlay_y: float = rail_y + rail_h * 0.5 + inlay_h * 0.5
	_plinth_root.add_child(_make_box_instance(
		"CurbInlayNorth", bronze_mat,
		Vector3(cx, inlay_y, -half_rail_t),
		Vector3(board_w + rail_t * 1.05, inlay_h, rail_t * 0.26), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbInlaySouth", bronze_mat,
		Vector3(cx, inlay_y, board_h + half_rail_t),
		Vector3(board_w + rail_t * 1.05, inlay_h, rail_t * 0.26), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbInlayWest", bronze_mat,
		Vector3(-half_rail_t, inlay_y, cz),
		Vector3(rail_t * 0.26, inlay_h, board_h - rail_t * 0.9), true
	))
	_plinth_root.add_child(_make_box_instance(
		"CurbInlayEast", bronze_mat,
		Vector3(board_w + half_rail_t, inlay_y, cz),
		Vector3(rail_t * 0.26, inlay_h, board_h - rail_t * 0.9), true
	))


func _build_cursor_rig() -> void:
	_cursor_root = Node3D.new()
	_cursor_root.name = "TileCursor"
	_cursor_root.visible = false
	_overlays_root.add_child(_cursor_root)

	_cursor_frame = Node3D.new()
	_cursor_frame.name = "CursorFrame"
	_cursor_root.add_child(_cursor_frame)

	_cursor_mat = StandardMaterial3D.new()
	_cursor_mat.albedo_color = COLOR_CURSOR_GOLD
	_cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cursor_mat.emission_enabled = true
	_cursor_mat.emission = COLOR_CURSOR_GOLD
	_cursor_mat.emission_energy_multiplier = 1.65
	_cursor_mat.render_priority = 7

	# Crisp inset rim line flush with the tile top replaces the old hazy glow plane.
	var rim_mat: StandardMaterial3D = StandardMaterial3D.new()
	rim_mat.albedo_color = COLOR_CURSOR_RIM
	rim_mat.albedo_texture = _create_cursor_rim_texture()
	rim_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim_mat.emission_enabled = true
	rim_mat.emission = COLOR_CURSOR_GOLD
	rim_mat.emission_energy_multiplier = 0.85
	rim_mat.render_priority = 6

	var inner_rim: MeshInstance3D = MeshInstance3D.new()
	inner_rim.name = "CursorInnerRim"
	inner_rim.mesh = _overlay_plane_mesh
	inner_rim.material_override = rim_mat
	inner_rim.position = Vector3(0.0, 0.002, 0.0)
	inner_rim.scale = Vector3(1.03, 1.0, 1.03)
	inner_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cursor_frame.add_child(inner_rim)

	# 4 flush gold corner L-brackets hugging the tile top perimeter.
	var half_span: float = TILE_SIZE * 0.456
	var arm_len: float = TILE_SIZE * 0.215
	var arm_thick: float = TILE_SIZE * 0.042
	var arm_height: float = 0.012

	var signs: Array[Vector2] = [
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
	]
	for i: int in range(signs.size()):
		var sx: float = signs[i].x
		var sz: float = signs[i].y
		var x_arm_cx: float = sx * (half_span - arm_len * 0.5)
		var x_arm_cz: float = sz * (half_span - arm_thick * 0.5)
		var z_arm_cx: float = sx * (half_span - arm_thick * 0.5)
		var z_arm_cz: float = sz * (half_span - arm_len * 0.5)

		_cursor_frame.add_child(_make_box_instance(
			"CornerX_%d" % i,
			_cursor_mat,
			Vector3(x_arm_cx, arm_height * 0.5, x_arm_cz),
			Vector3(arm_len, arm_height, arm_thick),
			false
		))
		_cursor_frame.add_child(_make_box_instance(
			"CornerZ_%d" % i,
			_cursor_mat,
			Vector3(z_arm_cx, arm_height * 0.5, z_arm_cz),
			Vector3(arm_thick, arm_height, arm_len),
			false
		))


func _animate_cursor() -> void:
	if _cursor_frame == null or not _has_valid_cursor or not _cursor_root.visible:
		return
	# Tiny centered bob (<= 0.005) + gentle pulse: anchored, never floaty.
	var bob: float = sin(_anim_time * CURSOR_BOB_SPEED) * CURSOR_BOB_AMPLITUDE
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * CURSOR_PULSE_SPEED)
	var scale_xz: float = 0.997 + pulse * 0.014
	_cursor_frame.position.y = bob
	_cursor_frame.scale = Vector3(scale_xz, 1.0, scale_xz)
	if _cursor_mat != null:
		_cursor_mat.emission_energy_multiplier = 1.50 + pulse * 0.45


func _animate_overlay_pulses() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 3.0)
	if _move_overlay_mat != null:
		_move_overlay_mat.emission_energy_multiplier = 0.72 + pulse * 0.28
	if _attack_overlay_mat != null:
		_attack_overlay_mat.emission_energy_multiplier = 0.78 + pulse * 0.32
	if _assist_overlay_mat != null:
		_assist_overlay_mat.emission_energy_multiplier = 0.78 + pulse * 0.30
	if _terrain_target_overlay_mat != null:
		_terrain_target_overlay_mat.emission_energy_multiplier = 0.80 + pulse * 0.36
	if _danger_overlay_mat != null:
		_danger_overlay_mat.emission_energy_multiplier = 0.55 + pulse * 0.25
	if _wave_overlay_mat != null:
		_wave_overlay_mat.emission_energy_multiplier = 0.70 + pulse * 0.45


func _register_water_material_from_tile(tile_node: Node3D) -> void:
	if tile_node == null:
		return
	var water_mesh: MeshInstance3D = tile_node.get_node_or_null("WaterSurface") as MeshInstance3D
	if water_mesh == null:
		water_mesh = tile_node.get_node_or_null("ChannelWater") as MeshInstance3D
	if water_mesh == null:
		return
	var mat: StandardMaterial3D = water_mesh.material_override as StandardMaterial3D
	if mat == null or _water_materials.has(mat):
		return
	mat.emission_enabled = true
	mat.emission = WATER_GLINT_COLOR
	mat.emission_energy_multiplier = 0.08
	_water_materials.append(mat)


func _animate_water_shimmer() -> void:
	var count: int = _water_materials.size()
	if count == 0:
		return
	var drift_x: float = sin(_anim_time * WATER_DRIFT_SPEED_X) * 0.035
	var drift_y: float = fposmod(_anim_time * WATER_DRIFT_SPEED_Y, 1.0)
	for i: int in range(count):
		var mat: StandardMaterial3D = _water_materials[i]
		if mat == null:
			continue
		var phase: float = float(i) * 0.85
		var wave: float = 0.5 + 0.5 * sin(_anim_time * WATER_SHIMMER_SPEED + phase)
		mat.emission_energy_multiplier = 0.06 + wave * 0.09
		mat.roughness = 0.09 + (1.0 - wave) * 0.06
		mat.uv1_offset = Vector3(drift_x, drift_y, 0.0)


# ==============================================================================
# Biome Atmosphere, Weather Particles, Ambient Flicker & Mood
# ==============================================================================

func _determine_biome(state: BattleState) -> String:
	if state == null:
		return "plains"

	var hint: String = String(state.map_id).to_lower()
	if state.registry != null and state.map_id != "":
		var map_def: MapDef = state.registry.get_map_def(state.map_id)
		if map_def != null:
			hint += " " + String(map_def.name).to_lower()
			var backdrop: String = _read_object_string_property(map_def, "backdrop_id")
			if backdrop != "":
				hint += " " + backdrop.to_lower()

	var hinted_biome: String = _biome_from_hint(hint)
	if hinted_biome != "":
		return hinted_biome

	var terrain_biome: String = _biome_from_terrain(state)
	return terrain_biome if terrain_biome != "" else "plains"


static func _read_object_string_property(obj: Object, prop_name: String) -> String:
	if obj == null:
		return ""
	for p: Dictionary in obj.get_property_list():
		if String(p.get("name", "")) == prop_name:
			var v: Variant = obj.get(prop_name)
			if v != null:
				return String(v)
			return ""
	return ""


static func _biome_from_hint(hint: String) -> String:
	if hint == "":
		return ""
	if (
		hint.contains("ember")
		or hint.contains("volcan")
		or hint.contains("forge")
		or hint.contains("inferno")
		or hint.contains("flame")
		or hint.contains("burn")
		or hint.contains("lava")
		or hint.contains("ash")
	):
		return "ember"
	if (
		hint.contains("frost")
		or hint.contains("snow")
		or hint.contains("ice")
		or hint.contains("winter")
		or hint.contains("glacier")
		or hint.contains("frozen")
		or hint.contains("tundra")
	):
		return "frost"
	if (
		hint.contains("desert")
		or hint.contains("sand")
		or hint.contains("dune")
		or hint.contains("canyon")
		or hint.contains("dust")
		or hint.contains("arid")
		or hint.contains("oasis")
	):
		return "desert"
	if (
		hint.contains("highland")
		or hint.contains("mountain")
		or hint.contains("alpine")
		or hint.contains("peak")
		or hint.contains("ridge")
		or hint.contains("crag")
		or hint.contains("fortress")
	):
		return "highland"
	if (
		hint.contains("dusk")
		or hint.contains("marsh")
		or hint.contains("night")
		or hint.contains("shadow")
		or hint.contains("twilight")
		or hint.contains("swamp")
		or hint.contains("moon")
	):
		return "dusk"
	if (
		hint.contains("citadel")
		or hint.contains("castle")
		or hint.contains("keep")
		or hint.contains("bastion")
		or hint.contains("border")
		or hint.contains("fort")
	):
		return "citadel"
	if (
		hint.contains("plains")
		or hint.contains("meadow")
		or hint.contains("field")
		or hint.contains("green")
		or hint.contains("valley")
		or hint.contains("skirmish")
	):
		return "plains"
	return ""


static func _biome_from_terrain(state: BattleState) -> String:
	if state == null or state.grid == null:
		return ""
	var snow_ice: int = 0
	var desert: int = 0
	var ember: int = 0
	var highland: int = 0
	var citadel: int = 0
	var total: int = 0
	for y: int in range(state.grid.height):
		for x: int in range(state.grid.width):
			var tid: String = state.grid.get_terrain_id(Vector2i(x, y))
			total += 1
			match tid:
				"snow", "ice":
					snow_ice += 1
				"desert":
					desert += 1
				"burning_forest", "scorched_earth":
					ember += 1
				"mountain":
					highland += 1
				"fort", "cracked_wall", "barricade":
					citadel += 1
				_:
					pass
	if total <= 0:
		return ""
	var threshold: int = maxi(1, int(float(total) * 0.18))
	var best_biome: String = ""
	var best_count: int = 0
	if snow_ice >= threshold and snow_ice > best_count:
		best_biome = "frost"
		best_count = snow_ice
	if desert >= threshold and desert > best_count:
		best_biome = "desert"
		best_count = desert
	if ember >= threshold and ember > best_count:
		best_biome = "ember"
		best_count = ember
	if highland >= threshold and highland > best_count:
		best_biome = "highland"
		best_count = highland
	if citadel >= threshold and citadel > best_count:
		best_biome = "citadel"
		best_count = citadel
	if best_biome == "":
		return "plains"
	return best_biome


func _get_biome_mood(biome: String) -> Dictionary:
	match biome:
		"ember":
			return {
				"sun_color": Color(1.0, 0.80, 0.62, 1.0),
				"sun_energy": 0.92,
				"fill_color": Color(0.45, 0.50, 0.62, 1.0),
				"fill_energy": 0.24,
				"rim_color": Color(1.0, 0.58, 0.32, 1.0),
				"rim_energy": 0.20,
				"sky_top": Color(0.14, 0.08, 0.11, 1.0),
				"sky_horizon": Color(0.52, 0.26, 0.16, 1.0),
				"ground_bottom": Color(0.06, 0.04, 0.05, 1.0),
				"ground_horizon": Color(0.18, 0.10, 0.09, 1.0),
				"ambient_color": Color(0.92, 0.66, 0.52, 1.0),
				"ambient_energy": 0.28,
				"fog_enabled": true,
				"fog_color": Color(0.28, 0.16, 0.13, 1.0),
				"fog_density": 0.005,
				"exposure": 0.72,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.05,
				"adjust_saturation": 1.06,
			}
		"frost":
			return {
				"sun_color": Color(0.82, 0.90, 1.0, 1.0),
				"sun_energy": 0.78,
				"fill_color": Color(0.56, 0.78, 1.0, 1.0),
				"fill_energy": 0.22,
				"rim_color": Color(0.72, 0.86, 1.0, 1.0),
				"rim_energy": 0.14,
				"sky_top": Color(0.16, 0.30, 0.52, 1.0),
				"sky_horizon": Color(0.46, 0.58, 0.72, 1.0),
				"ground_bottom": Color(0.06, 0.09, 0.14, 1.0),
				"ground_horizon": Color(0.14, 0.21, 0.30, 1.0),
				"ambient_color": Color(0.66, 0.82, 1.0, 1.0),
				"ambient_energy": 0.24,
				"fog_enabled": true,
				"fog_color": Color(0.32, 0.44, 0.58, 1.0),
				"fog_density": 0.005,
				"exposure": 0.67,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.08,
			}
		"desert":
			return {
				"sun_color": Color(1.0, 0.82, 0.54, 1.0),
				"sun_energy": 0.95,
				"fill_color": Color(1.0, 0.78, 0.54, 1.0),
				"fill_energy": 0.22,
				"rim_color": Color(1.0, 0.78, 0.48, 1.0),
				"rim_energy": 0.16,
				"sky_top": Color(0.20, 0.46, 0.78, 1.0),
				"sky_horizon": Color(0.72, 0.58, 0.38, 1.0),
				"ground_bottom": Color(0.10, 0.08, 0.06, 1.0),
				"ground_horizon": Color(0.24, 0.18, 0.12, 1.0),
				"ambient_color": Color(1.0, 0.86, 0.64, 1.0),
				"ambient_energy": 0.28,
				"fog_enabled": true,
				"fog_color": Color(0.48, 0.36, 0.22, 1.0),
				"fog_density": 0.004,
				"exposure": 0.72,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.08,
			}
		"highland":
			return {
				"sun_color": Color(0.96, 0.91, 0.83, 1.0),
				"sun_energy": 0.90,
				"fill_color": Color(0.58, 0.76, 0.98, 1.0),
				"fill_energy": 0.24,
				"rim_color": Color(0.95, 0.88, 0.78, 1.0),
				"rim_energy": 0.16,
				"sky_top": Color(0.23, 0.41, 0.64, 1.0),
				"sky_horizon": Color(0.52, 0.58, 0.62, 1.0),
				"ground_bottom": Color(0.07, 0.09, 0.12, 1.0),
				"ground_horizon": Color(0.18, 0.22, 0.26, 1.0),
				"ambient_color": Color(0.78, 0.86, 0.92, 1.0),
				"ambient_energy": 0.28,
				"fog_enabled": true,
				"fog_color": Color(0.38, 0.46, 0.52, 1.0),
				"fog_density": 0.006,
				"exposure": 0.72,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.06,
			}
		"citadel":
			return {
				"sun_color": Color(1.0, 0.92, 0.78, 1.0),
				"sun_energy": 0.94,
				"fill_color": Color(0.68, 0.78, 1.0, 1.0),
				"fill_energy": 0.24,
				"rim_color": Color(1.0, 0.86, 0.62, 1.0),
				"rim_energy": 0.16,
				"sky_top": Color(0.22, 0.40, 0.70, 1.0),
				"sky_horizon": Color(0.62, 0.58, 0.52, 1.0),
				"ground_bottom": Color(0.07, 0.08, 0.12, 1.0),
				"ground_horizon": Color(0.20, 0.21, 0.26, 1.0),
				"ambient_color": Color(0.88, 0.90, 0.96, 1.0),
				"ambient_energy": 0.28,
				"fog_enabled": false,
				"fog_color": Color(0.30, 0.32, 0.38, 1.0),
				"fog_density": 0.0,
				"exposure": 0.74,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.06,
			}
		"dusk":
			return {
				"sun_color": Color(0.70, 0.78, 0.96, 1.0),
				"sun_energy": 0.76,
				"fill_color": Color(0.62, 0.68, 0.90, 1.0),
				"fill_energy": 0.42,
				"rim_color": Color(0.68, 0.76, 1.0, 1.0),
				"rim_energy": 0.18,
				"sky_top": Color(0.05, 0.08, 0.16, 1.0),
				"sky_horizon": Color(0.14, 0.18, 0.30, 1.0),
				"ground_bottom": Color(0.03, 0.04, 0.07, 1.0),
				"ground_horizon": Color(0.09, 0.11, 0.18, 1.0),
				"ambient_color": Color(0.66, 0.70, 0.88, 1.0),
				"ambient_energy": 0.50,
				"fog_enabled": true,
				"fog_color": Color(0.10, 0.13, 0.22, 1.0),
				"fog_density": 0.006,
				"exposure": 0.70,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.06,
			}
		_:
			return {
				"sun_color": Color(1.0, 0.94, 0.82, 1.0),
				"sun_energy": 0.95,
				"fill_color": Color(0.62, 0.80, 1.0, 1.0),
				"fill_energy": 0.24,
				"rim_color": Color(1.0, 0.84, 0.64, 1.0),
				"rim_energy": 0.16,
				"sky_top": Color(0.20, 0.42, 0.74, 1.0),
				"sky_horizon": Color(0.62, 0.66, 0.66, 1.0),
				"ground_bottom": Color(0.06, 0.08, 0.12, 1.0),
				"ground_horizon": Color(0.18, 0.21, 0.28, 1.0),
				"ambient_color": Color(0.84, 0.89, 0.98, 1.0),
				"ambient_energy": 0.30,
				"fog_enabled": false,
				"fog_color": Color(0.30, 0.34, 0.40, 1.0),
				"fog_density": 0.0,
				"exposure": 0.74,
				"adjust_brightness": 1.0,
				"adjust_contrast": 1.04,
				"adjust_saturation": 1.06,
			}


func _apply_biome_mood(biome: String) -> void:
	var mood: Dictionary = _get_biome_mood(biome)
	if _sun_light != null:
		var sun_col: Color = mood["sun_color"]
		_sun_light.light_color = sun_col
		_sun_light.light_energy = float(mood["sun_energy"])
	if _fill_light != null:
		var fill_col: Color = mood["fill_color"]
		_fill_light.light_color = fill_col
		_fill_light.light_energy = float(mood["fill_energy"])
	if _rim_light != null:
		var rim_col: Color = mood.get("rim_color", Color(1.0, 0.84, 0.64, 1.0))
		_rim_light.light_color = rim_col
		_rim_light.light_energy = float(mood.get("rim_energy", 0.26))
	if _sky_mat != null:
		var sky_top: Color = mood["sky_top"]
		var sky_horizon: Color = mood["sky_horizon"]
		var ground_bottom: Color = mood["ground_bottom"]
		var ground_horizon: Color = mood["ground_horizon"]
		_sky_mat.sky_top_color = sky_top
		_sky_mat.sky_horizon_color = sky_horizon
		_sky_mat.ground_bottom_color = ground_bottom
		_sky_mat.ground_horizon_color = ground_horizon
	if _world_env != null and _world_env.environment != null:
		var env: Environment = _world_env.environment
		var ambient_col: Color = mood["ambient_color"]
		var fog_col: Color = mood["fog_color"]
		env.ambient_light_color = ambient_col
		env.ambient_light_energy = float(mood["ambient_energy"])
		env.fog_enabled = bool(mood["fog_enabled"])
		env.fog_light_color = fog_col
		env.fog_density = float(mood["fog_density"])
		env.fog_sky_affect = 0.0
		env.tonemap_exposure = float(mood["exposure"])
		env.adjustment_enabled = true
		env.adjustment_brightness = float(mood.get("adjust_brightness", 1.0))
		env.adjustment_contrast = float(mood.get("adjust_contrast", 1.08))
		env.adjustment_saturation = float(mood.get("adjust_saturation", 1.12))


func _clear_weather() -> void:
	_clear_children(_weather_root)
	_weather_particles.clear()
	_weather_material = null
	_weather_quad_mesh = null
	_weather_biome = ""


static func _get_weather_dot_texture() -> ImageTexture:
	if _weather_dot_texture != null:
		return _weather_dot_texture
	var size: int = WEATHER_DOT_TEXTURE_SIZE
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var dx: float = ((float(x) + 0.5) / float(size)) * 2.0 - 1.0
			var dy: float = ((float(y) + 0.5) / float(size)) * 2.0 - 1.0
			var dist: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var alpha: float = clampf(dist * dist * 1.35, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_weather_dot_texture = ImageTexture.create_from_image(img)
	return _weather_dot_texture


func _make_weather_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.albedo_texture = _get_weather_dot_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.render_priority = 2
	return mat


func _create_weather_particles(cfg: Dictionary) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.name = String(cfg.get("name", "WeatherParticles"))
	p.amount = int(cfg.get("amount", 48))
	var life: float = maxf(0.2, float(cfg.get("lifetime", 5.0)))
	p.lifetime = life
	p.preprocess = minf(life * 0.8, float(cfg.get("preprocess", 2.0)))
	p.local_coords = false
	var extents: Vector3 = cfg.get("extents", WEATHER_BOX_EXTENTS)
	var dir: Vector3 = cfg.get("direction", Vector3.DOWN)
	var gravity: Vector3 = cfg.get("gravity", Vector3.ZERO)
	var offset: Vector3 = cfg.get("offset", Vector3.ZERO)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = dir
	p.spread = float(cfg.get("spread", 20.0))
	p.gravity = gravity
	p.initial_velocity_min = float(cfg.get("velocity_min", 0.2))
	p.initial_velocity_max = float(cfg.get("velocity_max", 0.5))
	p.scale_amount_min = float(cfg.get("scale_min", 0.03))
	p.scale_amount_max = float(cfg.get("scale_max", 0.06))
	var spin: float = float(cfg.get("spin", 0.0))
	p.angular_velocity_min = -spin
	p.angular_velocity_max = spin
	p.position = offset

	var base_col: Color = cfg.get("color", Color.WHITE)
	var peak_alpha: float = clampf(float(cfg.get("alpha", 0.85)), 0.0, 1.0)
	p.color = Color(base_col.r, base_col.g, base_col.b, 1.0)
	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.14, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(base_col.r, base_col.g, base_col.b, 0.0),
		Color(base_col.r, base_col.g, base_col.b, peak_alpha),
		Color(base_col.r, base_col.g, base_col.b, peak_alpha),
		Color(base_col.r, base_col.g, base_col.b, 0.0),
	])
	p.color_ramp = grad
	p.mesh = _weather_quad_mesh
	p.material_override = _weather_material
	p.visibility_aabb = AABB(Vector3(-18.0, -10.0, -18.0), Vector3(36.0, 20.0, 36.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _add_weather_layer(cfg: Dictionary) -> void:
	if _weather_root == null:
		return
	var particles: CPUParticles3D = _create_weather_particles(cfg)
	_weather_root.add_child(particles)
	_weather_particles.append(particles)


func _build_biome_weather(biome: String) -> void:
	_clear_weather()
	if _weather_root == null:
		return
	_weather_biome = biome
	_weather_material = _make_weather_material()
	_weather_quad_mesh = QuadMesh.new()
	_weather_quad_mesh.size = Vector2.ONE

	match biome:
		"ember":
			_add_weather_layer({
				"name": "DriftingEmbers",
				"amount": 64,
				"lifetime": 4.6,
				"color": Color(1.0, 0.55, 0.16, 1.0),
				"alpha": 0.92,
				"direction": Vector3(0.18, 1.0, 0.08),
				"spread": 38.0,
				"gravity": Vector3(0.10, 0.26, 0.03),
				"velocity_min": 0.25,
				"velocity_max": 0.78,
				"scale_min": 0.022,
				"scale_max": 0.052,
				"extents": Vector3(10.5, 1.9, 10.5),
				"offset": Vector3(0.0, -0.5, 0.0),
				"spin": 1.8,
			})
			_add_weather_layer({
				"name": "WarmHazeMotes",
				"amount": 28,
				"lifetime": 7.0,
				"preprocess": 3.0,
				"color": Color(1.0, 0.42, 0.14, 1.0),
				"alpha": 0.12,
				"direction": Vector3(0.32, 0.16, 0.14),
				"spread": 82.0,
				"gravity": Vector3(0.03, 0.04, 0.0),
				"velocity_min": 0.08,
				"velocity_max": 0.22,
				"scale_min": 0.16,
				"scale_max": 0.34,
				"extents": Vector3(11.0, 2.0, 11.0),
				"spin": 0.4,
			})
		"frost":
			_add_weather_layer({
				"name": "Snowflakes",
				"amount": 96,
				"lifetime": 6.0,
				"preprocess": 2.4,
				"color": Color(0.92, 0.97, 1.0, 1.0),
				"alpha": 0.90,
				"direction": Vector3(0.16, -1.0, 0.06),
				"spread": 14.0,
				"gravity": Vector3(0.04, -0.28, 0.01),
				"velocity_min": 0.42,
				"velocity_max": 0.95,
				"scale_min": 0.022,
				"scale_max": 0.046,
				"spin": 1.2,
			})
			_add_weather_layer({
				"name": "FrostGlints",
				"amount": 20,
				"lifetime": 4.5,
				"color": Color(0.78, 0.92, 1.0, 1.0),
				"alpha": 0.50,
				"direction": Vector3(0.4, 0.08, 0.15),
				"spread": 90.0,
				"gravity": Vector3(0.02, -0.01, 0.0),
				"velocity_min": 0.08,
				"velocity_max": 0.2,
				"scale_min": 0.014,
				"scale_max": 0.03,
				"extents": Vector3(10.0, 1.8, 10.0),
				"offset": Vector3(0.0, -0.4, 0.0),
				"spin": 1.5,
			})
		"desert":
			_add_weather_layer({
				"name": "DustMotes",
				"amount": 72,
				"lifetime": 5.2,
				"preprocess": 2.0,
				"color": Color(0.94, 0.80, 0.54, 1.0),
				"alpha": 0.62,
				"direction": Vector3(1.0, -0.04, 0.22),
				"spread": 24.0,
				"gravity": Vector3(0.04, -0.015, 0.01),
				"velocity_min": 0.28,
				"velocity_max": 0.78,
				"scale_min": 0.016,
				"scale_max": 0.038,
				"extents": Vector3(10.5, 2.0, 10.5),
				"offset": Vector3(0.0, -0.2, 0.0),
				"spin": 0.6,
			})
		"highland":
			_add_weather_layer({
				"name": "AlpineLeaves",
				"amount": 44,
				"lifetime": 5.8,
				"preprocess": 2.2,
				"color": Color(0.72, 0.64, 0.32, 1.0),
				"alpha": 0.78,
				"direction": Vector3(0.75, -0.22, 0.28),
				"spread": 32.0,
				"gravity": Vector3(0.07, -0.10, 0.02),
				"velocity_min": 0.35,
				"velocity_max": 0.85,
				"scale_min": 0.028,
				"scale_max": 0.062,
				"offset": Vector3(0.0, 0.2, 0.0),
				"spin": 2.2,
			})
			_add_weather_layer({
				"name": "HighlandMist",
				"amount": 26,
				"lifetime": 7.5,
				"preprocess": 3.0,
				"color": Color(0.78, 0.88, 0.92, 1.0),
				"alpha": 0.13,
				"direction": Vector3(0.4, 0.05, 0.2),
				"spread": 85.0,
				"gravity": Vector3(0.015, 0.01, 0.0),
				"velocity_min": 0.06,
				"velocity_max": 0.18,
				"scale_min": 0.18,
				"scale_max": 0.38,
				"extents": Vector3(11.0, 1.8, 11.0),
				"offset": Vector3(0.0, -0.6, 0.0),
				"spin": 0.2,
			})
		"dusk":
			_add_weather_layer({
				"name": "DuskFireflies",
				"amount": 36,
				"lifetime": 5.0,
				"color": Color(0.74, 0.86, 1.0, 1.0),
				"alpha": 0.62,
				"direction": Vector3(0.18, 0.22, 0.12),
				"spread": 78.0,
				"gravity": Vector3(0.015, 0.025, 0.0),
				"velocity_min": 0.06,
				"velocity_max": 0.24,
				"scale_min": 0.016,
				"scale_max": 0.038,
				"extents": Vector3(10.0, 1.8, 10.0),
				"offset": Vector3(0.0, -0.5, 0.0),
				"spin": 1.1,
			})
			_add_weather_layer({
				"name": "DuskMist",
				"amount": 20,
				"lifetime": 7.5,
				"preprocess": 3.0,
				"color": Color(0.45, 0.54, 0.72, 1.0),
				"alpha": 0.10,
				"direction": Vector3(0.34, 0.05, 0.18),
				"spread": 85.0,
				"gravity": Vector3(0.015, 0.01, 0.0),
				"velocity_min": 0.05,
				"velocity_max": 0.16,
				"scale_min": 0.20,
				"scale_max": 0.42,
				"extents": Vector3(11.0, 1.8, 11.0),
				"offset": Vector3(0.0, -0.6, 0.0),
				"spin": 0.2,
			})
		"citadel":
			_add_weather_layer({
				"name": "CitadelFireflies",
				"amount": 44,
				"lifetime": 4.8,
				"color": Color(1.0, 0.90, 0.48, 1.0),
				"alpha": 0.88,
				"direction": Vector3(0.2, 0.25, 0.1),
				"spread": 78.0,
				"gravity": Vector3(0.015, 0.03, 0.0),
				"velocity_min": 0.08,
				"velocity_max": 0.3,
				"scale_min": 0.018,
				"scale_max": 0.042,
				"extents": Vector3(10.0, 1.8, 10.0),
				"offset": Vector3(0.0, -0.5, 0.0),
				"spin": 1.2,
			})
			_add_weather_layer({
				"name": "CitadelPollen",
				"amount": 22,
				"lifetime": 6.0,
				"color": Color(1.0, 0.95, 0.72, 1.0),
				"alpha": 0.42,
				"direction": Vector3(0.32, 0.12, 0.22),
				"spread": 70.0,
				"gravity": Vector3(0.02, 0.01, 0.0),
				"velocity_min": 0.1,
				"velocity_max": 0.26,
				"scale_min": 0.012,
				"scale_max": 0.026,
				"spin": 0.5,
			})
		_:
			_add_weather_layer({
				"name": "SoftPollen",
				"amount": 56,
				"lifetime": 5.4,
				"preprocess": 2.0,
				"color": Color(1.0, 0.94, 0.66, 1.0),
				"alpha": 0.60,
				"direction": Vector3(0.35, 0.18, 0.15),
				"spread": 68.0,
				"gravity": Vector3(0.025, 0.015, 0.0),
				"velocity_min": 0.1,
				"velocity_max": 0.32,
				"scale_min": 0.014,
				"scale_max": 0.032,
				"extents": Vector3(10.5, 2.0, 10.5),
				"offset": Vector3(0.0, -0.3, 0.0),
				"spin": 0.8,
			})


func _position_weather_root() -> void:
	if _weather_root == null:
		return
	var focus_pos: Vector3 = Vector3(
		float(_board_width) * 0.5 * TILE_SIZE,
		_average_top_y + WEATHER_FOCUS_HEIGHT,
		float(_board_height) * 0.5 * TILE_SIZE
	)
	if _camera != null:
		var cam_focus: Vector3 = _camera.get_target_focus()
		focus_pos.x = cam_focus.x
		focus_pos.z = cam_focus.z
	_weather_root.position = focus_pos


func _animate_weather_follow() -> void:
	if _weather_root == null or _weather_particles.is_empty():
		return
	_position_weather_root()


func _collect_flicker_from_node(node: Node) -> void:
	if node == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
		if mat != null and AMBIENT_FLICKER_NAMES.has(mat.resource_name):
			if not _flicker_materials.has(mat):
				var idx: int = _flicker_materials.size()
				_flicker_materials[mat] = {
					"base": mat.emission_energy_multiplier,
					"speed": 6.4 + float(idx % 5) * 1.31,
					"phase": float(idx) * 1.73,
				}
	for child: Node in node.get_children():
		_collect_flicker_from_node(child)


func _clear_ambient_flicker() -> void:
	for key: Variant in _flicker_materials.keys():
		var mat: StandardMaterial3D = key as StandardMaterial3D
		var entry: Variant = _flicker_materials[key]
		if mat != null and entry is Dictionary:
			mat.emission_energy_multiplier = float((entry as Dictionary).get("base", 1.0))
	_flicker_materials.clear()


func _animate_ambient_flicker() -> void:
	if _flicker_materials.is_empty():
		return
	for key: Variant in _flicker_materials:
		var mat: StandardMaterial3D = key as StandardMaterial3D
		var entry_dict: Dictionary = _flicker_materials[key] as Dictionary
		if mat == null:
			continue
		var base_energy: float = float(entry_dict.get("base", 1.0))
		var speed: float = float(entry_dict.get("speed", 6.4))
		var phase: float = float(entry_dict.get("phase", 0.0))
		var flicker: float = 0.84 + 0.16 * sin(_anim_time * speed + phase) + 0.05 * sin(_anim_time * speed * 2.3 + phase * 1.7)
		mat.emission_energy_multiplier = maxf(0.0, base_energy * flicker)


func _disable_fog_and_restore_units() -> void:
	_fog_enabled = false
	_fog_visible_tiles.clear()
	_fog_explored_tiles.clear()
	_fog_visible_lookup.clear()
	_fog_explored_lookup.clear()
	_clear_children(_fog_root)
	if _fog_root != null:
		_fog_root.visible = false
	_restore_all_units_from_fog()
	_apply_fog_to_tile_props()
	_refresh_fog_dependent_overlays()


func _reset_fog_state() -> void:
	_fog_enabled = false
	_fog_visible_tiles.clear()
	_fog_explored_tiles.clear()
	_fog_visible_lookup.clear()
	_fog_explored_lookup.clear()
	_clear_children(_fog_root)
	if _fog_root != null:
		_fog_root.visible = false
	_apply_fog_to_tile_props()


func _apply_fog_to_unit_views() -> void:
	for uid_key: Variant in _unit_views.keys():
		var uv: UnitView = _unit_views[uid_key] as UnitView
		if uv == null or not is_instance_valid(uv):
			continue
		var hidden: bool = false
		if _fog_enabled and uv.is_hostile_to_player():
			hidden = not _fog_visible_lookup.has(uv.get_tile_pos())
		uv.set_fog_hidden(hidden)


func _restore_all_units_from_fog() -> void:
	for uid_key: Variant in _unit_views.keys():
		var uv: UnitView = _unit_views[uid_key] as UnitView
		if uv == null or not is_instance_valid(uv):
			continue
		uv.set_fog_hidden(false)


func _apply_fog_to_tile_props() -> void:
	for tile_key: Variant in _tile_nodes.keys():
		var tile: Vector2i = tile_key as Vector2i
		var tile_node: Node3D = _tile_nodes[tile_key] as Node3D
		if tile_node == null or not is_instance_valid(tile_node):
			continue
		var props_raw: Node = tile_node.get_node_or_null(TerrainProps.PROPS_NODE_NAME)
		var props_node: Node3D = props_raw as Node3D
		if props_node == null:
			continue
		var hide_props: bool = (
			_fog_enabled
			and not _fog_visible_lookup.has(tile)
			and not _fog_explored_lookup.has(tile)
		)
		props_node.visible = not hide_props


func _refresh_fog_dependent_overlays() -> void:
	if not _cached_move_overlay.is_empty():
		var move_copy: Array[Vector2i] = _copy_tile_array(_cached_move_overlay)
		_cached_move_overlay.clear()
		set_move_overlay(move_copy)
	if not _cached_attack_overlay.is_empty():
		var attack_copy: Array[Vector2i] = _copy_tile_array(_cached_attack_overlay)
		_cached_attack_overlay.clear()
		set_attack_overlay(attack_copy)
	if not _assist_requested_tiles.is_empty():
		var assist_copy: Array[Vector2i] = _copy_tile_array(_assist_requested_tiles)
		set_assist_overlay(assist_copy)
	if not _cached_terrain_target_overlay.is_empty():
		var terrain_copy: Array[Vector2i] = _copy_tile_array(_cached_terrain_target_overlay)
		_cached_terrain_target_overlay.clear()
		set_terrain_target_overlay(terrain_copy)
	if _danger_zone_visible and not _danger_zone_tiles.is_empty():
		var danger_copy: Array[Vector2i] = _copy_tile_array(_danger_zone_tiles)
		_danger_zone_visible = false
		set_danger_zone_overlay(danger_copy, true)
	if not _wave_tiles.is_empty():
		var wave_copy: Array[Vector2i] = _copy_tile_array(_wave_tiles)
		_wave_tiles.clear()
		set_wave_overlay(wave_copy)


func _append_fog_quad(st: SurfaceTool, center_x: float, top_y: float, center_z: float) -> void:
	var x0: float = center_x - FOG_QUAD_HALF_EXTENT
	var x1: float = center_x + FOG_QUAD_HALF_EXTENT
	var z0: float = center_z - FOG_QUAD_HALF_EXTENT
	var z1: float = center_z + FOG_QUAD_HALF_EXTENT
	var y: float = top_y + FOG_Y_OFFSET
	var p0: Vector3 = Vector3(x0, y, z0)
	var p1: Vector3 = Vector3(x1, y, z0)
	var p2: Vector3 = Vector3(x1, y, z1)
	var p3: Vector3 = Vector3(x0, y, z1)
	var up: Vector3 = Vector3.UP
	st.set_normal(up)
	st.add_vertex(p0)
	st.set_normal(up)
	st.add_vertex(p2)
	st.set_normal(up)
	st.add_vertex(p1)
	st.set_normal(up)
	st.add_vertex(p0)
	st.set_normal(up)
	st.add_vertex(p3)
	st.set_normal(up)
	st.add_vertex(p2)


func _build_fog_mesh_instance(
	node_name: String,
	st: SurfaceTool,
	mat: StandardMaterial3D
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = st.commit()
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


func _rebuild_fog_overlay() -> void:
	if _fog_root == null:
		return
	_clear_children(_fog_root)
	_apply_fog_to_tile_props()
	if not _fog_enabled or _board_width <= 0 or _board_height <= 0:
		_fog_root.visible = false
		return

	var unrevealed_st: SurfaceTool = SurfaceTool.new()
	unrevealed_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var explored_st: SurfaceTool = SurfaceTool.new()
	explored_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unrevealed_count: int = 0
	var explored_count: int = 0

	for y: int in range(_board_height):
		for x: int in range(_board_width):
			var tile: Vector2i = Vector2i(x, y)
			if _fog_visible_lookup.has(tile):
				continue
			var surface: Vector3 = get_tile_surface_world_pos(tile)
			if _fog_explored_lookup.has(tile):
				_append_fog_quad(explored_st, surface.x, surface.y, surface.z)
				explored_count += 1
			else:
				_append_fog_quad(unrevealed_st, surface.x, surface.y, surface.z)
				unrevealed_count += 1

	if unrevealed_count > 0:
		_fog_root.add_child(_build_fog_mesh_instance("FogUnrevealedMesh", unrevealed_st, _fog_unrevealed_mat))
	if explored_count > 0:
		_fog_root.add_child(_build_fog_mesh_instance("FogExploredMesh", explored_st, _fog_explored_mat))
	_fog_root.visible = (unrevealed_count + explored_count) > 0


func _copy_tile_array(src: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for tile: Vector2i in src:
		out.append(tile)
	return out


func _normalize_overlay_tiles(tiles: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	for tile: Vector2i in tiles:
		if seen.has(tile) or not _is_tile_in_bounds(tile):
			continue
		if (
			_fog_enabled
			and not _fog_visible_lookup.has(tile)
			and not _fog_explored_lookup.has(tile)
		):
			continue
		seen[tile] = true
		out.append(tile)
	return out


func _apply_cached_tile_overlay(
	cached_tiles: Array[Vector2i],
	root: Node3D,
	tiles: Array[Vector2i],
	mat: StandardMaterial3D,
	y_offset: float,
	prefix: String
) -> void:
	if tiles == cached_tiles:
		return
	cached_tiles.clear()
	for tile: Vector2i in tiles:
		cached_tiles.append(tile)
	_rebuild_tile_overlay(root, tiles, mat, y_offset, prefix)


func _refresh_overlays_for_rebuilt_tile(tile_pos: Vector2i) -> void:
	if _cached_move_overlay.has(tile_pos):
		var move_copy: Array[Vector2i] = _copy_tile_array(_cached_move_overlay)
		_cached_move_overlay.clear()
		set_move_overlay(move_copy)
	if _cached_attack_overlay.has(tile_pos):
		var attack_copy: Array[Vector2i] = _copy_tile_array(_cached_attack_overlay)
		_cached_attack_overlay.clear()
		set_attack_overlay(attack_copy)
	if _assist_overlay_tiles.has(tile_pos) or _assist_requested_tiles.has(tile_pos):
		var assist_copy: Array[Vector2i] = _copy_tile_array(_assist_requested_tiles)
		_assist_overlay_tiles.clear()
		set_assist_overlay(assist_copy)
	if _cached_terrain_target_overlay.has(tile_pos):
		var terrain_copy: Array[Vector2i] = _copy_tile_array(_cached_terrain_target_overlay)
		_cached_terrain_target_overlay.clear()
		set_terrain_target_overlay(terrain_copy)
	if _danger_zone_visible and _danger_zone_tiles.has(tile_pos):
		var danger_copy: Array[Vector2i] = _copy_tile_array(_danger_zone_tiles)
		_danger_zone_visible = false
		set_danger_zone_overlay(danger_copy, true)
	if _wave_tiles.has(tile_pos):
		var wave_copy: Array[Vector2i] = _copy_tile_array(_wave_tiles)
		_wave_tiles.clear()
		set_wave_overlay(wave_copy)
	if _cached_path_preview.has(tile_pos):
		var path_copy: Array[Vector2i] = _copy_tile_array(_cached_path_preview)
		_cached_path_preview.clear()
		set_move_path_preview(path_copy)


func _rebuild_tile_overlay(
	root: Node3D,
	tiles: Array[Vector2i],
	mat: StandardMaterial3D,
	y_offset: float,
	prefix: String
) -> void:
	_clear_children(root)
	if tiles.is_empty():
		return

	var seen: Dictionary = {}
	for tile: Vector2i in tiles:
		if seen.has(tile) or not _is_tile_in_bounds(tile):
			continue
		if (
			_fog_enabled
			and not _fog_visible_lookup.has(tile)
			and not _fog_explored_lookup.has(tile)
		):
			continue
		seen[tile] = true

		var surface: Vector3 = get_tile_surface_world_pos(tile)
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.name = "%s_%d_%d" % [prefix, tile.x, tile.y]
		inst.mesh = _overlay_plane_mesh
		inst.material_override = mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.position = Vector3(surface.x, surface.y + y_offset, surface.z)
		root.add_child(inst)


func _add_path_segment(tile_a: Vector2i, tile_b: Vector2i, seg_idx: int) -> void:
	var sa: Vector3 = get_tile_surface_world_pos(tile_a)
	var sb: Vector3 = get_tile_surface_world_pos(tile_b)
	var dx: float = sb.x - sa.x
	var dz: float = sb.z - sa.z
	var flat_len: float = sqrt(dx * dx + dz * dz)
	if flat_len < 0.001:
		return
	var dir_x: float = dx / flat_len
	var dir_z: float = dz / flat_len
	var yaw: float = atan2(dir_x, dir_z)
	var ribbon_w: float = 0.086
	var ribbon_h: float = 0.005
	var chevron_mat: StandardMaterial3D = _path_gold_mat if (seg_idx % 2) == 0 else _path_alt_mat
	var step_diff: float = absf(sb.y - sa.y)

	if step_diff <= 0.03:
		# Level ground: one continuous low ribbon flush with both tile tops.
		var mid: Vector3 = (sa + sb) * 0.5
		var length: float = maxf(0.12, flat_len * 0.62)
		var bar: MeshInstance3D = _make_box_instance(
			"PathRibbon_%d" % seg_idx,
			_path_gold_mat,
			Vector3(mid.x, mid.y + PATH_RIBBON_OFFSET, mid.z),
			Vector3(ribbon_w, ribbon_h, length),
			false
		)
		bar.rotation.y = yaw
		bar.set_meta("path_tile", tile_a)
		bar.set_meta("surface_y", mid.y)
		_path_preview_root.add_child(bar)
		_add_path_chevron_flat(mid.x, mid.y, mid.z, yaw, seg_idx, -1, chevron_mat, tile_a)
		return

	# Elevation cliff: split into two grounded ribbons on each tile top so nothing
	# ever floats high above the lower tile across the step.
	var half_len: float = 0.29
	var a_offset: float = 0.20
	var b_offset: float = 0.20
	var bar_a: MeshInstance3D = _make_box_instance(
		"PathRibbon_%d_a" % seg_idx,
		_path_gold_mat,
		Vector3(sa.x + dir_x * a_offset, sa.y + PATH_RIBBON_OFFSET, sa.z + dir_z * a_offset),
		Vector3(ribbon_w, ribbon_h, half_len),
		false
	)
	bar_a.rotation.y = yaw
	bar_a.set_meta("path_tile", tile_a)
	bar_a.set_meta("surface_y", sa.y)
	_path_preview_root.add_child(bar_a)
	_add_path_chevron_flat(
		sa.x + dir_x * a_offset, sa.y, sa.z + dir_z * a_offset,
		yaw, seg_idx, 0, chevron_mat, tile_a
	)

	var bar_b: MeshInstance3D = _make_box_instance(
		"PathRibbon_%d_b" % seg_idx,
		_path_gold_mat,
		Vector3(sb.x - dir_x * b_offset, sb.y + PATH_RIBBON_OFFSET, sb.z - dir_z * b_offset),
		Vector3(ribbon_w, ribbon_h, half_len),
		false
	)
	bar_b.rotation.y = yaw
	bar_b.set_meta("path_tile", tile_b)
	bar_b.set_meta("surface_y", sb.y)
	_path_preview_root.add_child(bar_b)
	_add_path_chevron_flat(
		sb.x - dir_x * b_offset, sb.y, sb.z - dir_z * b_offset,
		yaw, seg_idx, 1, chevron_mat, tile_b
	)


func _add_path_chevron_flat(
	x: float,
	surface_y: float,
	z: float,
	yaw: float,
	seg_idx: int,
	sub_idx: int,
	mat: StandardMaterial3D,
	tile: Vector2i
) -> void:
	var suffix: String = ""
	if sub_idx == 0:
		suffix = "_a"
	elif sub_idx == 1:
		suffix = "_b"
	var chevron: MeshInstance3D = MeshInstance3D.new()
	chevron.name = "PathChevron_%d%s" % [seg_idx, suffix]
	chevron.mesh = _path_chevron_mesh
	chevron.material_override = mat
	chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chevron.position = Vector3(x, surface_y + PATH_ACCENT_OFFSET, z)
	chevron.rotation.y = yaw
	chevron.set_meta("path_tile", tile)
	chevron.set_meta("surface_y", surface_y)
	_path_preview_root.add_child(chevron)


func _add_path_destination_marker(end_pt: Vector3, surface_y: float, tile: Vector2i, yaw: float) -> void:
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "PathDestRing"
	ring.mesh = _path_ring_mesh
	ring.material_override = _path_core_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(end_pt.x, surface_y + PATH_Y_OFFSET, end_pt.z)
	ring.set_meta("path_tile", tile)
	ring.set_meta("surface_y", surface_y)
	_path_preview_root.add_child(ring)

	var chevron: MeshInstance3D = MeshInstance3D.new()
	chevron.name = "PathEndChevron"
	chevron.mesh = _path_arrow_mesh
	chevron.material_override = _path_alt_mat
	chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chevron.position = Vector3(end_pt.x, surface_y + PATH_Y_OFFSET + 0.0012, end_pt.z)
	chevron.rotation.y = yaw
	chevron.set_meta("path_tile", tile)
	chevron.set_meta("surface_y", surface_y)
	_path_preview_root.add_child(chevron)


func _apply_unit_highlights() -> void:
	for uid_key: Variant in _unit_views.keys():
		var uid: String = String(uid_key)
		var uv: UnitView = _unit_views[uid_key] as UnitView
		if is_instance_valid(uv):
			uv.set_selected(uid == _selected_unit_id and _selected_unit_id != "")
			uv.set_hovered(uid == _hovered_unit_id and _hovered_unit_id != "")


func _is_tile_in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.x < _board_width and tile.y >= 0 and tile.y < _board_height


func _make_box_instance(
	node_name: String,
	mat: Material,
	pos: Vector3,
	box_scale: Vector3,
	cast_shadows: bool
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = _unit_box_mesh
	inst.material_override = mat
	inst.position = pos
	inst.scale = box_scale
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return inst


func _create_overlay_material(
	base_color: Color,
	tex: Texture2D,
	render_prio: int,
	emission_energy: float
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = base_color
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	mat.emission_enabled = true
	mat.emission = Color(base_color.r, base_color.g, base_color.b, 1.0)
	mat.emission_energy_multiplier = emission_energy
	mat.render_priority = render_prio
	return mat


func _create_path_material(albedo: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.render_priority = 5
	return mat


static func _create_overlay_tile_texture() -> ImageTexture:
	# 64x64 crisp tactical overlay tile: bright outer border, inner line, corner
	# brackets, and a subtle diagonal hatch over a low-alpha wash so terrain reads.
	var size: int = 64
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var cx: int = mini(x, size - 1 - x)
			var cy: int = mini(y, size - 1 - y)
			var edge_dist: int = mini(cx, cy)
			# Gentle edge-weighted wash keeps center transparent enough for textures.
			var border_weight: float = clampf(1.0 - float(edge_dist) / 10.0, 0.0, 1.0)
			var alpha: float = 0.22 + border_weight * 0.12
			# Subtle diagonal hatch lines.
			if ((x + y) % 8) == 0:
				alpha = maxf(alpha, 0.40)
			# Crisp double border.
			if edge_dist == 0:
				alpha = 1.0
			elif edge_dist == 1:
				alpha = 0.96
			elif edge_dist == 2:
				alpha = 0.64
			elif edge_dist == 3:
				alpha = 0.42
			elif edge_dist == 5:
				alpha = maxf(alpha, 0.52)
			# Bold corner L-brackets (arms 13px, 5px thick).
			if (cx <= 5 and cy <= 13) or (cy <= 5 and cx <= 13):
				alpha = 0.98 if (cx <= 4 or cy <= 4 or edge_dist <= 1) else 0.88
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func _create_cursor_rim_texture() -> ImageTexture:
	# 64x64 crisp inset rim with heavier corner ticks and near-transparent interior.
	var size: int = 64
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y: int in range(size):
		for x: int in range(size):
			var cx: int = mini(x, size - 1 - x)
			var cy: int = mini(y, size - 1 - y)
			var edge_dist: int = mini(cx, cy)
			var alpha: float = 0.0
			if edge_dist >= 6:
				alpha = 0.06
			if edge_dist == 5:
				alpha = 0.55
			elif edge_dist == 4:
				alpha = 0.90
			elif edge_dist == 3:
				alpha = 0.55
			# Corner L ticks reaching inward along both axes.
			if edge_dist <= 5 and ((cx <= 4 and cy <= 15) or (cy <= 4 and cx <= 15)):
				alpha = maxf(alpha, 0.95 if (cx <= 2 or cy <= 2) else 0.82)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func _append_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n: Vector3 = Vector3.UP
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


static func _append_flat_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_append_flat_tri(st, a, b, c)
	_append_flat_tri(st, a, c, d)


func _build_path_chevron_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat V-shaped chevron pointing along +Z, centered near origin.
	var tip: Vector3 = Vector3(0.0, 0.0, 0.115)
	var left_end: Vector3 = Vector3(-0.105, 0.0, -0.055)
	var right_end: Vector3 = Vector3(0.105, 0.0, -0.055)
	var half_t: float = 0.026
	# Left wing quad.
	var l_dir: Vector3 = (tip - left_end).normalized()
	var l_perp: Vector3 = Vector3(-l_dir.z, 0.0, l_dir.x) * half_t
	_append_flat_quad(st, left_end - l_perp, tip - l_perp, tip + l_perp, left_end + l_perp)
	# Right wing quad.
	var r_dir: Vector3 = (tip - right_end).normalized()
	var r_perp: Vector3 = Vector3(-r_dir.z, 0.0, r_dir.x) * half_t
	_append_flat_quad(st, tip - r_perp, right_end - r_perp, right_end + r_perp, tip + r_perp)
	return st.commit()


func _build_path_ring_mesh(outer_r: float, inner_r: float, segments: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segments):
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var o0: Vector3 = Vector3(cos(a0) * outer_r, 0.0, sin(a0) * outer_r)
		var o1: Vector3 = Vector3(cos(a1) * outer_r, 0.0, sin(a1) * outer_r)
		var i0: Vector3 = Vector3(cos(a0) * inner_r, 0.0, sin(a0) * inner_r)
		var i1: Vector3 = Vector3(cos(a1) * inner_r, 0.0, sin(a1) * inner_r)
		_append_flat_quad(st, i0, o0, o1, i1)
	return st.commit()


func _build_path_arrow_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat arrowhead pointing along +Z (unshaded, double-sided in material).
	var tip: Vector3 = Vector3(0.0, 0.0, 0.145)
	var left: Vector3 = Vector3(-0.088, 0.0, -0.030)
	var right: Vector3 = Vector3(0.088, 0.0, -0.030)
	var notch: Vector3 = Vector3(0.0, 0.0, -0.002)
	_append_flat_tri(st, tip, left, notch)
	_append_flat_tri(st, tip, notch, right)
	return st.commit()


static func _clear_children(parent: Node) -> void:
	if parent == null:
		return
	var children: Array[Node] = parent.get_children()
	for child: Node in children:
		parent.remove_child(child)
		child.queue_free()


static func _ray_intersect_aabb_interval(
	ray_origin: Vector3,
	ray_dir: Vector3,
	box_min: Vector3,
	box_max: Vector3
) -> Vector2:
	var t_min: float = -INF
	var t_max: float = INF

	for axis: int in range(3):
		var origin_c: float = ray_origin[axis]
		var dir_c: float = ray_dir[axis]
		var min_c: float = box_min[axis]
		var max_c: float = box_max[axis]

		if absf(dir_c) < 0.000001:
			if origin_c < min_c or origin_c > max_c:
				return Vector2(-1.0, -1.0)
		else:
			var inv_d: float = 1.0 / dir_c
			var t1: float = (min_c - origin_c) * inv_d
			var t2: float = (max_c - origin_c) * inv_d
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return Vector2(-1.0, -1.0)

	if t_max < 0.0:
		return Vector2(-1.0, -1.0)
	return Vector2(maxf(0.0, t_min), t_max)


static func _ray_intersect_aabb(
	ray_origin: Vector3,
	ray_dir: Vector3,
	box_min: Vector3,
	box_max: Vector3
) -> float:
	var t_min: float = -INF
	var t_max: float = INF

	for axis: int in range(3):
		var origin_c: float = ray_origin[axis]
		var dir_c: float = ray_dir[axis]
		var min_c: float = box_min[axis]
		var max_c: float = box_max[axis]

		if absf(dir_c) < 0.000001:
			if origin_c < min_c or origin_c > max_c:
				return -1.0
		else:
			var inv_d: float = 1.0 / dir_c
			var t1: float = (min_c - origin_c) * inv_d
			var t2: float = (max_c - origin_c) * inv_d
			if t1 > t2:
				var tmp: float = t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return -1.0

	if t_max < 0.0:
		return -1.0
	return t_min if t_min >= 0.0 else t_max


func _on_camera_yaw_changed(_quarter: int) -> void:
	var cam3d: Camera3D = _camera.get_camera() if _camera != null else null
	for uid_key: Variant in _unit_views.keys():
		var uv: UnitView = _unit_views[uid_key] as UnitView
		if uv != null and is_instance_valid(uv) and uv.has_method("refresh_facing_for_camera"):
			uv.refresh_facing_for_camera(cam3d)


func _build_seize_objective_marker(state: BattleState) -> void:
	if _seize_marker_root == null:
		return
	_clear_children(_seize_marker_root)
	if state == null or not state.has_method("get_objective_target_tile"):
		return
	var target_tile: Vector2i = state.get_objective_target_tile()
	if not _is_tile_in_bounds(target_tile):
		return
	var surface: Vector3 = get_tile_surface_world_pos(target_tile)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "SeizeRing"
	ring.mesh = _build_path_ring_mesh(0.42, 0.30, 4)
	ring.material_override = _path_gold_mat
	ring.position = Vector3(surface.x, surface.y + 0.022, surface.z)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seize_marker_root.add_child(ring)

	var inner: MeshInstance3D = MeshInstance3D.new()
	inner.name = "SeizeCore"
	inner.mesh = _build_path_ring_mesh(0.18, 0.09, 4)
	inner.material_override = _path_core_mat
	inner.position = Vector3(surface.x, surface.y + 0.026, surface.z)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seize_marker_root.add_child(inner)

	var shrine_scene: PackedScene = _get_seize_shrine_scene()
	if shrine_scene != null:
		var shrine_inst: Node = shrine_scene.instantiate()
		var shrine: Node3D = shrine_inst as Node3D
		if shrine != null:
			shrine.name = "SeizeShrine"
			shrine.position = Vector3(surface.x, surface.y + 0.005, surface.z)
			_enable_board_mesh_shadows(shrine)
			_seize_marker_root.add_child(shrine)
		elif shrine_inst != null:
			shrine_inst.free()


func _get_seize_shrine_scene() -> PackedScene:
	if _seize_shrine_scene != null:
		return _seize_shrine_scene
	if _seize_shrine_probed:
		return null
	_seize_shrine_probed = true
	if not ResourceLoader.exists(SEIZE_SHRINE_GLB_PATH):
		return null
	var res: Resource = ResourceLoader.load(SEIZE_SHRINE_GLB_PATH)
	if res is PackedScene:
		_seize_shrine_scene = res as PackedScene
		return _seize_shrine_scene
	return null


func _enable_board_mesh_shadows(node: Node) -> void:
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node in node.get_children():
		_enable_board_mesh_shadows(child)
