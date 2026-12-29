class_name TerrainProps
extends RefCounted
## Stylized low-poly 3D sculpted terrain block and biome prop builder.
## Produces tactile, elevated 3D tile columns with stratified cliff walls,
## beveled biome top caps, recessed water/bridge channels, and deterministic
## per-coordinate environmental props using shared cached meshes and materials.

const BASE_HEIGHT_OFFSET: float = 0.45
const ELEVATION_SCALE: float = 1.15
const MIN_BASE_HEIGHT: float = 0.14
const CAP_HEIGHT: float = 0.08
const WATER_SURFACE_OFFSET: float = 0.05
const DEFAULT_WATER_ELEVATION: float = -0.25
const PROPS_NODE_NAME: String = "BiomeProps"
const PROP_MODEL_DIR: String = "res://assets/models/props"
## Deterministic per-tile albedo variants per terrain cap (bounds the material cache).
const CAP_VARIANT_COUNT: int = 4
const CAP_RIM_HEIGHT: float = 0.007

var _mesh_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _tex_cache: Dictionary = {}
var _prop_scene_cache: Dictionary = {}


func clear_cache() -> void:
	_mesh_cache.clear()
	_mat_cache.clear()
	_tex_cache.clear()
	_prop_scene_cache.clear()


# ==============================================================================
# Optional Sculpted .glb Prop Loader (with procedural fallback)
# ==============================================================================

func get_prop_glb_path(prop_key: String) -> String:
	return "%s/prop_%s.glb" % [PROP_MODEL_DIR, prop_key.strip_edges().to_lower()]


func has_prop_glb(prop_key: String) -> bool:
	return _load_prop_scene(prop_key) != null


func _load_prop_scene(prop_key: String) -> PackedScene:
	var key: String = prop_key.strip_edges().to_lower()
	if _prop_scene_cache.has(key):
		return _prop_scene_cache[key] as PackedScene
	var path: String = get_prop_glb_path(key)
	# Probe via ResourceLoader.exists first so missing/unimported .glb files never
	# emit load errors; misses are cached as null to avoid repeated disk probes.
	if not ResourceLoader.exists(path):
		_prop_scene_cache[key] = null
		return null
	var res: Resource = ResourceLoader.load(path)
	if res is PackedScene:
		var packed: PackedScene = res as PackedScene
		_prop_scene_cache[key] = packed
		return packed
	_prop_scene_cache[key] = null
	return null


func _try_instantiate_prop_glb(
	prop_key: String,
	node_name: String,
	parent: Node3D,
	local_pos: Vector3,
	rot_y: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE
) -> Node3D:
	var scene: PackedScene = _load_prop_scene(prop_key)
	if scene == null:
		return null
	var inst: Node = scene.instantiate()
	var node: Node3D = inst as Node3D
	if node == null:
		if inst != null:
			inst.free()
		return null
	node.name = node_name
	node.position = local_pos
	node.rotation.y = rot_y
	node.scale = scale_vec
	node.set_meta("prop_glb_key", prop_key.strip_edges().to_lower())
	_enable_prop_mesh_shadows(node)
	if parent != null:
		parent.add_child(node)
	return node


func _enable_prop_mesh_shadows(node: Node) -> void:
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child: Node in node.get_children():
		_enable_prop_mesh_shadows(child)


func get_tile_top_y(terrain_id: String, elevation: float) -> float:
	return compute_tile_top_y(terrain_id, elevation)


static func compute_tile_top_y(terrain_id: String, elevation: float) -> float:
	var base_h: float = _compute_base_height(elevation)
	if terrain_id == "water":
		return base_h + WATER_SURFACE_OFFSET
	return base_h + CAP_HEIGHT


static func _compute_base_height(elevation: float) -> float:
	return maxf(MIN_BASE_HEIGHT, BASE_HEIGHT_OFFSET + elevation * ELEVATION_SCALE)


func build_tile_node(
	tile_pos: Vector2i,
	terrain_def: TerrainDef,
	elevation: float,
	tile_size: float = 1.0,
	include_props: bool = true
) -> Node3D:
	var terrain_id: String = "plains"
	var terrain_color: Color = Color(0.42, 0.56, 0.31, 1.0)
	if terrain_def != null:
		if not terrain_def.id.is_empty():
			terrain_id = terrain_def.id
		terrain_color = terrain_def.get_color()

	var tile_root: Node3D = Node3D.new()
	tile_root.name = "Tile_%d_%d" % [tile_pos.x, tile_pos.y]

	var top_y: float = get_tile_top_y(terrain_id, elevation)
	tile_root.set_meta("tile_pos", tile_pos)
	tile_root.set_meta("terrain_id", terrain_id)
	tile_root.set_meta("elevation", elevation)
	tile_root.set_meta("top_y", top_y)

	match terrain_id:
		"water":
			_build_water_tile(tile_root, tile_pos, terrain_color, elevation, tile_size)
		"bridge":
			_build_bridge_tile(tile_root, tile_pos, terrain_color, elevation, tile_size)
		"snow":
			_build_snow_tile(tile_root, tile_pos, terrain_id, terrain_color, elevation, tile_size)
		"ice":
			_build_ice_tile(tile_root, tile_pos, terrain_id, terrain_color, elevation, tile_size)
		_:
			_build_standard_tile(tile_root, tile_pos, terrain_id, terrain_color, elevation, tile_size)

	if include_props:
		add_biome_props(tile_root, tile_pos, terrain_id, top_y, tile_size)

	return tile_root


func add_biome_props(
	tile_root: Node3D,
	tile_pos: Vector2i,
	terrain_id: String,
	top_y: float,
	tile_size: float = 1.0
) -> void:
	if tile_root == null:
		return

	var existing: Node = tile_root.get_node_or_null(PROPS_NODE_NAME)
	if existing != null:
		if String(existing.get_meta("terrain_id", "")) == terrain_id:
			return
		tile_root.remove_child(existing)
		existing.queue_free()

	var props_root: Node3D = Node3D.new()
	props_root.name = PROPS_NODE_NAME
	props_root.set_meta("terrain_id", terrain_id)

	match terrain_id:
		"forest":
			_add_forest_props(props_root, tile_pos, top_y, tile_size)
		"mountain":
			_add_mountain_props(props_root, tile_pos, top_y, tile_size)
		"fort":
			_add_fort_props(props_root, tile_pos, top_y, tile_size)
		"desert":
			_add_desert_props(props_root, tile_pos, top_y, tile_size)
		"road":
			_add_road_props(props_root, tile_pos, top_y, tile_size)
		"plains":
			_add_plains_props(props_root, tile_pos, top_y, tile_size)
		"water":
			_add_water_props(props_root, tile_pos, top_y, tile_size)
		"bridge":
			_add_bridge_props(props_root, tile_pos, top_y, tile_size)
		"cracked_wall":
			_add_cracked_wall_props(props_root, tile_pos, top_y, tile_size)
		"barricade":
			_add_barricade_props(props_root, tile_pos, top_y, tile_size)
		"rubble":
			_add_rubble_props(props_root, tile_pos, top_y, tile_size)
		"burning_forest":
			_add_burning_forest_props(props_root, tile_pos, top_y, tile_size)
		"scorched_earth":
			_add_scorched_earth_props(props_root, tile_pos, top_y, tile_size)
		"snow":
			_add_snow_props(props_root, tile_pos, top_y, tile_size)
		"ice":
			_add_ice_props(props_root, tile_pos, top_y, tile_size)
		_:
			pass

	if props_root.get_child_count() > 0:
		tile_root.add_child(props_root)
	else:
		props_root.free()


# ==============================================================================
# Core Sculpted Tile Builders
# ==============================================================================

func _build_standard_tile(
	tile_root: Node3D,
	tile_pos: Vector2i,
	terrain_id: String,
	terrain_color: Color,
	elevation: float,
	tile_size: float
) -> void:
	var base_h: float = _compute_base_height(elevation)
	_build_stratified_column(tile_root, terrain_id, terrain_color, base_h, tile_size)

	var cap_mesh: Mesh = _get_beveled_cap_mesh(tile_size)
	var cap_mat: StandardMaterial3D = _get_terrain_cap_material_variant(terrain_id, terrain_color, tile_pos)
	var cap_inst: MeshInstance3D = _make_mesh_instance(
		"TopCap",
		cap_mesh,
		cap_mat,
		Vector3(0.0, base_h, 0.0),
		Vector3.ONE,
		true
	)

	# Deterministically rotate caps in 90-degree increments to break up texture
	# repetition across large fields; road caps use 180-degree flips to preserve axis.
	var quarter_turns: int = _hash_int(tile_pos, 101) % 4
	if terrain_id == "road":
		quarter_turns = (quarter_turns % 2) * 2
	cap_inst.rotation.y = float(quarter_turns) * (PI * 0.5)

	tile_root.add_child(cap_inst)
	_add_cap_rim(tile_root, terrain_id, terrain_color, base_h, tile_size, 0.446, 0.468, CAP_HEIGHT - 0.001)


func _build_stratified_column(
	tile_root: Node3D,
	terrain_id: String,
	terrain_color: Color,
	base_h: float,
	tile_size: float
) -> void:
	var palette: Dictionary = _get_strata_palette(terrain_id, terrain_color)
	var mid_mat: StandardMaterial3D = _get_solid_material("strata_mid_" + terrain_id, palette["mid"] as Color, 0.88, 0.0)
	var dark_mat: StandardMaterial3D = _get_solid_material("strata_dark_" + terrain_id, palette["dark"] as Color, 0.92, 0.0)
	var unit_box: Mesh = _get_unit_box_mesh()

	# Flat / low-elevation tiles use a single lean column block so large maps stay light,
	# grounded by a slightly wider dark plinth foot band so cells don't read monolithic.
	if base_h < 0.52:
		var flat_col: MeshInstance3D = _make_mesh_instance(
			"StrataBase",
			unit_box,
			mid_mat,
			Vector3(0.0, base_h * 0.5, 0.0),
			Vector3(tile_size * 0.99, base_h, tile_size * 0.99),
			true
		)
		tile_root.add_child(flat_col)
		var foot_h: float = minf(0.038, maxf(0.02, base_h * 0.22))
		tile_root.add_child(_make_mesh_instance(
			"PlinthFoot",
			unit_box,
			dark_mat,
			Vector3(0.0, foot_h * 0.5, 0.0),
			Vector3(tile_size * 1.003, foot_h, tile_size * 1.003),
			true
		))
		return

	var lip_mat: StandardMaterial3D = _get_solid_material("strata_lip_" + terrain_id, palette["lip"] as Color, 0.85, 0.0)

	# Upper weathered stratum directly beneath the beveled cap.
	var upper_h: float = clampf(base_h * 0.32, 0.05, 0.17)
	var lower_h: float = maxf(0.04, base_h - upper_h)

	var lower_inst: MeshInstance3D = _make_mesh_instance(
		"StrataLower",
		unit_box,
		dark_mat,
		Vector3(0.0, lower_h * 0.5, 0.0),
		Vector3(tile_size * 0.985, lower_h, tile_size * 0.985),
		true
	)
	tile_root.add_child(lower_inst)

	var upper_inst: MeshInstance3D = _make_mesh_instance(
		"StrataUpper",
		unit_box,
		mid_mat,
		Vector3(0.0, lower_h + upper_h * 0.5, 0.0),
		Vector3(tile_size * 0.992, upper_h, tile_size * 0.992),
		true
	)
	tile_root.add_child(upper_inst)

	# Taller cliffs (forts, plateaus, mountains) gain an extra stepped geological ledge.
	if base_h >= 0.68:
		var shelf_y: float = lower_h * 0.56
		var shelf_h: float = clampf(base_h * 0.09, 0.06, 0.13)
		var shelf_inst: MeshInstance3D = _make_mesh_instance(
			"StrataLedge",
			unit_box,
			lip_mat,
			Vector3(0.0, shelf_y, 0.0),
			Vector3(tile_size * 1.006, shelf_h, tile_size * 1.006),
			true
		)
		tile_root.add_child(shelf_inst)


func _build_snow_tile(
	tile_root: Node3D,
	tile_pos: Vector2i,
	terrain_id: String,
	terrain_color: Color,
	elevation: float,
	tile_size: float
) -> void:
	var base_h: float = _compute_base_height(elevation)
	_build_stratified_column(tile_root, terrain_id, terrain_color, base_h, tile_size)

	# Sculpted soft snow-pillow cap rises exactly to CAP_HEIGHT so unit anchoring
	# and top-y queries match every other walkable terrain tile.
	var cap_mesh: Mesh = _get_snow_pillow_mesh(tile_size)
	var cap_mat: StandardMaterial3D = _get_snow_cap_material_variant(terrain_color, tile_pos)
	var cap_inst: MeshInstance3D = _make_mesh_instance(
		"SnowCap",
		cap_mesh,
		cap_mat,
		Vector3(0.0, base_h, 0.0),
		Vector3.ONE,
		true
	)
	var quarter_turns: int = _hash_int(tile_pos, 1210) % 4
	cap_inst.rotation.y = float(quarter_turns) * (PI * 0.5)
	tile_root.add_child(cap_inst)
	_add_cap_rim(tile_root, terrain_id, terrain_color, base_h, tile_size, 0.452, 0.478, 0.042)


func _build_ice_tile(
	tile_root: Node3D,
	tile_pos: Vector2i,
	terrain_id: String,
	terrain_color: Color,
	elevation: float,
	tile_size: float
) -> void:
	var base_h: float = _compute_base_height(elevation)
	_build_stratified_column(tile_root, terrain_id, terrain_color, base_h, tile_size)

	# Glossy translucent pale-blue ice slab resting flush on the frozen column.
	var cap_mesh: Mesh = _get_beveled_cap_mesh(tile_size)
	var cap_mat: StandardMaterial3D = _get_ice_cap_material_variant(terrain_color, tile_pos)
	var cap_inst: MeshInstance3D = _make_mesh_instance(
		"IceTopCap",
		cap_mesh,
		cap_mat,
		Vector3(0.0, base_h, 0.0),
		Vector3.ONE,
		true
	)
	var quarter_turns: int = _hash_int(tile_pos, 1310) % 4
	cap_inst.rotation.y = float(quarter_turns) * (PI * 0.5)
	tile_root.add_child(cap_inst)
	_add_cap_rim(tile_root, terrain_id, terrain_color, base_h, tile_size, 0.446, 0.468, CAP_HEIGHT - 0.001)

	# Pale frosted sub-slab embedded just under the translucent ice roof for depth.
	var inner_mat: StandardMaterial3D = _get_solid_material(
		"ice_frosted_core",
		Color(0.74, 0.89, 0.97, 1.0),
		0.34,
		0.05
	)
	var core_inst: MeshInstance3D = _make_mesh_instance(
		"IceCoreSlab",
		_get_unit_box_mesh(),
		inner_mat,
		Vector3(0.0, base_h + CAP_HEIGHT * 0.36, 0.0),
		Vector3(tile_size * 0.74, CAP_HEIGHT * 0.62, tile_size * 0.74),
		false
	)
	tile_root.add_child(core_inst)


func _build_water_tile(
	tile_root: Node3D,
	_tile_pos: Vector2i,
	terrain_color: Color,
	elevation: float,
	tile_size: float
) -> void:
	var riverbed_y: float = _compute_base_height(elevation)
	var water_y: float = riverbed_y + WATER_SURFACE_OFFSET
	var unit_box: Mesh = _get_unit_box_mesh()

	# Deep submerged riverbed base column.
	var bed_mat: StandardMaterial3D = _get_solid_material("water_bed_base", Color(0.10, 0.18, 0.25, 1.0), 0.92, 0.0)
	var bed_inst: MeshInstance3D = _make_mesh_instance(
		"RiverbedBase",
		unit_box,
		bed_mat,
		Vector3(0.0, riverbed_y * 0.5, 0.0),
		Vector3(tile_size * 0.995, riverbed_y, tile_size * 0.995),
		false
	)
	tile_root.add_child(bed_inst)

	# Glossy translucent water surface plane spanning the channel cleanly.
	var water_plane: Mesh = _get_plane_mesh(tile_size * 0.995, tile_size * 0.995)
	var water_mat: StandardMaterial3D = _get_water_surface_material(terrain_color)
	var water_inst: MeshInstance3D = _make_mesh_instance(
		"WaterSurface",
		water_plane,
		water_mat,
		Vector3(0.0, water_y, 0.0),
		Vector3.ONE,
		false
	)
	tile_root.add_child(water_inst)


func _build_bridge_tile(
	tile_root: Node3D,
	tile_pos: Vector2i,
	terrain_color: Color,
	elevation: float,
	tile_size: float
) -> void:
	var deck_bottom_y: float = _compute_base_height(elevation)
	var deck_top_y: float = deck_bottom_y + CAP_HEIGHT
	var unit_box: Mesh = _get_unit_box_mesh()

	# Recessed river channel underneath the bridge aligned with standard water height.
	var default_bed_y: float = _compute_base_height(DEFAULT_WATER_ELEVATION)
	var riverbed_y: float = minf(default_bed_y, maxf(0.10, deck_bottom_y - 0.24))
	var water_y: float = riverbed_y + WATER_SURFACE_OFFSET

	var bed_mat: StandardMaterial3D = _get_solid_material("water_bed_base", Color(0.14, 0.21, 0.26, 1.0), 0.95, 0.0)
	tile_root.add_child(_make_mesh_instance(
		"ChannelBed",
		unit_box,
		bed_mat,
		Vector3(0.0, riverbed_y * 0.5, 0.0),
		Vector3(tile_size * 0.99, riverbed_y, tile_size * 0.99),
		true
	))

	var water_plane: Mesh = _get_plane_mesh(tile_size * 0.98, tile_size * 0.98)
	var water_mat: StandardMaterial3D = _get_water_surface_material(Color(0.18, 0.43, 0.65, 1.0))
	tile_root.add_child(_make_mesh_instance(
		"ChannelWater",
		water_plane,
		water_mat,
		Vector3(0.0, water_y, 0.0),
		Vector3.ONE,
		false
	))

	# Dark oak support pilings rising from riverbed to bridge underside.
	var dark_timber: StandardMaterial3D = _get_solid_material("bridge_timber_dark", Color(0.32, 0.21, 0.13, 1.0), 0.88, 0.0)
	var beam_timber: StandardMaterial3D = _get_solid_material("bridge_timber_beam", Color(0.43, 0.29, 0.17, 1.0), 0.85, 0.0)
	var piling_h: float = maxf(0.10, deck_bottom_y - riverbed_y + 0.02)
	var piling_y: float = riverbed_y + piling_h * 0.5
	var piling_offset: float = tile_size * 0.38
	var piling_w: float = tile_size * 0.09

	var corners: Array[Vector2] = [
		Vector2(-piling_offset, -piling_offset),
		Vector2(piling_offset, -piling_offset),
		Vector2(-piling_offset, piling_offset),
		Vector2(piling_offset, piling_offset),
	]
	for i: int in range(corners.size()):
		var c: Vector2 = corners[i]
		tile_root.add_child(_make_mesh_instance(
			"Piling_%d" % i,
			unit_box,
			dark_timber,
			Vector3(c.x, piling_y, c.y),
			Vector3(piling_w, piling_h, piling_w),
			true
		))

	# Longitudinal side stringers + structural crossbeams under deck.
	var stringer_h: float = 0.055
	var stringer_y: float = deck_bottom_y + stringer_h * 0.5
	for side_idx: int in range(2):
		var sx: float = (-1.0 if side_idx == 0 else 1.0) * tile_size * 0.41
		tile_root.add_child(_make_mesh_instance(
			"Stringer_%d" % side_idx,
			unit_box,
			dark_timber,
			Vector3(sx, stringer_y, 0.0),
			Vector3(tile_size * 0.08, stringer_h, tile_size * 0.98),
			true
		))

	for beam_idx: int in range(2):
		var bz: float = (-1.0 if beam_idx == 0 else 1.0) * tile_size * 0.34
		tile_root.add_child(_make_mesh_instance(
			"Crossbeam_%d" % beam_idx,
			unit_box,
			beam_timber,
			Vector3(0.0, deck_bottom_y - 0.015, bz),
			Vector3(tile_size * 0.90, 0.05, tile_size * 0.09),
			true
		))

	# Raised 3D timber deck planks with crisp shadow-catching gaps.
	var plank_count: int = 5
	var plank_h: float = 0.036
	var plank_center_y: float = deck_top_y - plank_h * 0.5
	var plank_depth: float = (tile_size * 0.96) / float(plank_count)
	var plank_w: float = tile_size * 0.92
	var start_z: float = -tile_size * 0.48 + plank_depth * 0.5

	for p: int in range(plank_count):
		var tone_idx: int = _hash_int(tile_pos, 310 + p) % 3
		var plank_mat: StandardMaterial3D = _get_bridge_plank_material(tone_idx, terrain_color)
		var pz: float = start_z + float(p) * plank_depth
		var slight_w: float = plank_w - (0.015 * tile_size if p % 2 == 1 else 0.0)
		tile_root.add_child(_make_mesh_instance(
			"DeckPlank_%d" % p,
			unit_box,
			plank_mat,
			Vector3(0.0, plank_center_y, pz),
			Vector3(slight_w, plank_h, plank_depth * 0.86),
			true
		))

	# 4 corner wooden rail posts + side wooden rails along -X and +X edges.
	var post_h: float = tile_size * 0.23
	var post_w: float = tile_size * 0.075
	var post_x: float = tile_size * 0.435
	var post_z: float = tile_size * 0.40
	var iron_mat: StandardMaterial3D = _get_solid_material("bridge_iron_cap", Color(0.24, 0.25, 0.28, 1.0), 0.45, 0.55)

	var post_positions: Array[Vector2] = [
		Vector2(-post_x, -post_z),
		Vector2(post_x, -post_z),
		Vector2(-post_x, post_z),
		Vector2(post_x, post_z),
	]
	for i: int in range(post_positions.size()):
		var pp: Vector2 = post_positions[i]
		tile_root.add_child(_make_mesh_instance(
			"RailPost_%d" % i,
			unit_box,
			dark_timber,
			Vector3(pp.x, deck_top_y + post_h * 0.5, pp.y),
			Vector3(post_w, post_h, post_w),
			true
		))
		tile_root.add_child(_make_mesh_instance(
			"RailPostCap_%d" % i,
			unit_box,
			iron_mat,
			Vector3(pp.x, deck_top_y + post_h + 0.012, pp.y),
			Vector3(post_w * 1.18, 0.024, post_w * 1.18),
			true
		))

	# Side guardrails connecting corner posts.
	for side_idx: int in range(2):
		var rx: float = (-1.0 if side_idx == 0 else 1.0) * post_x
		tile_root.add_child(_make_mesh_instance(
			"SideRailTop_%d" % side_idx,
			unit_box,
			beam_timber,
			Vector3(rx, deck_top_y + post_h * 0.80, 0.0),
			Vector3(post_w * 0.65, tile_size * 0.042, tile_size * 0.94),
			true
		))
		tile_root.add_child(_make_mesh_instance(
			"SideRailMid_%d" % side_idx,
			unit_box,
			dark_timber,
			Vector3(rx, deck_top_y + post_h * 0.40, 0.0),
			Vector3(post_w * 0.52, tile_size * 0.032, tile_size * 0.88),
			true
		))


# ==============================================================================
# Biome Environmental Prop Builders
# ==============================================================================

func _add_forest_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Place 2-3 stylized low-poly trees around tile perimeter corners, preserving a
	# clean center clearing so unit sprites remain legible on forest tiles.
	var tree_count: int = 2 + (_hash_int(tile_pos, 11) % 2)
	var corner_slots: Array[Vector2] = [
		Vector2(-0.31, -0.31),
		Vector2(0.31, -0.30),
		Vector2(0.30, 0.31),
		Vector2(-0.31, 0.30),
	]
	var start_slot: int = _hash_int(tile_pos, 13) % 4

	for i: int in range(tree_count):
		var slot_idx: int = (start_slot + i * (1 if tree_count == 3 else 2)) % 4
		var base_slot: Vector2 = corner_slots[slot_idx]
		var jx: float = (_hash_float(tile_pos, 20 + i * 7) - 0.5) * 0.10
		var jz: float = (_hash_float(tile_pos, 21 + i * 7) - 0.5) * 0.10
		var pos_xz: Vector2 = (base_slot + Vector2(jx, jz)) * tile_size
		var scale_f: float = (0.82 + _hash_float(tile_pos, 22 + i * 7) * 0.36) * tile_size
		var yaw: float = _hash_float(tile_pos, 23 + i * 7) * TAU
		var is_oak: bool = (_hash_int(tile_pos, 24 + i * 7) % 3) == 0

		if is_oak:
			_spawn_stylized_oak(props_root, i, Vector3(pos_xz.x, top_y, pos_xz.y), scale_f, yaw, tile_pos)
		else:
			_spawn_stylized_pine(props_root, i, Vector3(pos_xz.x, top_y, pos_xz.y), scale_f, yaw, tile_pos)

	# Add 1-2 mossy rocks in an open perimeter corner.
	var rock_slot: Vector2 = corner_slots[(start_slot + 3) % 4] * tile_size
	var rjx: float = (_hash_float(tile_pos, 61) - 0.5) * 0.14 * tile_size
	var rjz: float = (_hash_float(tile_pos, 62) - 0.5) * 0.14 * tile_size
	var rock_mesh: Mesh = _get_lowpoly_boulder_mesh()
	var rock_mat: StandardMaterial3D = _get_solid_material("forest_moss_rock", Color(0.38, 0.44, 0.36, 1.0), 0.90, 0.0)
	var rock_scale: float = (0.07 + _hash_float(tile_pos, 63) * 0.045) * tile_size
	var rock_inst: MeshInstance3D = _make_mesh_instance(
		"MossRock_0",
		rock_mesh,
		rock_mat,
		Vector3(rock_slot.x + rjx, top_y + rock_scale * 0.35, rock_slot.y + rjz),
		Vector3(rock_scale * 1.25, rock_scale * 0.72, rock_scale * 1.05),
		false
	)
	rock_inst.rotation.y = _hash_float(tile_pos, 64) * TAU
	props_root.add_child(rock_inst)

	# Lush undergrowth on ~78% of forest tiles: low leafy bushes and a secondary
	# mossy boulder tucked into perimeter corners, keeping the center readable.
	if (_hash_int(tile_pos, 60) % 100) < 78:
		var bush_mat_a: StandardMaterial3D = _get_solid_material(
			"forest_bush_a",
			Color(0.22, 0.45, 0.20, 1.0),
			0.84,
			0.0
		)
		var bush_mat_b: StandardMaterial3D = _get_solid_material(
			"forest_bush_b",
			Color(0.30, 0.50, 0.21, 1.0),
			0.82,
			0.0
		)
		var bush_count: int = 2 if (_hash_int(tile_pos, 65) % 3) == 0 else 1
		for b_idx: int in range(bush_count):
			var b_slot_idx: int = (start_slot + 1 + b_idx * 2) % 4
			var b_base: Vector2 = corner_slots[b_slot_idx]
			var b_ang: float = _hash_float(tile_pos, 66 + b_idx * 5) * TAU
			var b_dist: float = 0.13 * tile_size
			var b_pos: Vector2 = b_base * tile_size + Vector2(cos(b_ang) * 0.09, sin(b_ang) * 0.09) * tile_size
			var bs: float = (0.085 + _hash_float(tile_pos, 67 + b_idx * 5) * 0.045) * tile_size
			var bush: MeshInstance3D = _make_mesh_instance(
				"Bush_%d" % b_idx,
				rock_mesh,
				bush_mat_a if (b_idx % 2) == 0 else bush_mat_b,
				Vector3(b_pos.x, top_y + bs * 0.34, b_pos.y),
				Vector3(bs * 1.15, bs * 0.78, bs * 1.10),
				false
			)
			bush.rotation.y = _hash_float(tile_pos, 68 + b_idx * 5) * TAU
			props_root.add_child(bush)
		if (_hash_int(tile_pos, 69) % 2) == 0:
			var r2_slot: Vector2 = corner_slots[(start_slot + 2) % 4] * tile_size
			var r2s: float = (0.05 + _hash_float(tile_pos, 59) * 0.03) * tile_size
			var r2: MeshInstance3D = _make_mesh_instance(
				"MossRock_1",
				rock_mesh,
				rock_mat,
				Vector3(r2_slot.x * 0.92, top_y + r2s * 0.36, r2_slot.y * 0.92),
				Vector3(r2s * 1.25, r2s * 0.70, r2s * 1.05),
				false
			)
			r2.rotation.y = _hash_float(tile_pos, 58) * TAU
			props_root.add_child(r2)


func _spawn_stylized_pine(
	parent: Node3D,
	idx: int,
	origin: Vector3,
	s: float,
	yaw: float,
	tile_pos: Vector2i
) -> void:
	if _try_instantiate_prop_glb("pine", "Pine_%d" % idx, parent, origin, yaw, Vector3.ONE * s) != null:
		return
	var tree_root: Node3D = Node3D.new()
	tree_root.name = "Pine_%d" % idx
	tree_root.position = origin
	tree_root.rotation.y = yaw
	parent.add_child(tree_root)

	var bark_mat: StandardMaterial3D = _get_solid_material("tree_bark", Color(0.36, 0.24, 0.15, 1.0), 0.92, 0.0)
	var variant: int = _hash_int(tile_pos, 70 + idx) % 3
	var foliage_low: StandardMaterial3D = _get_solid_material(
		"pine_low_%d" % variant,
		_pick3(variant, Color(0.13, 0.34, 0.17, 1.0), Color(0.17, 0.37, 0.15, 1.0), Color(0.15, 0.33, 0.20, 1.0)),
		0.84, 0.0
	)
	var foliage_mid: StandardMaterial3D = _get_solid_material(
		"pine_mid_%d" % variant,
		_pick3(variant, Color(0.19, 0.46, 0.20, 1.0), Color(0.24, 0.49, 0.19, 1.0), Color(0.21, 0.45, 0.24, 1.0)),
		0.80, 0.0
	)
	var foliage_top: StandardMaterial3D = _get_solid_material(
		"pine_top_%d" % variant,
		_pick3(variant, Color(0.28, 0.57, 0.24, 1.0), Color(0.33, 0.59, 0.23, 1.0), Color(0.30, 0.55, 0.28, 1.0)),
		0.76, 0.0
	)

	var trunk_mesh: Mesh = _get_tapered_cylinder_mesh()
	var cone_mesh: Mesh = _get_lowpoly_cone_mesh()

	var trunk_h: float = 0.22 * s
	tree_root.add_child(_make_mesh_instance(
		"Trunk", trunk_mesh, bark_mat,
		Vector3(0.0, trunk_h * 0.5, 0.0),
		Vector3(0.044 * s, trunk_h, 0.044 * s),
		true
	))

	# 3 stepped foliage tiers (slightly fuller silhouettes for richer forest canopies).
	var tier1: MeshInstance3D = _make_mesh_instance(
		"CanopyLow", cone_mesh, foliage_low,
		Vector3(0.0, 0.23 * s, 0.0),
		Vector3(0.192 * s, 0.22 * s, 0.192 * s),
		true
	)
	var tier2: MeshInstance3D = _make_mesh_instance(
		"CanopyMid", cone_mesh, foliage_mid,
		Vector3(0.0, 0.35 * s, 0.0),
		Vector3(0.152 * s, 0.20 * s, 0.152 * s),
		true
	)
	tier2.rotation.y = 0.45
	var tier3: MeshInstance3D = _make_mesh_instance(
		"CanopyTop", cone_mesh, foliage_top,
		Vector3(0.0, 0.46 * s, 0.0),
		Vector3(0.105 * s, 0.17 * s, 0.105 * s),
		true
	)
	tier3.rotation.y = 0.90

	tree_root.add_child(tier1)
	tree_root.add_child(tier2)
	tree_root.add_child(tier3)


func _spawn_stylized_oak(
	parent: Node3D,
	idx: int,
	origin: Vector3,
	s: float,
	yaw: float,
	tile_pos: Vector2i
) -> void:
	if _try_instantiate_prop_glb("oak", "Oak_%d" % idx, parent, origin, yaw, Vector3.ONE * s) != null:
		return
	var tree_root: Node3D = Node3D.new()
	tree_root.name = "Oak_%d" % idx
	tree_root.position = origin
	tree_root.rotation.y = yaw
	parent.add_child(tree_root)

	var bark_mat: StandardMaterial3D = _get_solid_material("tree_bark", Color(0.36, 0.24, 0.15, 1.0), 0.92, 0.0)
	var variant: int = _hash_int(tile_pos, 85 + idx) % 3
	var leaf_main: StandardMaterial3D = _get_solid_material(
		"oak_leaf_main_%d" % variant,
		_pick3(variant, Color(0.23, 0.47, 0.19, 1.0), Color(0.31, 0.50, 0.18, 1.0), Color(0.20, 0.44, 0.24, 1.0)),
		0.82, 0.0
	)
	var leaf_hi: StandardMaterial3D = _get_solid_material(
		"oak_leaf_hi_%d" % variant,
		_pick3(variant, Color(0.36, 0.60, 0.24, 1.0), Color(0.45, 0.62, 0.22, 1.0), Color(0.34, 0.58, 0.29, 1.0)),
		0.78, 0.0
	)

	var trunk_mesh: Mesh = _get_tapered_cylinder_mesh()
	var puff_mesh: Mesh = _get_lowpoly_boulder_mesh()

	var trunk_h: float = 0.24 * s
	tree_root.add_child(_make_mesh_instance(
		"Trunk", trunk_mesh, bark_mat,
		Vector3(0.0, trunk_h * 0.5, 0.0),
		Vector3(0.052 * s, trunk_h, 0.052 * s),
		true
	))

	tree_root.add_child(_make_mesh_instance(
		"CrownBase", puff_mesh, leaf_main,
		Vector3(-0.03 * s, 0.29 * s, 0.02 * s),
		Vector3(0.158 * s, 0.120 * s, 0.150 * s),
		true
	))
	tree_root.add_child(_make_mesh_instance(
		"CrownSide", puff_mesh, leaf_main,
		Vector3(0.06 * s, 0.31 * s, -0.04 * s),
		Vector3(0.125 * s, 0.110 * s, 0.122 * s),
		true
	))
	tree_root.add_child(_make_mesh_instance(
		"CrownBack", puff_mesh, leaf_main,
		Vector3(-0.05 * s, 0.32 * s, -0.06 * s),
		Vector3(0.105 * s, 0.092 * s, 0.100 * s),
		true
	))
	tree_root.add_child(_make_mesh_instance(
		"CrownTop", puff_mesh, leaf_hi,
		Vector3(0.01 * s, 0.39 * s, 0.0),
		Vector3(0.122 * s, 0.100 * s, 0.118 * s),
		true
	))


func _add_mountain_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var hash_idx: int = _hash_int(tile_pos, 110)
	var mtn_rot_y: float = float(hash_idx % 4) * (PI * 0.5)
	var mtn_s: float = 0.94 + _hash_float(tile_pos, 111) * 0.10
	var mtn_sy: float = 0.92 + _hash_float(tile_pos, 112) * 0.16
	var glb_crag: Node3D = _try_instantiate_prop_glb(
		"mountain",
		"MountainCrag",
		props_root,
		Vector3(0.0, top_y, 0.0),
		mtn_rot_y,
		Vector3(tile_size * mtn_s, tile_size * mtn_sy, tile_size * mtn_s)
	)
	if glb_crag != null:
		return
	# Cluster 2-3 jagged low-poly granite spires with sunlit snow/granite ridge caps.
	var spire_mesh: Mesh = _get_craggy_spire_mesh()
	var snow_cap_mesh: Mesh = _get_spire_cap_mesh()
	var boulder_mesh: Mesh = _get_lowpoly_boulder_mesh()

	var rock_dark: StandardMaterial3D = _get_solid_material("mtn_rock_dark", Color(0.41, 0.40, 0.42, 1.0), 0.90, 0.02)
	var rock_mid: StandardMaterial3D = _get_solid_material("mtn_rock_mid", Color(0.52, 0.50, 0.50, 1.0), 0.87, 0.02)
	var snow_mat: StandardMaterial3D = _get_solid_material("mtn_snow_cap", Color(0.89, 0.92, 0.96, 1.0), 0.65, 0.05)

	var main_angle: float = _hash_float(tile_pos, 110) * TAU
	var main_dist: float = (0.10 + _hash_float(tile_pos, 111) * 0.12) * tile_size
	var main_h: float = (0.58 + _hash_float(tile_pos, 112) * 0.26) * tile_size
	var main_r: float = (0.24 + _hash_float(tile_pos, 113) * 0.07) * tile_size
	var main_pos: Vector3 = Vector3(cos(main_angle) * main_dist, top_y - 0.01, sin(main_angle) * main_dist)
	var main_yaw: float = _hash_float(tile_pos, 114) * TAU

	var main_peak: MeshInstance3D = _make_mesh_instance(
		"PeakPrimary",
		spire_mesh,
		rock_mid,
		main_pos,
		Vector3(main_r, main_h, main_r),
		true
	)
	main_peak.rotation.y = main_yaw
	props_root.add_child(main_peak)

	# Snow / pale granite ridge highlight cap nested on upper peak.
	var cap_inst: MeshInstance3D = _make_mesh_instance(
		"PeakSnowCap",
		snow_cap_mesh,
		snow_mat,
		main_pos + Vector3(0.0, 0.008, 0.0),
		Vector3(main_r * 1.015, main_h * 1.01, main_r * 1.015),
		true
	)
	cap_inst.rotation.y = main_yaw
	props_root.add_child(cap_inst)

	# Secondary crag spire opposite primary peak.
	var sec_angle: float = main_angle + PI * (0.72 + _hash_float(tile_pos, 120) * 0.55)
	var sec_dist: float = (0.20 + _hash_float(tile_pos, 121) * 0.10) * tile_size
	var sec_h: float = (0.36 + _hash_float(tile_pos, 122) * 0.18) * tile_size
	var sec_r: float = (0.18 + _hash_float(tile_pos, 123) * 0.06) * tile_size
	var sec_pos: Vector3 = Vector3(cos(sec_angle) * sec_dist, top_y - 0.01, sin(sec_angle) * sec_dist)

	var sec_peak: MeshInstance3D = _make_mesh_instance(
		"PeakSecondary",
		spire_mesh,
		rock_dark,
		sec_pos,
		Vector3(sec_r, sec_h, sec_r),
		true
	)
	sec_peak.rotation.y = _hash_float(tile_pos, 124) * TAU
	props_root.add_child(sec_peak)

	# Optional third smaller ridge spur.
	if (_hash_int(tile_pos, 130) % 10) < 7:
		var tri_angle: float = main_angle - PI * (0.55 + _hash_float(tile_pos, 131) * 0.4)
		var tri_dist: float = (0.24 + _hash_float(tile_pos, 132) * 0.08) * tile_size
		var tri_h: float = (0.22 + _hash_float(tile_pos, 133) * 0.14) * tile_size
		var tri_r: float = (0.14 + _hash_float(tile_pos, 134) * 0.04) * tile_size
		var tri_peak: MeshInstance3D = _make_mesh_instance(
			"PeakTertiary",
			spire_mesh,
			rock_mid,
			Vector3(cos(tri_angle) * tri_dist, top_y - 0.01, sin(tri_angle) * tri_dist),
			Vector3(tri_r, tri_h, tri_r),
			true
		)
		tri_peak.rotation.y = _hash_float(tile_pos, 135) * TAU
		props_root.add_child(tri_peak)

	# Base scree boulder.
	var scree_angle: float = main_angle + 2.2
	var scree_s: float = (0.075 + _hash_float(tile_pos, 140) * 0.04) * tile_size
	var scree: MeshInstance3D = _make_mesh_instance(
		"ScreeRock",
		boulder_mesh,
		rock_dark,
		Vector3(cos(scree_angle) * 0.30 * tile_size, top_y + scree_s * 0.35, sin(scree_angle) * 0.30 * tile_size),
		Vector3(scree_s * 1.3, scree_s * 0.75, scree_s),
		false
	)
	scree.rotation.y = _hash_float(tile_pos, 141) * TAU
	props_root.add_child(scree)


func _add_fort_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var glb_keep: Node3D = _try_instantiate_prop_glb(
		"fort",
		"FortKeep",
		props_root,
		Vector3(0.0, top_y, 0.0),
		0.0,
		Vector3(tile_size, tile_size, tile_size)
	)
	if glb_keep != null:
		return
	# 3D stone battlements, 4 corner parapet pillars, crenellations, heraldic banner
	# post, and warm iron brazier leaving center courtyard clear for defending units.
	var unit_box: Mesh = _get_unit_box_mesh()
	var stone_wall: StandardMaterial3D = _get_solid_material("fort_stone_wall", Color(0.58, 0.55, 0.50, 1.0), 0.86, 0.02)
	var stone_trim: StandardMaterial3D = _get_solid_material("fort_stone_trim", Color(0.70, 0.67, 0.61, 1.0), 0.82, 0.03)
	var wood_pole: StandardMaterial3D = _get_solid_material("fort_pole_wood", Color(0.32, 0.21, 0.13, 1.0), 0.85, 0.0)
	var iron_mat: StandardMaterial3D = _get_solid_material("fort_iron", Color(0.22, 0.23, 0.26, 1.0), 0.45, 0.60)
	var gold_mat: StandardMaterial3D = _get_solid_material("fort_gold", Color(0.86, 0.70, 0.26, 1.0), 0.32, 0.72)

	var corner_off: float = tile_size * 0.385
	var pillar_w: float = tile_size * 0.16
	var pillar_h: float = tile_size * 0.27
	var cap_h: float = tile_size * 0.045

	var corners: Array[Vector2] = [
		Vector2(-corner_off, -corner_off),
		Vector2(corner_off, -corner_off),
		Vector2(corner_off, corner_off),
		Vector2(-corner_off, corner_off),
	]
	for i: int in range(corners.size()):
		var c: Vector2 = corners[i]
		props_root.add_child(_make_mesh_instance(
			"CornerPillar_%d" % i,
			unit_box,
			stone_wall,
			Vector3(c.x, top_y + pillar_h * 0.5, c.y),
			Vector3(pillar_w, pillar_h, pillar_w),
			true
		))
		props_root.add_child(_make_mesh_instance(
			"CornerCap_%d" % i,
			unit_box,
			stone_trim,
			Vector3(c.x, top_y + pillar_h + cap_h * 0.5, c.y),
			Vector3(pillar_w * 1.18, cap_h, pillar_w * 1.18),
			true
		))

	# Parapet walls and crenellated merlons on N, W, E edges (south edge stays open as gateway).
	var wall_h: float = tile_size * 0.14
	var wall_t: float = tile_size * 0.095
	var wall_span: float = tile_size * 0.62
	var merlon_h: float = tile_size * 0.095
	var merlon_w: float = tile_size * 0.12

	# North battlement wall + 2 merlons.
	props_root.add_child(_make_mesh_instance(
		"WallN", unit_box, stone_wall,
		Vector3(0.0, top_y + wall_h * 0.5, -corner_off),
		Vector3(wall_span, wall_h, wall_t), true
	))
	for m: int in range(2):
		var mx: float = (-0.14 if m == 0 else 0.14) * tile_size
		props_root.add_child(_make_mesh_instance(
			"MerlonN_%d" % m, unit_box, stone_trim,
			Vector3(mx, top_y + wall_h + merlon_h * 0.5, -corner_off),
			Vector3(merlon_w, merlon_h, wall_t * 1.06), true
		))

	# West & East battlement walls + center merlon each.
	for side_idx: int in range(2):
		var sx: float = (-1.0 if side_idx == 0 else 1.0) * corner_off
		props_root.add_child(_make_mesh_instance(
			"WallSide_%d" % side_idx, unit_box, stone_wall,
			Vector3(sx, top_y + wall_h * 0.5, 0.0),
			Vector3(wall_t, wall_h, wall_span), true
		))
		props_root.add_child(_make_mesh_instance(
			"MerlonSide_%d" % side_idx, unit_box, stone_trim,
			Vector3(sx, top_y + wall_h + merlon_h * 0.5, 0.0),
			Vector3(wall_t * 1.06, merlon_h, merlon_w), true
		))

	# Low gateway threshold step along south edge.
	props_root.add_child(_make_mesh_instance(
		"GateStep", unit_box, stone_trim,
		Vector3(0.0, top_y + 0.022 * tile_size, corner_off),
		Vector3(tile_size * 0.52, 0.044 * tile_size, tile_size * 0.09), true
	))

	# Heraldic banner pole on NW rear corner pillar.
	var pillar_top_y: float = top_y + pillar_h + cap_h
	var pole_origin: Vector3 = Vector3(-corner_off, pillar_top_y, -corner_off)
	var pole_h: float = tile_size * 0.44
	var cyl_mesh: Mesh = _get_tapered_cylinder_mesh()
	props_root.add_child(_make_mesh_instance(
		"BannerPole", cyl_mesh, wood_pole,
		pole_origin + Vector3(0.0, pole_h * 0.5, 0.0),
		Vector3(0.022 * tile_size, pole_h, 0.022 * tile_size), true
	))
	props_root.add_child(_make_mesh_instance(
		"BannerFinial", _get_lowpoly_boulder_mesh(), gold_mat,
		pole_origin + Vector3(0.0, pole_h + 0.024 * tile_size, 0.0),
		Vector3.ONE * (0.030 * tile_size), true
	))

	var banner_color: Color = Color(0.76, 0.18, 0.18, 1.0) if (_hash_int(tile_pos, 201) % 2 == 0) else Color(0.18, 0.36, 0.68, 1.0)
	var banner_mat: StandardMaterial3D = _get_double_sided_material("fort_banner_%d" % (_hash_int(tile_pos, 201) % 2), banner_color, 0.72)
	var banner_inst: MeshInstance3D = _make_mesh_instance(
		"BannerCloth",
		_get_banner_pennant_mesh(),
		banner_mat,
		pole_origin + Vector3(0.015 * tile_size, pole_h * 0.78, 0.0),
		Vector3(0.24 * tile_size, 0.15 * tile_size, 0.04 * tile_size),
		true
	)
	banner_inst.rotation.y = 0.25
	props_root.add_child(banner_inst)

	# Warm glowing iron brazier / torch bowl on NE rear corner pillar.
	var torch_origin: Vector3 = Vector3(corner_off, pillar_top_y, -corner_off)
	props_root.add_child(_make_mesh_instance(
		"TorchBowl", cyl_mesh, iron_mat,
		torch_origin + Vector3(0.0, 0.045 * tile_size, 0.0),
		Vector3(0.055 * tile_size, 0.09 * tile_size, 0.055 * tile_size), true
	))
	var flame_mat: StandardMaterial3D = _get_emissive_material(
		"fort_torch_flame",
		Color(1.0, 0.72, 0.22, 1.0),
		Color(1.0, 0.48, 0.10, 1.0),
		1.85
	)
	props_root.add_child(_make_mesh_instance(
		"TorchFlame", _get_lowpoly_cone_mesh(), flame_mat,
		torch_origin + Vector3(0.0, 0.115 * tile_size, 0.0),
		Vector3(0.042 * tile_size, 0.085 * tile_size, 0.042 * tile_size), false
	))


func _add_desert_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Desert decoration (~48% of tiles): sand dunes, sandstone rock clusters,
	# dry scrub clumps, and iconic saguaro cacti while keeping unit centers clear.
	var roll: int = _hash_int(tile_pos, 300) % 100
	if roll >= 48:
		return

	if roll < 16:
		var dune_mesh: Mesh = _get_sand_dune_mesh()
		var dune_mat: StandardMaterial3D = _get_solid_material("desert_dune_sand", Color(0.89, 0.75, 0.44, 1.0), 0.90, 0.0)
		var dune_side: float = -0.28 if (_hash_int(tile_pos, 301) % 2 == 0) else 0.28
		var dune_inst: MeshInstance3D = _make_mesh_instance(
			"SandDuneRidge",
			dune_mesh,
			dune_mat,
			Vector3(0.0, top_y - 0.004, dune_side * tile_size),
			Vector3(0.42 * tile_size, (0.048 + _hash_float(tile_pos, 302) * 0.032) * tile_size, 0.16 * tile_size),
			false
		)
		dune_inst.rotation.y = (_hash_float(tile_pos, 303) - 0.5) * 0.45
		props_root.add_child(dune_inst)
		if (_hash_int(tile_pos, 304) % 2) == 0:
			var dune2: MeshInstance3D = _make_mesh_instance(
				"SandDuneRidge_1",
				dune_mesh,
				dune_mat,
				Vector3(0.20 * tile_size, top_y - 0.004, -dune_side * 0.55 * tile_size),
				Vector3(0.22 * tile_size, 0.034 * tile_size, 0.10 * tile_size),
				false
			)
			dune2.rotation.y = (_hash_float(tile_pos, 305) - 0.5) * 1.2
			props_root.add_child(dune2)
	elif roll < 26:
		var rock_mat: StandardMaterial3D = _get_solid_material("desert_sandstone", Color(0.75, 0.51, 0.30, 1.0), 0.88, 0.0)
		var boulder_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var rx: float = (0.31 if (_hash_int(tile_pos, 311) % 2 == 0) else -0.31) * tile_size
		var rz: float = (-0.30 if (_hash_int(tile_pos, 312) % 2 == 0) else 0.30) * tile_size
		var rs: float = (0.075 + _hash_float(tile_pos, 313) * 0.042) * tile_size
		var rock_inst: MeshInstance3D = _make_mesh_instance(
			"SandstoneBoulder",
			boulder_mesh,
			rock_mat,
			Vector3(rx, top_y + rs * 0.38, rz),
			Vector3(rs * 1.35, rs * 0.78, rs * 1.05),
			false
		)
		rock_inst.rotation.y = _hash_float(tile_pos, 314) * TAU
		props_root.add_child(rock_inst)
		var comp_s: float = rs * 0.55
		var comp_inst: MeshInstance3D = _make_mesh_instance(
			"SandstonePebble",
			boulder_mesh,
			rock_mat,
			Vector3(rx - signf(rx) * 0.10 * tile_size, top_y + comp_s * 0.32, rz - signf(rz) * 0.09 * tile_size),
			Vector3(comp_s * 1.25, comp_s * 0.68, comp_s * 1.05),
			false
		)
		comp_inst.rotation.y = _hash_float(tile_pos, 315) * TAU
		props_root.add_child(comp_inst)
	elif roll < 41:
		var fx: float = (-0.33 if (_hash_int(tile_pos, 321) % 2 == 0) else 0.33) * tile_size
		var fz: float = (0.31 if (_hash_int(tile_pos, 322) % 2 == 0) else -0.31) * tile_size
		var scrub_mat: StandardMaterial3D = _get_double_sided_material("desert_scrub", Color(0.58, 0.55, 0.29, 1.0), 0.90)
		var scrub_mesh: Mesh = _get_grass_tuft_mesh()
		var scrub_s: float = (0.095 + _hash_float(tile_pos, 325) * 0.045) * tile_size
		var scrub: MeshInstance3D = _make_mesh_instance(
			"DesertScrub",
			scrub_mesh,
			scrub_mat,
			Vector3(fx, top_y, fz),
			Vector3(scrub_s * 1.2, scrub_s * 0.9, scrub_s * 1.2),
			false
		)
		scrub.rotation.y = _hash_float(tile_pos, 326) * TAU
		props_root.add_child(scrub)
		if (_hash_int(tile_pos, 327) % 2) == 0:
			var scrub2: MeshInstance3D = _make_mesh_instance(
				"DesertScrub_1",
				scrub_mesh,
				scrub_mat,
				Vector3(fx * 0.82 + 0.05 * tile_size, top_y, fz * 0.82),
				Vector3(scrub_s * 0.85, scrub_s * 0.70, scrub_s * 0.85),
				false
			)
			scrub2.rotation.y = _hash_float(tile_pos, 328) * TAU
			props_root.add_child(scrub2)
	else:
		var cx: float = (-0.33 if (_hash_int(tile_pos, 321) % 2 == 0) else 0.33) * tile_size
		var cz: float = (0.31 if (_hash_int(tile_pos, 322) % 2 == 0) else -0.31) * tile_size
		_spawn_saguaro_cactus(
			props_root,
			Vector3(cx, top_y, cz),
			(0.82 + _hash_float(tile_pos, 323) * 0.32) * tile_size,
			_hash_float(tile_pos, 324) * TAU
		)


func _spawn_saguaro_cactus(
	parent: Node3D,
	origin: Vector3,
	s: float,
	yaw: float,
	idx: int = 0
) -> void:
	var node_name: String = "SaguaroCactus_%d" % idx
	if _try_instantiate_prop_glb(
		"desert_cactus",
		node_name,
		parent,
		origin,
		yaw,
		Vector3.ONE * (s * 1.28)
	) != null:
		return
	var cactus_root: Node3D = Node3D.new()
	cactus_root.name = node_name
	cactus_root.position = origin
	cactus_root.rotation.y = yaw
	parent.add_child(cactus_root)

	var cactus_mat: StandardMaterial3D = _get_solid_material("desert_cactus", Color(0.28, 0.52, 0.27, 1.0), 0.80, 0.0)
	var cyl_mesh: Mesh = _get_cylinder_mesh()
	var cap_mesh: Mesh = _get_lowpoly_boulder_mesh()

	var stem_h: float = 0.28 * s
	var stem_r: float = 0.036 * s
	cactus_root.add_child(_make_mesh_instance(
		"Stem", cyl_mesh, cactus_mat,
		Vector3(0.0, stem_h * 0.5, 0.0),
		Vector3(stem_r, stem_h, stem_r), true
	))
	cactus_root.add_child(_make_mesh_instance(
		"StemTip", cap_mesh, cactus_mat,
		Vector3(0.0, stem_h, 0.0),
		Vector3(stem_r * 0.95, stem_r * 0.95, stem_r * 0.95), true
	))

	# Right arm.
	var arm_r: float = 0.026 * s
	var arm_h_off: float = 0.14 * s
	var arm_horiz: MeshInstance3D = _make_mesh_instance(
		"ArmRightH", cyl_mesh, cactus_mat,
		Vector3(0.050 * s, arm_h_off, 0.0),
		Vector3(arm_r, 0.085 * s, arm_r), true
	)
	arm_horiz.rotation.z = PI * 0.5
	cactus_root.add_child(arm_horiz)
	cactus_root.add_child(_make_mesh_instance(
		"ArmRightV", cyl_mesh, cactus_mat,
		Vector3(0.082 * s, arm_h_off + 0.055 * s, 0.0),
		Vector3(arm_r, 0.115 * s, arm_r), true
	))

	# Left shorter arm.
	var arm_l_y: float = 0.11 * s
	var arm_lh: MeshInstance3D = _make_mesh_instance(
		"ArmLeftH", cyl_mesh, cactus_mat,
		Vector3(-0.044 * s, arm_l_y, 0.0),
		Vector3(arm_r * 0.9, 0.070 * s, arm_r * 0.9), true
	)
	arm_lh.rotation.z = PI * 0.5
	cactus_root.add_child(arm_lh)
	cactus_root.add_child(_make_mesh_instance(
		"ArmLeftV", cyl_mesh, cactus_mat,
		Vector3(-0.072 * s, arm_l_y + 0.042 * s, 0.0),
		Vector3(arm_r * 0.9, 0.085 * s, arm_r * 0.9), true
	))


func _add_road_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Kerb stones and occasional flat cobble accents on ~42% of road tiles (shadow-free).
	var roll: int = _hash_int(tile_pos, 400) % 100
	if roll >= 42:
		return

	var unit_box: Mesh = _get_unit_box_mesh()
	var curb_0: StandardMaterial3D = _get_solid_material("road_curb_0", Color(0.68, 0.63, 0.55, 1.0), 0.90, 0.0)
	var curb_1: StandardMaterial3D = _get_solid_material("road_curb_1", Color(0.56, 0.52, 0.46, 1.0), 0.92, 0.0)

	var offsets: Array[Vector2] = [
		Vector2(-0.39, -0.34),
		Vector2(0.39, -0.30),
		Vector2(-0.39, 0.32),
		Vector2(0.39, 0.35),
	]
	var stone_count: int = 2 if roll < 22 else 1
	var start_idx: int = _hash_int(tile_pos, 405) % 4
	for k: int in range(stone_count):
		var i: int = (start_idx + k * 2) % 4
		var off: Vector2 = offsets[i]
		var mat: StandardMaterial3D = curb_0 if ((_hash_int(tile_pos, 410 + i) % 2) == 0) else curb_1
		var w: float = (0.085 + _hash_float(tile_pos, 420 + i) * 0.04) * tile_size
		var d: float = (0.125 + _hash_float(tile_pos, 430 + i) * 0.05) * tile_size
		var h: float = (0.016 + _hash_float(tile_pos, 440 + i) * 0.010) * tile_size
		var stone: MeshInstance3D = _make_mesh_instance(
			"CurbStone_%d" % k,
			unit_box,
			mat,
			Vector3(off.x * tile_size, top_y + h * 0.5 - 0.002, off.y * tile_size),
			Vector3(w, h, d),
			false
		)
		stone.rotation.y = (_hash_float(tile_pos, 450 + i) - 0.5) * 0.22
		props_root.add_child(stone)

	# Occasional pale cobble pair flush with the road cap for varied surface rhythm.
	if roll >= 24:
		var cobble_mat: StandardMaterial3D = _get_solid_material("road_cobble_pale", Color(0.75, 0.71, 0.63, 1.0), 0.88, 0.0)
		var c_base: Vector2 = _corner_vector(_hash_int(tile_pos, 460) % 4) * 0.26
		for c_idx: int in range(2):
			var cw: float = (0.07 + _hash_float(tile_pos, 462 + c_idx * 4) * 0.035) * tile_size
			var cd: float = (0.055 + _hash_float(tile_pos, 463 + c_idx * 4) * 0.03) * tile_size
			var cobble: MeshInstance3D = _make_mesh_instance(
				"RoadCobble_%d" % c_idx,
				unit_box,
				cobble_mat,
				Vector3(
					(c_base.x + (0.075 if c_idx == 0 else -0.055)) * tile_size,
					top_y + 0.006 * tile_size,
					(c_base.y + (-0.06 if c_idx == 0 else 0.07)) * tile_size
				),
				Vector3(cw, 0.012 * tile_size, cd),
				false
			)
			cobble.rotation.y = _hash_float(tile_pos, 466 + c_idx * 3) * PI
			props_root.add_child(cobble)


func _add_plains_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Crisp grass clumps, field pebbles, and wildflower clusters on ~52% of plains
	# tiles: denser diorama detail while remaining shadow-free and center-clear.
	var roll: int = _hash_int(tile_pos, 500) % 100
	if roll >= 52:
		return

	var corner_idx: int = _hash_int(tile_pos, 510) % 4
	var base_c: Vector2 = _corner_vector(corner_idx) * 0.35
	var jx: float = (_hash_float(tile_pos, 520) - 0.5) * 0.10
	var jz: float = (_hash_float(tile_pos, 530) - 0.5) * 0.10
	var anchor: Vector3 = Vector3((base_c.x + jx) * tile_size, top_y, (base_c.y + jz) * tile_size)

	if roll < 39:
		var tuft_mesh: Mesh = _get_grass_tuft_mesh()
		var grass_variant: int = _hash_int(tile_pos, 535) % 2
		var grass_mat: StandardMaterial3D = _get_double_sided_material(
			"plains_grass_tuft_%d" % grass_variant,
			Color(0.34, 0.58, 0.22, 1.0) if grass_variant == 0 else Color(0.45, 0.64, 0.25, 1.0),
			0.86
		)
		var gs: float = (0.070 + _hash_float(tile_pos, 540) * 0.036) * tile_size
		var tuft: MeshInstance3D = _make_mesh_instance(
			"GrassTuft_0",
			tuft_mesh,
			grass_mat,
			anchor,
			Vector3(gs, gs * 1.18, gs),
			false
		)
		tuft.rotation.y = _hash_float(tile_pos, 550) * TAU
		props_root.add_child(tuft)
		# Companion blade clump offset toward the tile interior for a fuller clump.
		var gs2: float = gs * (0.72 + _hash_float(tile_pos, 541) * 0.18)
		var tuft2: MeshInstance3D = _make_mesh_instance(
			"GrassTuft_1",
			tuft_mesh,
			grass_mat,
			anchor + Vector3(
				-_corner_vector(corner_idx).x * 0.055 * tile_size,
				0.0,
				(_hash_float(tile_pos, 542) - 0.5) * 0.075 * tile_size
			),
			Vector3(gs2, gs2 * 0.95, gs2),
			false
		)
		tuft2.rotation.y = _hash_float(tile_pos, 551) * TAU
		props_root.add_child(tuft2)
	elif roll < 46:
		var pebble_mat: StandardMaterial3D = _get_solid_material("plains_field_pebble", Color(0.56, 0.55, 0.50, 1.0), 0.90, 0.0)
		var pebble_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var ps: float = (0.042 + _hash_float(tile_pos, 545) * 0.022) * tile_size
		var pebble: MeshInstance3D = _make_mesh_instance(
			"FieldPebble_0",
			pebble_mesh,
			pebble_mat,
			anchor + Vector3(0.0, ps * 0.32, 0.0),
			Vector3(ps * 1.25, ps * 0.60, ps * 1.05),
			false
		)
		pebble.rotation.y = _hash_float(tile_pos, 555) * TAU
		props_root.add_child(pebble)
		var ps2: float = ps * 0.58
		var pebble2: MeshInstance3D = _make_mesh_instance(
			"FieldPebble_1",
			pebble_mesh,
			pebble_mat,
			anchor + Vector3(0.06 * tile_size, ps2 * 0.30, 0.035 * tile_size),
			Vector3(ps2 * 1.25, ps2 * 0.62, ps2 * 1.05),
			false
		)
		pebble2.rotation.y = _hash_float(tile_pos, 556) * TAU
		props_root.add_child(pebble2)
	else:
		var flower_variant: int = _hash_int(tile_pos, 562) % 3
		var flower_col: Color = Color(0.98, 0.84, 0.24, 1.0)
		if flower_variant == 1:
			flower_col = Color(0.98, 0.96, 0.88, 1.0)
		elif flower_variant == 2:
			flower_col = Color(0.58, 0.76, 1.0, 1.0)
		var flower_mat: StandardMaterial3D = _get_solid_material("plains_flower_%d" % flower_variant, flower_col, 0.65, 0.0)
		var flower_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var flower_count: int = 2 + (_hash_int(tile_pos, 591) % 2)
		for f_idx: int in range(flower_count):
			var fs: float = (0.022 + _hash_float(tile_pos, 590 + f_idx * 3) * 0.008) * tile_size
			var f_ang: float = TAU * float(f_idx) / float(flower_count) + 0.4
			var blossom: MeshInstance3D = _make_mesh_instance(
				"Wildflower_%d" % f_idx,
				flower_mesh,
				flower_mat,
				anchor + Vector3(cos(f_ang) * 0.045 * tile_size, 0.020 * tile_size, sin(f_ang) * 0.045 * tile_size),
				Vector3(fs * 1.2, fs * 0.75, fs * 1.2),
				false
			)
			blossom.rotation.y = _hash_float(tile_pos, 592 + f_idx) * TAU
			props_root.add_child(blossom)


func _add_water_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Lilypads, water ripples, shoreline reeds, and river rocks on ~42% of water
	# tiles (shadow-free) for lively, readable rivers and lakes.
	var roll: int = _hash_int(tile_pos, 600) % 100
	if roll >= 42:
		return

	if roll < 14:
		var c: Vector2 = _corner_vector(_hash_int(tile_pos, 601) % 4) * 0.32 * tile_size
		var pad_mat: StandardMaterial3D = _get_solid_material("water_lilypad", Color(0.25, 0.54, 0.27, 1.0), 0.66, 0.0)
		var pad_s: float = (0.065 + _hash_float(tile_pos, 602) * 0.03) * tile_size
		props_root.add_child(_make_mesh_instance(
			"Lilypad",
			_get_cylinder_mesh(),
			pad_mat,
			Vector3(c.x, top_y + 0.004, c.y),
			Vector3(pad_s, 0.008, pad_s),
			false
		))
		if (_hash_int(tile_pos, 603) % 2) == 0:
			props_root.add_child(_make_mesh_instance(
				"Lilypad_1",
				_get_cylinder_mesh(),
				pad_mat,
				Vector3(c.x * 0.80 + 0.07 * tile_size, top_y + 0.004, c.y * 0.80 - 0.05 * tile_size),
				Vector3(pad_s * 0.62, 0.007, pad_s * 0.62),
				false
			))
	elif roll < 26:
		var rx: float = (_hash_float(tile_pos, 605) - 0.5) * 0.42 * tile_size
		var rz: float = (_hash_float(tile_pos, 606) - 0.5) * 0.42 * tile_size
		var ripple_mat: StandardMaterial3D = _get_solid_material("water_ripple_accent", Color(0.72, 0.90, 0.99, 1.0), 0.22, 0.05)
		var rw: float = (0.18 + _hash_float(tile_pos, 607) * 0.14) * tile_size
		var ripple: MeshInstance3D = _make_mesh_instance(
			"WaterRipple",
			_get_unit_box_mesh(),
			ripple_mat,
			Vector3(rx, top_y + 0.003, rz),
			Vector3(rw, 0.004, 0.022 * tile_size),
			false
		)
		ripple.rotation.y = (_hash_float(tile_pos, 608) - 0.5) * 0.35
		props_root.add_child(ripple)
		var ripple2: MeshInstance3D = _make_mesh_instance(
			"WaterRipple_1",
			_get_unit_box_mesh(),
			ripple_mat,
			Vector3(rx + 0.035 * tile_size, top_y + 0.003, rz + 0.055 * tile_size),
			Vector3(rw * 0.66, 0.004, 0.016 * tile_size),
			false
		)
		ripple2.rotation.y = ripple.rotation.y - 0.25
		props_root.add_child(ripple2)
	elif roll < 36:
		var reed_c: Vector2 = _corner_vector(_hash_int(tile_pos, 612) % 4) * 0.36 * tile_size
		var reed_mat: StandardMaterial3D = _get_double_sided_material("water_reeds", Color(0.28, 0.50, 0.24, 1.0), 0.86)
		var reed_mesh: Mesh = _get_grass_tuft_mesh()
		var reed_count: int = 2 + (_hash_int(tile_pos, 613) % 2)
		for r_idx: int in range(reed_count):
			var rs: float = (0.048 + _hash_float(tile_pos, 614 + r_idx * 3) * 0.022) * tile_size
			var ang: float = TAU * float(r_idx) / float(reed_count) + 0.5
			var reed: MeshInstance3D = _make_mesh_instance(
				"Reed_%d" % r_idx,
				reed_mesh,
				reed_mat,
				Vector3(
					reed_c.x + cos(ang) * 0.045 * tile_size,
					top_y - 0.004,
					reed_c.y + sin(ang) * 0.045 * tile_size
				),
				Vector3(rs * 0.85, rs * 3.4, rs * 0.85),
				false
			)
			reed.rotation.y = _hash_float(tile_pos, 615 + r_idx) * TAU
			props_root.add_child(reed)
	else:
		var c2: Vector2 = _corner_vector(_hash_int(tile_pos, 610) % 4) * 0.36 * tile_size
		var pebble_mat: StandardMaterial3D = _get_solid_material("water_river_rock", Color(0.38, 0.43, 0.45, 1.0), 0.62, 0.05)
		var rock_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var ps: float = (0.055 + _hash_float(tile_pos, 611) * 0.025) * tile_size
		var rock: MeshInstance3D = _make_mesh_instance(
			"RiverRock",
			rock_mesh,
			pebble_mat,
			Vector3(c2.x, top_y - 0.005, c2.y),
			Vector3(ps * 1.2, ps * 0.65, ps),
			false
		)
		rock.rotation.y = _hash_float(tile_pos, 617) * TAU
		props_root.add_child(rock)
		var rock2: MeshInstance3D = _make_mesh_instance(
			"RiverRock_1",
			rock_mesh,
			pebble_mat,
			Vector3(c2.x * 0.76, top_y - 0.005, c2.y * 0.76),
			Vector3(ps * 0.72, ps * 0.48, ps * 0.62),
			false
		)
		rock2.rotation.y = _hash_float(tile_pos, 618) * TAU
		props_root.add_child(rock2)


func _add_bridge_props(_props_root: Node3D, _tile_pos: Vector2i, _top_y: float, _tile_size: float) -> void:
	# Bridge timber deck, crossbeams, pilings, and wooden rail posts are constructed
	# structurally in _build_bridge_tile so they stay aligned with the recessed water channel.
	pass


func _add_cracked_wall_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var glb_wall: Node3D = _try_instantiate_prop_glb(
		"cracked_wall",
		"CrackedWall",
		props_root,
		Vector3(0.0, top_y, 0.0),
		0.0,
		Vector3(tile_size, tile_size, tile_size)
	)
	if glb_wall != null:
		return
	# Tall weathered stone bastion wall with stacked masonry blocks, chipped battlement
	# top, and bold jagged dark diagonal crack seams on every visible face.
	var unit_box: Mesh = _get_unit_box_mesh()
	var boulder_mesh: Mesh = _get_lowpoly_boulder_mesh()

	var stone_dark: StandardMaterial3D = _get_solid_material("cracked_wall_stone_dark", Color(0.41, 0.39, 0.36, 1.0), 0.90, 0.02)
	var stone_mid: StandardMaterial3D = _get_solid_material("cracked_wall_stone_mid", Color(0.54, 0.51, 0.46, 1.0), 0.87, 0.02)
	var stone_light: StandardMaterial3D = _get_solid_material("cracked_wall_stone_light", Color(0.66, 0.62, 0.56, 1.0), 0.84, 0.03)
	var crack_mat: StandardMaterial3D = _get_solid_material("cracked_wall_fissure", Color(0.06, 0.05, 0.06, 1.0), 0.98, 0.0)

	var wall_root: Node3D = Node3D.new()
	wall_root.name = "CrackedBastionWall"
	wall_root.position = Vector3(0.0, top_y, 0.0)
	if (_hash_int(tile_pos, 701) % 2) == 1:
		wall_root.rotation.y = PI * 0.5
	props_root.add_child(wall_root)

	var wall_w: float = tile_size * 0.88
	var wall_d: float = tile_size * 0.64
	var wall_h: float = tile_size * 0.56

	# Heavy plinth base footing.
	var footing_h: float = tile_size * 0.11
	wall_root.add_child(_make_mesh_instance(
		"WallFooting", unit_box, stone_dark,
		Vector3(0.0, footing_h * 0.5, 0.0),
		Vector3(wall_w * 1.04, footing_h, wall_d * 1.06), true
	))

	# Main monolithic bastion body split into staggered left/right masonry blocks so
	# the central diagonal fracture reads with genuine depth.
	var body_h: float = wall_h - footing_h
	var body_center_y: float = footing_h + body_h * 0.5
	wall_root.add_child(_make_mesh_instance(
		"WallCore", unit_box, stone_mid,
		Vector3(0.0, body_center_y, 0.0),
		Vector3(wall_w, body_h, wall_d), true
	))

	# Raised dressed ashlar corner quoins & masonry courses for tactile silhouette.
	var course_offsets: Array[Vector3] = [
		Vector3(-0.30, footing_h + 0.10, 0.0),
		Vector3(0.31, footing_h + 0.10, 0.0),
		Vector3(-0.27, footing_h + 0.27, 0.0),
		Vector3(0.29, footing_h + 0.28, 0.0),
		Vector3(0.0, footing_h + 0.36, 0.0),
	]
	var course_sizes: Array[Vector3] = [
		Vector3(0.30, 0.16, wall_d * 1.03),
		Vector3(0.28, 0.15, wall_d * 1.03),
		Vector3(0.34, 0.15, wall_d * 1.02),
		Vector3(0.31, 0.14, wall_d * 1.02),
		Vector3(0.38, 0.11, wall_d * 1.015),
	]
	for i: int in range(course_offsets.size()):
		var block_mat: StandardMaterial3D = stone_light if (i % 2 == 0) else stone_dark
		wall_root.add_child(_make_mesh_instance(
			"MasonryCourse_%d" % i, unit_box, block_mat,
			course_offsets[i] * tile_size,
			Vector3(course_sizes[i].x * tile_size, course_sizes[i].y * tile_size, course_sizes[i].z),
			true
		))

	# Chipped cornice ledge + uneven damaged battlements along top.
	var cornice_h: float = tile_size * 0.055
	wall_root.add_child(_make_mesh_instance(
		"CorniceLeft", unit_box, stone_light,
		Vector3(-0.21 * tile_size, wall_h + cornice_h * 0.5, 0.0),
		Vector3(0.45 * tile_size, cornice_h, wall_d * 1.07), true
	))
	var cornice_r: MeshInstance3D = _make_mesh_instance(
		"CorniceRight", unit_box, stone_mid,
		Vector3(0.24 * tile_size, wall_h + cornice_h * 0.42, 0.01 * tile_size),
		Vector3(0.38 * tile_size, cornice_h * 0.9, wall_d * 1.04), true
	)
	cornice_r.rotation.z = -0.06
	wall_root.add_child(cornice_r)

	var merlon_y: float = wall_h + cornice_h
	# Intact left merlon.
	wall_root.add_child(_make_mesh_instance(
		"MerlonIntactL", unit_box, stone_light,
		Vector3(-0.30 * tile_size, merlon_y + 0.065 * tile_size, -0.17 * tile_size),
		Vector3(0.22 * tile_size, 0.13 * tile_size, 0.20 * tile_size), true
	))
	# Chipped & slanted right merlon.
	var chipped_m: MeshInstance3D = _make_mesh_instance(
		"MerlonChippedR", unit_box, stone_dark,
		Vector3(0.29 * tile_size, merlon_y + 0.045 * tile_size, 0.16 * tile_size),
		Vector3(0.20 * tile_size, 0.095 * tile_size, 0.19 * tile_size), true
	)
	chipped_m.rotation.z = -0.14
	chipped_m.rotation.y = 0.08
	wall_root.add_child(chipped_m)
	# Rear weathered merlon.
	wall_root.add_child(_make_mesh_instance(
		"MerlonRear", unit_box, stone_mid,
		Vector3(-0.04 * tile_size, merlon_y + 0.050 * tile_size, 0.18 * tile_size),
		Vector3(0.19 * tile_size, 0.10 * tile_size, 0.18 * tile_size), true
	))

	# Prominent jagged diagonal crack seams on BOTH front (+Z) and back (-Z) faces.
	var face_z: float = wall_d * 0.518
	for side_idx: int in range(2):
		var z_sign: float = 1.0 if side_idx == 0 else -1.0
		var z_pos: float = z_sign * face_z
		# Main zig-zag diagonal fissure from top-left to lower-right.
		var seg1: MeshInstance3D = _make_mesh_instance(
			"CrackMainA_%d" % side_idx, unit_box, crack_mat,
			Vector3(-0.14 * tile_size, wall_h * 0.78, z_pos),
			Vector3(0.036 * tile_size, 0.24 * tile_size, 0.022 * tile_size), false
		)
		seg1.rotation.z = 0.52
		wall_root.add_child(seg1)

		var seg2: MeshInstance3D = _make_mesh_instance(
			"CrackMainB_%d" % side_idx, unit_box, crack_mat,
			Vector3(0.01 * tile_size, wall_h * 0.52, z_pos),
			Vector3(0.042 * tile_size, 0.25 * tile_size, 0.024 * tile_size), false
		)
		seg2.rotation.z = 0.28
		wall_root.add_child(seg2)

		var seg3: MeshInstance3D = _make_mesh_instance(
			"CrackMainC_%d" % side_idx, unit_box, crack_mat,
			Vector3(0.13 * tile_size, wall_h * 0.26, z_pos),
			Vector3(0.032 * tile_size, 0.23 * tile_size, 0.020 * tile_size), false
		)
		seg3.rotation.z = 0.62
		wall_root.add_child(seg3)

		# Secondary branching hairline crack.
		var branch: MeshInstance3D = _make_mesh_instance(
			"CrackBranch_%d" % side_idx, unit_box, crack_mat,
			Vector3(0.14 * tile_size, wall_h * 0.64, z_pos),
			Vector3(0.024 * tile_size, 0.20 * tile_size, 0.018 * tile_size), false
		)
		branch.rotation.z = -0.68
		wall_root.add_child(branch)

	# Side-face diagonal fracture seams (+X and -X) and top fracture line.
	var face_x: float = wall_w * 0.514
	for sx_idx: int in range(2):
		var x_pos: float = (1.0 if sx_idx == 0 else -1.0) * face_x
		var side_crack: MeshInstance3D = _make_mesh_instance(
			"CrackSide_%d" % sx_idx, unit_box, crack_mat,
			Vector3(x_pos, wall_h * 0.56, 0.03 * tile_size),
			Vector3(0.020 * tile_size, 0.30 * tile_size, 0.034 * tile_size), false
		)
		side_crack.rotation.x = 0.45 if sx_idx == 0 else -0.45
		wall_root.add_child(side_crack)

	var top_crack: MeshInstance3D = _make_mesh_instance(
		"CrackTopSeam", unit_box, crack_mat,
		Vector3(0.01 * tile_size, wall_h + cornice_h + 0.004, 0.0),
		Vector3(0.036 * tile_size, 0.016 * tile_size, wall_d * 0.96), false
	)
	top_crack.rotation.y = 0.34
	wall_root.add_child(top_crack)

	# Small fallen stone chips resting along wall base.
	for c_idx: int in range(3):
		var cx: float = (-0.28 + float(c_idx) * 0.27) * tile_size
		var cz: float = (0.39 if c_idx % 2 == 0 else -0.39) * tile_size
		var cs: float = (0.045 + _hash_float(tile_pos, 710 + c_idx) * 0.028) * tile_size
		var chip: MeshInstance3D = _make_mesh_instance(
			"BaseChip_%d" % c_idx, boulder_mesh, stone_dark,
			Vector3(cx, cs * 0.42, cz),
			Vector3(cs * 1.3, cs * 0.72, cs * 1.05), false
		)
		chip.rotation.y = _hash_float(tile_pos, 720 + c_idx) * TAU
		wall_root.add_child(chip)


func _add_barricade_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var glb_barricade: Node3D = _try_instantiate_prop_glb(
		"barricade",
		"Barricade",
		props_root,
		Vector3(0.0, top_y, 0.0),
		0.0,
		Vector3(tile_size, tile_size, tile_size)
	)
	if glb_barricade != null:
		return
	# Crossed sharpened wooden palisade stakes + heavy horizontal lashed timber
	# crossbeam + dark iron spikes (immediately readable as smashable/flammable).
	var unit_box: Mesh = _get_unit_box_mesh()
	var cyl_mesh: Mesh = _get_cylinder_mesh()
	var tapered_mesh: Mesh = _get_tapered_cylinder_mesh()
	var cone_mesh: Mesh = _get_lowpoly_cone_mesh()

	var log_dark: StandardMaterial3D = _get_solid_material("barricade_wood_dark", Color(0.36, 0.22, 0.12, 1.0), 0.90, 0.0)
	var log_mid: StandardMaterial3D = _get_solid_material("barricade_wood_mid", Color(0.52, 0.34, 0.18, 1.0), 0.86, 0.0)
	var tip_pale: StandardMaterial3D = _get_solid_material("barricade_wood_tip", Color(0.76, 0.59, 0.36, 1.0), 0.82, 0.0)
	var rope_mat: StandardMaterial3D = _get_solid_material("barricade_rope", Color(0.24, 0.19, 0.13, 1.0), 0.95, 0.0)
	var iron_mat: StandardMaterial3D = _get_solid_material("barricade_iron", Color(0.21, 0.23, 0.27, 1.0), 0.42, 0.68)

	var bar_root: Node3D = Node3D.new()
	bar_root.name = "WoodenBarricade"
	bar_root.position = Vector3(0.0, top_y, 0.0)
	if (_hash_int(tile_pos, 750) % 2) == 1:
		bar_root.rotation.y = PI * 0.5
	props_root.add_child(bar_root)

	# 4 pairs of crossed sharpened palisade stakes spanning the tile width.
	var pair_count: int = 4
	for i: int in range(pair_count):
		var frac: float = (float(i) / float(pair_count - 1)) - 0.5
		var sx: float = frac * tile_size * 0.68
		var jitter_h: float = (_hash_float(tile_pos, 760 + i) - 0.5) * 0.07 * tile_size
		var stake_len: float = tile_size * 0.56 + jitter_h
		var stake_r: float = tile_size * 0.044

		for lean_idx: int in range(2):
			var lean_sign: float = -1.0 if lean_idx == 0 else 1.0
			var stake_pivot: Node3D = Node3D.new()
			stake_pivot.name = "Stake_%d_%d" % [i, lean_idx]
			stake_pivot.position = Vector3(sx + lean_sign * 0.025 * tile_size, 0.0, -lean_sign * 0.16 * tile_size)
			stake_pivot.rotation.x = lean_sign * (0.58 + (_hash_float(tile_pos, 770 + i * 2 + lean_idx) - 0.5) * 0.10)
			stake_pivot.rotation.z = (_hash_float(tile_pos, 780 + i * 2 + lean_idx) - 0.5) * 0.10
			bar_root.add_child(stake_pivot)

			var shaft_mat: StandardMaterial3D = log_mid if ((i + lean_idx) % 2 == 0) else log_dark
			stake_pivot.add_child(_make_mesh_instance(
				"Shaft", tapered_mesh, shaft_mat,
				Vector3(0.0, stake_len * 0.44, 0.0),
				Vector3(stake_r, stake_len * 0.88, stake_r), true
			))
			# Sharpened pale whittled point at top of stake.
			stake_pivot.add_child(_make_mesh_instance(
				"SharpTip", cone_mesh, tip_pale,
				Vector3(0.0, stake_len * 0.88 + tile_size * 0.065, 0.0),
				Vector3(stake_r * 0.72, tile_size * 0.13, stake_r * 0.72), true
			))

	# Heavy horizontal timber crossbeam seated in the X-intersection.
	var beam_y: float = tile_size * 0.25
	var beam_inst: MeshInstance3D = _make_mesh_instance(
		"HorizontalCrossbeam", cyl_mesh, log_dark,
		Vector3(0.0, beam_y, 0.0),
		Vector3(tile_size * 0.072, tile_size * 0.88, tile_size * 0.072), true
	)
	beam_inst.rotation.z = PI * 0.5
	bar_root.add_child(beam_inst)

	# Secondary lower horizontal timber rail for solidity.
	var low_rail: MeshInstance3D = _make_mesh_instance(
		"LowerRail", unit_box, log_mid,
		Vector3(0.0, tile_size * 0.12, 0.0),
		Vector3(tile_size * 0.82, tile_size * 0.065, tile_size * 0.085), true
	)
	bar_root.add_child(low_rail)

	# Lashed rope bindings + protruding iron spikes along the main crossbeam.
	var lash_xs: PackedFloat32Array = PackedFloat32Array([-0.32, -0.11, 0.11, 0.32])
	for j: int in range(lash_xs.size()):
		var lx: float = lash_xs[j] * tile_size
		bar_root.add_child(_make_mesh_instance(
			"LashBand_%d" % j, unit_box, rope_mat,
			Vector3(lx, beam_y, 0.0),
			Vector3(tile_size * 0.065, tile_size * 0.155, tile_size * 0.165), true
		))

		# Iron spikes jutting up & outward on alternating sides.
		var spike_dir: float = 1.0 if (j % 2 == 0) else -1.0
		var spike: MeshInstance3D = _make_mesh_instance(
			"IronSpike_%d" % j, cone_mesh, iron_mat,
			Vector3(lx, beam_y + tile_size * 0.105, spike_dir * tile_size * 0.055),
			Vector3(tile_size * 0.026, tile_size * 0.15, tile_size * 0.026), true
		)
		spike.rotation.x = spike_dir * 0.42
		bar_root.add_child(spike)


func _add_rubble_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var rubble_rot_y: float = float(_hash_int(tile_pos, 800) % 4) * (PI * 0.5)
	var glb_rubble: Node3D = _try_instantiate_prop_glb(
		"rubble",
		"RubblePile",
		props_root,
		Vector3(0.0, top_y, 0.0),
		rubble_rot_y,
		Vector3(tile_size, tile_size, tile_size)
	)
	if glb_rubble != null:
		return
	# Passable rough ground: cracked flagstones, scattered angular broken masonry
	# blocks, and low perimeter stone debris piles (keeps center low for unit legibility).
	var unit_box: Mesh = _get_unit_box_mesh()
	var boulder_mesh: Mesh = _get_lowpoly_boulder_mesh()

	var stone_dark: StandardMaterial3D = _get_solid_material("rubble_stone_dark", Color(0.42, 0.40, 0.38, 1.0), 0.92, 0.01)
	var stone_mid: StandardMaterial3D = _get_solid_material("rubble_stone_mid", Color(0.55, 0.52, 0.48, 1.0), 0.90, 0.01)
	var stone_light: StandardMaterial3D = _get_solid_material("rubble_stone_light", Color(0.67, 0.63, 0.58, 1.0), 0.87, 0.02)

	# 3 cracked flat flagstone plates resting on the tile cap.
	var slab_offsets: Array[Vector2] = [
		Vector2(-0.18, -0.15),
		Vector2(0.19, -0.10),
		Vector2(-0.04, 0.21),
	]
	for s_idx: int in range(slab_offsets.size()):
		var so: Vector2 = slab_offsets[s_idx]
		var sw: float = (0.24 + _hash_float(tile_pos, 800 + s_idx) * 0.10) * tile_size
		var sd: float = (0.20 + _hash_float(tile_pos, 810 + s_idx) * 0.09) * tile_size
		var sh: float = (0.022 + _hash_float(tile_pos, 820 + s_idx) * 0.014) * tile_size
		var slab: MeshInstance3D = _make_mesh_instance(
			"CrackedFlagstone_%d" % s_idx, unit_box,
			stone_light if s_idx == 0 else stone_mid,
			Vector3(so.x * tile_size, top_y + sh * 0.45, so.y * tile_size),
			Vector3(sw, sh, sd), false
		)
		slab.rotation.y = (_hash_float(tile_pos, 830 + s_idx) - 0.5) * 0.7
		slab.rotation.x = (_hash_float(tile_pos, 840 + s_idx) - 0.5) * 0.10
		props_root.add_child(slab)

	# 6 scattered angular broken masonry chunks around the perimeter.
	var chunk_slots: Array[Vector2] = [
		Vector2(-0.34, -0.31),
		Vector2(0.33, -0.30),
		Vector2(0.35, 0.28),
		Vector2(-0.33, 0.31),
		Vector2(0.06, -0.37),
		Vector2(-0.22, 0.36),
	]
	for i: int in range(chunk_slots.size()):
		var cs_pos: Vector2 = chunk_slots[i]
		var jx: float = (_hash_float(tile_pos, 850 + i) - 0.5) * 0.08
		var jz: float = (_hash_float(tile_pos, 860 + i) - 0.5) * 0.08
		var bw: float = (0.09 + _hash_float(tile_pos, 870 + i) * 0.07) * tile_size
		var bh: float = (0.06 + _hash_float(tile_pos, 880 + i) * 0.07) * tile_size
		var bd: float = (0.08 + _hash_float(tile_pos, 890 + i) * 0.06) * tile_size
		var mat_choice: int = _hash_int(tile_pos, 900 + i) % 3
		var mat: StandardMaterial3D = stone_dark if mat_choice == 0 else (stone_mid if mat_choice == 1 else stone_light)
		var chunk: MeshInstance3D = _make_mesh_instance(
			"MasonryChunk_%d" % i, unit_box, mat,
			Vector3((cs_pos.x + jx) * tile_size, top_y + bh * 0.42, (cs_pos.y + jz) * tile_size),
			Vector3(bw, bh, bd), true
		)
		chunk.rotation = Vector3(
			(_hash_float(tile_pos, 910 + i) - 0.5) * 0.48,
			_hash_float(tile_pos, 920 + i) * TAU,
			(_hash_float(tile_pos, 930 + i) - 0.5) * 0.48
		)
		props_root.add_child(chunk)

	# 2 low stone debris mound clusters in opposite corners.
	var corner_start: int = _hash_int(tile_pos, 940) % 4
	for d_idx: int in range(2):
		var c_vec: Vector2 = _corner_vector((corner_start + d_idx * 2) % 4) * 0.30 * tile_size
		var ds: float = (0.065 + _hash_float(tile_pos, 945 + d_idx) * 0.035) * tile_size
		var debris: MeshInstance3D = _make_mesh_instance(
			"DebrisPile_%d" % d_idx, boulder_mesh, stone_dark,
			Vector3(c_vec.x, top_y + ds * 0.36, c_vec.y),
			Vector3(ds * 1.45, ds * 0.68, ds * 1.25), false
		)
		debris.rotation.y = _hash_float(tile_pos, 950 + d_idx) * TAU
		props_root.add_child(debris)


func _add_burning_forest_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	var burn_rot_y: float = float(_hash_int(tile_pos, 1003) % 4) * (PI * 0.5)
	var glb_burning: Node3D = _try_instantiate_prop_glb(
		"burning_forest",
		"BurningForest",
		props_root,
		Vector3(0.0, top_y, 0.0),
		burn_rot_y,
		Vector3(tile_size, tile_size, tile_size)
	)
	if glb_burning != null:
		return
	# Charred blackened tree trunks/stumps around perimeter corners + vibrant layered
	# low-poly 3D flames (crimson outer, orange mid, bright yellow inner core) + warm
	# glowing ember ground patches while keeping the center clearing readable for units.
	var trunk_mesh: Mesh = _get_tapered_cylinder_mesh()
	var cone_mesh: Mesh = _get_lowpoly_cone_mesh()
	var cyl_mesh: Mesh = _get_cylinder_mesh()
	var spire_mesh: Mesh = _get_craggy_spire_mesh()

	var char_bark: StandardMaterial3D = _get_solid_material("burn_char_bark", Color(0.11, 0.09, 0.09, 1.0), 0.96, 0.0)
	var ember_patch_mat: StandardMaterial3D = _get_emissive_material(
		"burn_ember_patch",
		Color(0.85, 0.25, 0.06, 1.0),
		Color(1.0, 0.32, 0.05, 1.0),
		1.55
	)
	var flame_outer_mat: StandardMaterial3D = _get_emissive_material(
		"burn_flame_outer",
		Color(0.95, 0.22, 0.05, 1.0),
		Color(1.0, 0.24, 0.04, 1.0),
		2.05
	)
	var flame_mid_mat: StandardMaterial3D = _get_emissive_material(
		"burn_flame_mid",
		Color(1.0, 0.56, 0.08, 1.0),
		Color(1.0, 0.50, 0.05, 1.0),
		2.45
	)
	var flame_core_mat: StandardMaterial3D = _get_emissive_material(
		"burn_flame_core",
		Color(1.0, 0.93, 0.45, 1.0),
		Color(1.0, 0.88, 0.30, 1.0),
		2.85
	)

	var corner_slots: Array[Vector2] = [
		Vector2(-0.31, -0.31),
		Vector2(0.31, -0.30),
		Vector2(0.30, 0.31),
		Vector2(-0.31, 0.30),
	]
	var tree_count: int = 2 + (_hash_int(tile_pos, 1001) % 2)
	var start_slot: int = _hash_int(tile_pos, 1003) % 4

	for i: int in range(tree_count):
		var slot_idx: int = (start_slot + i * (1 if tree_count == 3 else 2)) % 4
		var base_slot: Vector2 = corner_slots[slot_idx]
		var jx: float = (_hash_float(tile_pos, 1010 + i * 7) - 0.5) * 0.08
		var jz: float = (_hash_float(tile_pos, 1011 + i * 7) - 0.5) * 0.08
		var pos_xz: Vector2 = (base_slot + Vector2(jx, jz)) * tile_size
		var s: float = (0.85 + _hash_float(tile_pos, 1012 + i * 7) * 0.32) * tile_size
		var yaw: float = _hash_float(tile_pos, 1013 + i * 7) * TAU

		var burn_tree: Node3D = Node3D.new()
		burn_tree.name = "CharredTree_%d" % i
		burn_tree.position = Vector3(pos_xz.x, top_y, pos_xz.y)
		burn_tree.rotation.y = yaw
		props_root.add_child(burn_tree)

		# Glowing ember bed at the base of the trunk.
		burn_tree.add_child(_make_mesh_instance(
			"EmberBed", cyl_mesh, ember_patch_mat,
			Vector3(0.0, 0.008, 0.0),
			Vector3(0.145 * s, 0.014, 0.145 * s), false
		))

		# Charred blackened tree trunk + jagged snapped top.
		var trunk_h: float = (0.24 + _hash_float(tile_pos, 1014 + i * 7) * 0.12) * s
		burn_tree.add_child(_make_mesh_instance(
			"CharredTrunk", trunk_mesh, char_bark,
			Vector3(0.0, trunk_h * 0.5, 0.0),
			Vector3(0.050 * s, trunk_h, 0.050 * s), true
		))
		burn_tree.add_child(_make_mesh_instance(
			"SnappedCrown", spire_mesh, char_bark,
			Vector3(0.0, trunk_h * 0.92, 0.0),
			Vector3(0.044 * s, 0.09 * s, 0.044 * s), true
		))

		# Stubby charred side branch.
		var branch: MeshInstance3D = _make_mesh_instance(
			"CharredBranch", trunk_mesh, char_bark,
			Vector3(0.055 * s, trunk_h * 0.64, 0.0),
			Vector3(0.022 * s, 0.11 * s, 0.022 * s), true
		)
		branch.rotation.z = -0.82
		burn_tree.add_child(branch)

		# Layered stylized 3D flames erupting around the trunk.
		var outer_h: float = (0.28 + _hash_float(tile_pos, 1015 + i * 7) * 0.12) * s
		var flame_outer: MeshInstance3D = _make_mesh_instance(
			"FlameOuter", cone_mesh, flame_outer_mat,
			Vector3(0.02 * s, trunk_h * 0.55 + outer_h * 0.5, 0.01 * s),
			Vector3(0.135 * s, outer_h, 0.135 * s), false
		)
		flame_outer.rotation.z = 0.10
		burn_tree.add_child(flame_outer)

		var flame_mid: MeshInstance3D = _make_mesh_instance(
			"FlameMid", cone_mesh, flame_mid_mat,
			Vector3(-0.02 * s, trunk_h * 0.45 + outer_h * 0.45, -0.015 * s),
			Vector3(0.105 * s, outer_h * 0.86, 0.105 * s), false
		)
		flame_mid.rotation.z = -0.14
		flame_mid.rotation.y = 0.8
		burn_tree.add_child(flame_mid)

		var flame_core: MeshInstance3D = _make_mesh_instance(
			"FlameCore", cone_mesh, flame_core_mat,
			Vector3(0.0, trunk_h * 0.35 + outer_h * 0.32, 0.0),
			Vector3(0.068 * s, outer_h * 0.62, 0.068 * s), false
		)
		burn_tree.add_child(flame_core)

	# Extra low perimeter flame tongue + glowing ember ground patch in an open corner.
	var open_slot: Vector2 = corner_slots[(start_slot + 3) % 4] * tile_size
	props_root.add_child(_make_mesh_instance(
		"GroundEmberPatch", cyl_mesh, ember_patch_mat,
		Vector3(open_slot.x * 0.85, top_y + 0.007, open_slot.y * 0.85),
		Vector3(0.13 * tile_size, 0.012, 0.11 * tile_size), false
	))
	var ground_flame: MeshInstance3D = _make_mesh_instance(
		"GroundFlameTongue", cone_mesh, flame_mid_mat,
		Vector3(open_slot.x * 0.85, top_y + 0.095 * tile_size, open_slot.y * 0.85),
		Vector3(0.075 * tile_size, 0.18 * tile_size, 0.075 * tile_size), false
	)
	ground_flame.rotation.z = 0.12
	props_root.add_child(ground_flame)
	props_root.add_child(_make_mesh_instance(
		"GroundFlameCore", cone_mesh, flame_core_mat,
		Vector3(open_slot.x * 0.85, top_y + 0.062 * tile_size, open_slot.y * 0.85),
		Vector3(0.044 * tile_size, 0.11 * tile_size, 0.044 * tile_size), false
	))


func _add_scorched_earth_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Lean smoldering ember cracks, occasional blackened stump nub, and charcoal pebble.
	var unit_box: Mesh = _get_unit_box_mesh()
	var ember_crack_mat: StandardMaterial3D = _get_emissive_material(
		"scorched_ember_crack",
		Color(0.88, 0.28, 0.05, 1.0),
		Color(1.0, 0.34, 0.06, 1.0),
		1.35
	)

	var base_corner: int = _hash_int(tile_pos, 1103) % 4

	# 1-2 faint glowing orange-red ember cracks across the charred ash cap.
	var crack_count: int = 2 if (_hash_int(tile_pos, 1105) % 100) < 45 else 1
	for k: int in range(crack_count):
		var cx: float = (_hash_float(tile_pos, 1140 + k) - 0.5) * 0.44 * tile_size
		var cz: float = (_hash_float(tile_pos, 1150 + k) - 0.5) * 0.44 * tile_size
		var clen: float = (0.20 + _hash_float(tile_pos, 1160 + k) * 0.16) * tile_size
		var crack: MeshInstance3D = _make_mesh_instance(
			"EmberCrack_%d" % k, unit_box, ember_crack_mat,
			Vector3(cx, top_y + 0.005, cz),
			Vector3(clen, 0.008, 0.018 * tile_size), false
		)
		crack.rotation.y = _hash_float(tile_pos, 1170 + k) * PI
		props_root.add_child(crack)

	# Blackened short stump nub on ~50% of scorched tiles.
	if (_hash_int(tile_pos, 1101) % 100) < 50:
		var trunk_mesh: Mesh = _get_tapered_cylinder_mesh()
		var char_mat: StandardMaterial3D = _get_solid_material("scorched_char_stump", Color(0.13, 0.12, 0.12, 1.0), 0.96, 0.0)
		var c_vec: Vector2 = _corner_vector(base_corner) * 0.34 * tile_size
		var stump_h: float = (0.065 + _hash_float(tile_pos, 1110) * 0.045) * tile_size
		var stump_r: float = (0.045 + _hash_float(tile_pos, 1120) * 0.018) * tile_size
		var stump: MeshInstance3D = _make_mesh_instance(
			"BlackenedStump_0", trunk_mesh, char_mat,
			Vector3(c_vec.x, top_y + stump_h * 0.48, c_vec.y),
			Vector3(stump_r, stump_h, stump_r), true
		)
		stump.rotation.z = (_hash_float(tile_pos, 1130) - 0.5) * 0.22
		props_root.add_child(stump)

	# Small charcoal pebble on ~40% of scorched tiles (no shadow overhead).
	if (_hash_int(tile_pos, 1108) % 100) < 40:
		var boulder_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var ash_rock_mat: StandardMaterial3D = _get_solid_material("scorched_ash_chunk", Color(0.24, 0.22, 0.21, 1.0), 0.95, 0.0)
		var rc: Vector2 = _corner_vector((base_corner + 1) % 4) * 0.33 * tile_size
		var rs: float = (0.038 + _hash_float(tile_pos, 1180) * 0.022) * tile_size
		props_root.add_child(_make_mesh_instance(
			"CharcoalChunk_0", boulder_mesh, ash_rock_mat,
			Vector3(rc.x, top_y + rs * 0.38, rc.y),
			Vector3(rs * 1.3, rs * 0.65, rs * 1.1), false
		))


func _add_snow_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Rich snow accents on ~58% of snow tiles: sculpted drifts, snow-laden pines,
	# translucent ice-shard clusters, bare rocks, and soft snow mound pairs.
	var roll: int = _hash_int(tile_pos, 1200) % 100
	if roll >= 58:
		return

	var corner_idx: int = _hash_int(tile_pos, 1204) % 4
	var corner: Vector2 = _corner_vector(corner_idx) * 0.30 * tile_size
	var jx: float = (_hash_float(tile_pos, 1205) - 0.5) * 0.08 * tile_size
	var jz: float = (_hash_float(tile_pos, 1206) - 0.5) * 0.08 * tile_size

	if roll < 20:
		var dune_mesh: Mesh = _get_sand_dune_mesh()
		var drift_mat: StandardMaterial3D = _get_solid_material(
			"snow_drift_mat",
			Color(0.93, 0.96, 1.0, 1.0),
			0.80,
			0.0
		)
		var drift: MeshInstance3D = _make_mesh_instance(
			"SnowDrift",
			dune_mesh,
			drift_mat,
			Vector3(corner.x + jx, top_y - 0.006, corner.y + jz),
			Vector3(
				(0.34 + _hash_float(tile_pos, 1207) * 0.10) * tile_size,
				(0.036 + _hash_float(tile_pos, 1208) * 0.026) * tile_size,
				(0.14 + _hash_float(tile_pos, 1209) * 0.05) * tile_size
			),
			false
		)
		drift.rotation.y = _hash_float(tile_pos, 1211) * TAU
		props_root.add_child(drift)
		if (_hash_int(tile_pos, 1203) % 2) == 0:
			var drift2: MeshInstance3D = _make_mesh_instance(
				"SnowDrift_1",
				dune_mesh,
				drift_mat,
				Vector3(corner.x * 0.78 + 0.04 * tile_size, top_y - 0.005, corner.y * 0.78),
				Vector3(0.20 * tile_size, 0.030 * tile_size, 0.10 * tile_size),
				false
			)
			drift2.rotation.y = _hash_float(tile_pos, 1212) * TAU
			props_root.add_child(drift2)
	elif roll < 32:
		_spawn_snow_pine(
			props_root,
			0,
			Vector3(corner.x + jx + 0.035 * tile_size, top_y, corner.y + jz),
			(0.78 + _hash_float(tile_pos, 1224) * 0.22) * tile_size,
			_hash_float(tile_pos, 1225) * TAU,
			tile_pos
		)
	elif roll < 44:
		var shard_mat: StandardMaterial3D = _get_ice_shard_material()
		var cone_mesh: Mesh = _get_lowpoly_cone_mesh()
		var shard_count: int = 2 + (_hash_int(tile_pos, 1212) % 2)
		for i: int in range(shard_count):
			var ang: float = TAU * float(i) / float(shard_count) + 0.4
			var off: Vector2 = Vector2(cos(ang), sin(ang)) * 0.055 * tile_size
			var shard_s: float = (0.75 + _hash_float(tile_pos, 1213 + i) * 0.45) * tile_size
			var shard: MeshInstance3D = _make_mesh_instance(
				"IceShard_%d" % i,
				cone_mesh,
				shard_mat,
				Vector3(corner.x + jx + off.x, top_y + 0.055 * shard_s, corner.y + jz + off.y),
				Vector3(0.036 * shard_s, 0.14 * shard_s, 0.036 * shard_s),
				false
			)
			shard.rotation.z = (_hash_float(tile_pos, 1216 + i) - 0.5) * 0.34
			shard.rotation.y = _hash_float(tile_pos, 1219 + i) * TAU
			props_root.add_child(shard)
	elif roll < 52:
		var rock_mat: StandardMaterial3D = _get_solid_material(
			"snow_bare_rock",
			Color(0.47, 0.49, 0.54, 1.0),
			0.90,
			0.02
		)
		var rock_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var rs: float = (0.055 + _hash_float(tile_pos, 1222) * 0.035) * tile_size
		var rock: MeshInstance3D = _make_mesh_instance(
			"BareRock",
			rock_mesh,
			rock_mat,
			Vector3(corner.x + jx, top_y + rs * 0.32, corner.y + jz),
			Vector3(rs * 1.3, rs * 0.68, rs * 1.05),
			false
		)
		rock.rotation.y = _hash_float(tile_pos, 1223) * TAU
		props_root.add_child(rock)
		var rock2: MeshInstance3D = _make_mesh_instance(
			"BareRock_1",
			rock_mesh,
			rock_mat,
			Vector3(corner.x * 0.72, top_y + rs * 0.20, corner.y * 0.78 - 0.035 * tile_size),
			Vector3(rs * 0.72, rs * 0.46, rs * 0.62),
			false
		)
		rock2.rotation.y = _hash_float(tile_pos, 1226) * TAU
		props_root.add_child(rock2)
	else:
		var mound_mesh: Mesh = _get_lowpoly_boulder_mesh()
		var mound_mat: StandardMaterial3D = _get_solid_material(
			"snow_mound_soft",
			Color(0.86, 0.92, 0.99, 1.0),
			0.82,
			0.0
		)
		for m_idx: int in range(2):
			var ms: float = (0.060 + _hash_float(tile_pos, 1227 + m_idx * 2) * 0.030) * tile_size
			var mound: MeshInstance3D = _make_mesh_instance(
				"SnowMound_%d" % m_idx,
				mound_mesh,
				mound_mat,
				Vector3(
					corner.x * (1.0 - float(m_idx) * 0.28) + jx,
					top_y + ms * 0.22,
					corner.y * (1.0 - float(m_idx) * 0.28) + jz
				),
				Vector3(ms * 1.5, ms * 0.58, ms * 1.25),
				false
			)
			mound.rotation.y = _hash_float(tile_pos, 1229 + m_idx) * TAU
			props_root.add_child(mound)


func _spawn_snow_pine(
	parent: Node3D,
	idx: int,
	origin: Vector3,
	s: float,
	yaw: float,
	tile_pos: Vector2i
) -> void:
	if _try_instantiate_prop_glb(
		"snow_pine",
		"SnowPine_%d" % idx,
		parent,
		origin,
		yaw,
		Vector3.ONE * s
	) != null:
		return
	var tree_root: Node3D = Node3D.new()
	tree_root.name = "SnowPine_%d" % idx
	tree_root.position = origin
	tree_root.rotation.y = yaw
	parent.add_child(tree_root)

	var bark_mat: StandardMaterial3D = _get_solid_material("snow_pine_bark", Color(0.33, 0.25, 0.19, 1.0), 0.92, 0.0)
	var needle_mat: StandardMaterial3D = _get_solid_material("snow_pine_needles", Color(0.16, 0.36, 0.30, 1.0), 0.84, 0.0)
	var snow_mat: StandardMaterial3D = _get_solid_material("snow_pine_frost", Color(0.78, 0.88, 0.96, 1.0), 0.72, 0.0)
	var trunk_mesh: Mesh = _get_tapered_cylinder_mesh()
	var cone_mesh: Mesh = _get_lowpoly_cone_mesh()
	var variant_lean: float = (_hash_float(tile_pos, 1240) - 0.5) * 0.10
	tree_root.rotation.z = variant_lean

	var trunk_h: float = 0.18 * s
	tree_root.add_child(_make_mesh_instance(
		"Trunk", trunk_mesh, bark_mat,
		Vector3(0.0, trunk_h * 0.5, 0.0),
		Vector3(0.040 * s, trunk_h, 0.040 * s),
		true
	))
	var lower: MeshInstance3D = _make_mesh_instance(
		"CanopyLow", cone_mesh, needle_mat,
		Vector3(0.0, 0.24 * s, 0.0),
		Vector3(0.135 * s, 0.20 * s, 0.135 * s),
		true
	)
	tree_root.add_child(lower)
	var mid: MeshInstance3D = _make_mesh_instance(
		"CanopyMid", cone_mesh, needle_mat,
		Vector3(0.0, 0.35 * s, 0.0),
		Vector3(0.105 * s, 0.17 * s, 0.105 * s),
		true
	)
	mid.rotation.y = 0.5
	tree_root.add_child(mid)
	var snow_cap: MeshInstance3D = _make_mesh_instance(
		"CanopySnowCap", cone_mesh, snow_mat,
		Vector3(0.0, 0.43 * s, 0.0),
		Vector3(0.092 * s, 0.15 * s, 0.092 * s),
		true
	)
	snow_cap.rotation.y = 0.9
	tree_root.add_child(snow_cap)


func _add_ice_props(props_root: Node3D, tile_pos: Vector2i, top_y: float, tile_size: float) -> void:
	# Rich frozen accents on ~58% of ice tiles: pale frost crack seams, crystal
	# shard clusters, and frosted floe slabs.
	var roll: int = _hash_int(tile_pos, 1300) % 100
	if roll >= 58:
		return

	if roll < 26:
		var crack_mat: StandardMaterial3D = _get_solid_material(
			"ice_frost_crack_mat",
			Color(0.90, 0.98, 1.0, 1.0),
			0.24,
			0.05
		)
		var crack_mesh: Mesh = _get_unit_box_mesh()
		var crack_count: int = 2 if (_hash_int(tile_pos, 1302) % 2) == 0 else 1
		for k: int in range(crack_count):
			var cx: float = (_hash_float(tile_pos, 1304 + k) - 0.5) * 0.42 * tile_size
			var cz: float = (_hash_float(tile_pos, 1306 + k) - 0.5) * 0.42 * tile_size
			var clen: float = (0.18 + _hash_float(tile_pos, 1308 + k) * 0.18) * tile_size
			var crack_ang: float = _hash_float(tile_pos, 1312 + k) * PI
			var crack: MeshInstance3D = _make_mesh_instance(
				"FrostCrack_%d" % k,
				crack_mesh,
				crack_mat,
				Vector3(cx, top_y + 0.005, cz),
				Vector3(clen, 0.008, 0.014 * tile_size),
				false
			)
			crack.rotation.y = crack_ang
			props_root.add_child(crack)
			if k == 0:
				# Short angled branch fissure splitting off the primary crack.
				var branch: MeshInstance3D = _make_mesh_instance(
					"FrostCrackBranch",
					crack_mesh,
					crack_mat,
					Vector3(cx + cos(crack_ang) * 0.04 * tile_size, top_y + 0.005, cz - sin(crack_ang) * 0.04 * tile_size),
					Vector3(clen * 0.46, 0.008, 0.011 * tile_size),
					false
				)
				branch.rotation.y = crack_ang + 0.72
				props_root.add_child(branch)
	elif roll < 50:
		var crystal_mat: StandardMaterial3D = _get_ice_shard_material()
		var cone_mesh: Mesh = _get_lowpoly_cone_mesh()
		var c_idx: int = _hash_int(tile_pos, 1320) % 4
		var base: Vector2 = _corner_vector(c_idx) * 0.31 * tile_size
		var glb_cluster: Node3D = _try_instantiate_prop_glb(
			"ice_crystal",
			"IceCrystal_0",
			props_root,
			Vector3(base.x, top_y, base.y),
			_hash_float(tile_pos, 1326) * TAU,
			Vector3(tile_size, tile_size, tile_size)
		)
		if glb_cluster == null:
			var cluster_count: int = 2 + (_hash_int(tile_pos, 1321) % 2)
			for i: int in range(cluster_count):
				var ang: float = TAU * float(i) / float(cluster_count) + 0.2
				var off: Vector2 = Vector2(cos(ang), sin(ang)) * 0.06 * tile_size
				var cs: float = (0.80 + _hash_float(tile_pos, 1322 + i) * 0.55) * tile_size
				var crystal: MeshInstance3D = _make_mesh_instance(
					"IceCrystal_%d" % i,
					cone_mesh,
					crystal_mat,
					Vector3(base.x + off.x, top_y + 0.075 * cs, base.y + off.y),
					Vector3(0.042 * cs, 0.19 * cs, 0.042 * cs),
					false
				)
				crystal.rotation.z = (_hash_float(tile_pos, 1326 + i) - 0.5) * 0.30
				crystal.rotation.y = _hash_float(tile_pos, 1330 + i) * TAU
				props_root.add_child(crystal)
	else:
		var floe_mat: StandardMaterial3D = _get_solid_material(
			"ice_frosted_floe",
			Color(0.80, 0.92, 0.99, 1.0),
			0.34,
			0.04
		)
		var f_idx: int = _hash_int(tile_pos, 1340) % 4
		var f_base: Vector2 = _corner_vector(f_idx) * 0.28 * tile_size
		var floe: MeshInstance3D = _make_mesh_instance(
			"FrostedFloe",
			_get_cylinder_mesh(),
			floe_mat,
			Vector3(f_base.x, top_y + 0.004, f_base.y),
			Vector3((0.11 + _hash_float(tile_pos, 1341) * 0.04) * tile_size, 0.009, (0.085 + _hash_float(tile_pos, 1342) * 0.03) * tile_size),
			false
		)
		floe.rotation.y = _hash_float(tile_pos, 1343) * TAU
		props_root.add_child(floe)
		var crystal2_mat: StandardMaterial3D = _get_ice_shard_material()
		var crest: MeshInstance3D = _make_mesh_instance(
			"FloeCrest",
			_get_lowpoly_cone_mesh(),
			crystal2_mat,
			Vector3(f_base.x + 0.025 * tile_size, top_y + 0.048 * tile_size, f_base.y),
			Vector3(0.030 * tile_size, 0.095 * tile_size, 0.030 * tile_size),
			false
		)
		crest.rotation.z = 0.18
		props_root.add_child(crest)


# ==============================================================================
# Shared Cached Procedural Meshes
# ==============================================================================

func _get_unit_box_mesh() -> Mesh:
	var key: String = "unit_box"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: BoxMesh = BoxMesh.new()
	m.size = Vector3.ONE
	_mesh_cache[key] = m
	return m


func _get_plane_mesh(width: float, depth: float) -> Mesh:
	var key: String = "plane_%d_%d" % [int(round(width * 1000.0)), int(round(depth * 1000.0))]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: PlaneMesh = PlaneMesh.new()
	m.size = Vector2(width, depth)
	_mesh_cache[key] = m
	return m


func _get_cylinder_mesh() -> Mesh:
	var key: String = "unit_cylinder_7"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 1.0
	m.bottom_radius = 1.0
	m.height = 1.0
	m.radial_segments = 7
	m.rings = 1
	_mesh_cache[key] = m
	return m


func _get_tapered_cylinder_mesh() -> Mesh:
	var key: String = "tapered_cylinder_6"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 0.62
	m.bottom_radius = 1.0
	m.height = 1.0
	m.radial_segments = 6
	m.rings = 1
	_mesh_cache[key] = m
	return m


func _get_lowpoly_cone_mesh() -> Mesh:
	var key: String = "lowpoly_cone_7"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = 1.0
	m.height = 1.0
	m.radial_segments = 7
	m.rings = 1
	_mesh_cache[key] = m
	return m


func _get_lowpoly_boulder_mesh() -> Mesh:
	var key: String = "lowpoly_boulder"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh
	var m: SphereMesh = SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 7
	m.rings = 4
	_mesh_cache[key] = m
	return m


func _get_beveled_cap_mesh(tile_size: float) -> Mesh:
	var key: String = "beveled_cap_%d" % int(round(tile_size * 1000.0))
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	# Chamfered low-poly top slab: flat top (0.92 * tile_size) beveling cleanly out
	# to 0.985 * tile_size so recessed grid seams catch directional light naturally.
	var ht: float = tile_size * 0.460
	var hb: float = tile_size * 0.492
	var h: float = CAP_HEIGHT

	var t0: Vector3 = Vector3(-ht, h, -ht)
	var t1: Vector3 = Vector3(ht, h, -ht)
	var t2: Vector3 = Vector3(ht, h, ht)
	var t3: Vector3 = Vector3(-ht, h, ht)

	var b0: Vector3 = Vector3(-hb, 0.0, -hb)
	var b1: Vector3 = Vector3(hb, 0.0, -hb)
	var b2: Vector3 = Vector3(hb, 0.0, hb)
	var b3: Vector3 = Vector3(-hb, 0.0, hb)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Flat top face (+Y) covers nearly the full 512px texture for sharp painterly detail.
	_add_quad_flat(st, t0, t1, t2, t3, Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.98, 0.98), Vector2(0.02, 0.98))
	# Bevel skirts sample a single flat edge tone instead of smearing the top texture
	# across the slope; per-face normals keep the chamfer lit crisply.
	var skirt_uv: Vector2 = Vector2(0.5, 0.965)
	# South bevel (+Z).
	_add_quad_flat(st, t3, t2, b2, b3, skirt_uv, skirt_uv, skirt_uv, skirt_uv)
	# North bevel (-Z).
	_add_quad_flat(st, t1, t0, b0, b1, skirt_uv, skirt_uv, skirt_uv, skirt_uv)
	# East bevel (+X).
	_add_quad_flat(st, t2, t1, b1, b2, skirt_uv, skirt_uv, skirt_uv, skirt_uv)
	# West bevel (-X).
	_add_quad_flat(st, t0, t3, b3, b0, skirt_uv, skirt_uv, skirt_uv, skirt_uv)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _get_cap_rim_mesh(tile_size: float, half_inner: float, half_outer: float) -> Mesh:
	var key: String = "cap_rim_%d_%d_%d" % [
		int(round(tile_size * 1000.0)),
		int(round(half_inner * 1000.0)),
		int(round(half_outer * 1000.0)),
	]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	# Thin dark frame band around the cap perimeter at top surface height so each
	# grid cell reads crisply without obscuring the top texture.
	var hi: float = half_inner * tile_size
	var ho: float = half_outer * tile_size
	var h: float = CAP_RIM_HEIGHT
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# North strip (-Z).
	_add_quad_flat(st, Vector3(-ho, h, -ho), Vector3(ho, h, -ho), Vector3(ho, h, -hi), Vector3(-ho, h, -hi), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# South strip (+Z).
	_add_quad_flat(st, Vector3(-ho, h, hi), Vector3(ho, h, hi), Vector3(ho, h, ho), Vector3(-ho, h, ho), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# West strip (-X).
	_add_quad_flat(st, Vector3(-ho, h, -hi), Vector3(-hi, h, -hi), Vector3(-hi, h, hi), Vector3(-ho, h, hi), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# East strip (+X).
	_add_quad_flat(st, Vector3(hi, h, -hi), Vector3(ho, h, -hi), Vector3(ho, h, hi), Vector3(hi, h, hi), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _add_cap_rim(
	tile_root: Node3D,
	terrain_id: String,
	terrain_color: Color,
	base_h: float,
	tile_size: float,
	half_inner: float,
	half_outer: float,
	y_offset: float
) -> void:
	var palette: Dictionary = _get_strata_palette(terrain_id, terrain_color)
	var rim_col: Color = (palette["dark"] as Color).darkened(0.16)
	match terrain_id:
		"snow":
			rim_col = Color(0.44, 0.56, 0.73, 1.0)
		"ice":
			rim_col = Color(0.16, 0.38, 0.58, 1.0)
		"burning_forest":
			rim_col = Color(0.26, 0.12, 0.08, 1.0)
		"desert":
			rim_col = Color(0.46, 0.30, 0.18, 1.0)
		_:
			pass
	var rim_mat: StandardMaterial3D = _get_solid_material(
		"rim_%s_%s" % [terrain_id, rim_col.to_html(false)],
		rim_col,
		0.86,
		0.02
	)
	var rim_mesh: Mesh = _get_cap_rim_mesh(tile_size, half_inner, half_outer)
	var rim_inst: MeshInstance3D = _make_mesh_instance(
		"CapRim",
		rim_mesh,
		rim_mat,
		Vector3(0.0, base_h + y_offset, 0.0),
		Vector3.ONE,
		false
	)
	rim_inst.set_meta("rim_inner_extent", half_inner * tile_size)
	rim_inst.set_meta("rim_outer_extent", half_outer * tile_size)
	tile_root.add_child(rim_inst)


func _get_snow_pillow_mesh(tile_size: float) -> Mesh:
	var key: String = "snow_pillow_%d" % int(round(tile_size * 1000.0))
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	# 12-sided soft pillow cap: bottom ring matches beveled footprint, mid shoulder
	# rounds off, top plateau lands exactly on CAP_HEIGHT for consistent top-y.
	var segs: int = 12
	var ring_radii: PackedFloat32Array = PackedFloat32Array([0.492, 0.474, 0.412])
	var ring_ys: PackedFloat32Array = PackedFloat32Array([0.0, 0.046, CAP_HEIGHT])
	var rings: Array = []
	for r_idx: int in range(ring_radii.size()):
		var ring: Array[Vector3] = []
		var rr: float = ring_radii[r_idx] * tile_size
		var ry: float = ring_ys[r_idx]
		for i: int in range(segs):
			var ang: float = TAU * float(i) / float(segs)
			# Subtle deterministic scallop on lower rings for a wind-sculpted look.
			var scallop: float = 1.0 + (0.014 if r_idx < 2 else 0.0) * sin(ang * 3.0)
			ring.append(Vector3(cos(ang) * rr * scallop, ry, sin(ang) * rr * scallop))
		rings.append(ring)

	var center_top: Vector3 = Vector3(0.0, CAP_HEIGHT, 0.0)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inv_uv: float = 1.0 / maxf(0.001, tile_size * 0.985)

	for r_idx: int in range(rings.size() - 1):
		var lower: Array = rings[r_idx]
		var upper: Array = rings[r_idx + 1]
		for i: int in range(segs):
			var nxt: int = (i + 1) % segs
			var u_next: Vector3 = upper[nxt] as Vector3
			var u_cur: Vector3 = upper[i] as Vector3
			var l_cur: Vector3 = lower[i] as Vector3
			var l_next: Vector3 = lower[nxt] as Vector3
			# Planar top-down UVs continue the snow texture cleanly over the soft dome.
			_add_quad_flat(
				st,
				u_next, u_cur, l_cur, l_next,
				_pillow_uv(u_next, inv_uv), _pillow_uv(u_cur, inv_uv),
				_pillow_uv(l_cur, inv_uv), _pillow_uv(l_next, inv_uv)
			)

	var top_ring: Array = rings[rings.size() - 1]
	for i: int in range(segs):
		var nxt: int = (i + 1) % segs
		var tr_i: Vector3 = top_ring[i] as Vector3
		var tr_n: Vector3 = top_ring[nxt] as Vector3
		_add_tri_flat(
			st,
			center_top, tr_i, tr_n,
			_pillow_uv(center_top, inv_uv), _pillow_uv(tr_i, inv_uv), _pillow_uv(tr_n, inv_uv)
		)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _pillow_uv(p: Vector3, inv_uv: float) -> Vector2:
	return Vector2(clampf(0.5 + p.x * inv_uv, 0.02, 0.98), clampf(0.5 + p.z * inv_uv, 0.02, 0.98))


func _get_craggy_spire_mesh() -> Mesh:
	var key: String = "craggy_spire"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	var segs: int = 6
	var base_radii: PackedFloat32Array = PackedFloat32Array([1.00, 0.84, 1.08, 0.86, 1.04, 0.80])
	var mid_radii: PackedFloat32Array = PackedFloat32Array([0.52, 0.44, 0.56, 0.42, 0.50, 0.46])
	var base_ring: Array[Vector3] = []
	var mid_ring: Array[Vector3] = []

	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = a0 + 0.24
		base_ring.append(Vector3(cos(a0) * base_radii[i], 0.0, sin(a0) * base_radii[i]))
		mid_ring.append(Vector3(cos(a1) * mid_radii[i], 0.54, sin(a1) * mid_radii[i]))

	var apex: Vector3 = Vector3(0.05, 1.0, -0.04)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i: int in range(segs):
		var next: int = (i + 1) % segs
		# Lower crag facets (CW viewed from outside).
		_add_quad_flat(
			st,
			mid_ring[next], mid_ring[i], base_ring[i], base_ring[next],
			Vector2(0.0, 0.5), Vector2(1.0, 0.5), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		)
		# Upper peak facets (CW viewed from outside).
		_add_tri_flat(
			st,
			apex, mid_ring[i], mid_ring[next],
			Vector2(0.5, 0.0), Vector2(1.0, 0.5), Vector2(0.0, 0.5)
		)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _get_spire_cap_mesh() -> Mesh:
	var key: String = "craggy_spire_snow_cap"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	var segs: int = 6
	var mid_radii: PackedFloat32Array = PackedFloat32Array([0.52, 0.44, 0.56, 0.42, 0.50, 0.46])
	var skirt_y: PackedFloat32Array = PackedFloat32Array([0.68, 0.75, 0.65, 0.74, 0.67, 0.76])
	var apex: Vector3 = Vector3(0.05, 1.0, -0.04)
	var skirt_ring: Array[Vector3] = []

	for i: int in range(segs):
		var a1: float = TAU * float(i) / float(segs) + 0.24
		var mid_p: Vector3 = Vector3(cos(a1) * mid_radii[i], 0.54, sin(a1) * mid_radii[i])
		var t: float = clampf((skirt_y[i] - 0.54) / (1.0 - 0.54), 0.15, 0.75)
		skirt_ring.append(mid_p.lerp(apex, t))

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i: int in range(segs):
		var next: int = (i + 1) % segs
		_add_tri_flat(
			st,
			apex, skirt_ring[i], skirt_ring[next],
			Vector2(0.5, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)
		)

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _get_sand_dune_mesh() -> Mesh:
	var key: String = "sand_dune_ridge"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	# Low asymmetric sculpted crescent-like sand ridge resting on y = 0.
	var l_end: Vector3 = Vector3(-1.0, 0.0, 0.15)
	var r_end: Vector3 = Vector3(1.0, 0.0, -0.15)
	var crest_l: Vector3 = Vector3(-0.35, 0.92, -0.05)
	var crest_r: Vector3 = Vector3(0.38, 1.0, 0.06)
	var front_l: Vector3 = Vector3(-0.45, 0.0, 0.85)
	var front_r: Vector3 = Vector3(0.45, 0.0, 0.80)
	var back_l: Vector3 = Vector3(-0.42, 0.0, -0.78)
	var back_r: Vector3 = Vector3(0.42, 0.0, -0.82)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Front slope (+Z).
	_add_quad_flat(st, crest_l, crest_r, front_r, front_l, Vector2(0.2, 0.5), Vector2(0.8, 0.5), Vector2(0.8, 1.0), Vector2(0.2, 1.0))
	# Back slope (-Z).
	_add_quad_flat(st, crest_r, crest_l, back_l, back_r, Vector2(0.8, 0.5), Vector2(0.2, 0.5), Vector2(0.2, 0.0), Vector2(0.8, 0.0))
	# Left taper.
	_add_tri_flat(st, crest_l, front_l, l_end, Vector2(0.3, 0.5), Vector2(0.2, 1.0), Vector2(0.0, 0.5))
	_add_tri_flat(st, crest_l, l_end, back_l, Vector2(0.3, 0.5), Vector2(0.0, 0.5), Vector2(0.2, 0.0))
	# Right taper.
	_add_tri_flat(st, crest_r, r_end, front_r, Vector2(0.7, 0.5), Vector2(1.0, 0.5), Vector2(0.8, 1.0))
	_add_tri_flat(st, crest_r, back_r, r_end, Vector2(0.7, 0.5), Vector2(0.8, 0.0), Vector2(1.0, 0.5))

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _get_grass_tuft_mesh() -> Mesh:
	var key: String = "grass_tuft_3blade"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var blade_count: int = 3
	for i: int in range(blade_count):
		var ang: float = TAU * float(i) / float(blade_count) + 0.3
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var side: Vector3 = Vector3(-sin(ang), 0.0, cos(ang)) * 0.28
		var tip: Vector3 = dir * 0.55 + Vector3(0.0, 1.0, 0.0)
		var b_left: Vector3 = dir * 0.08 - side
		var b_right: Vector3 = dir * 0.08 + side
		_add_tri_flat(st, tip, b_right, b_left, Vector2(0.5, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


func _get_banner_pennant_mesh() -> Mesh:
	var key: String = "fort_banner_pennant"
	if _mesh_cache.has(key):
		return _mesh_cache[key] as Mesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Gently waving swallowtail heraldic pennant extending along +X.
	var tl: Vector3 = Vector3(0.0, 0.5, 0.0)
	var bl: Vector3 = Vector3(0.0, -0.5, 0.0)
	var tm: Vector3 = Vector3(0.55, 0.45, 0.16)
	var bm: Vector3 = Vector3(0.55, -0.45, 0.16)
	var tr: Vector3 = Vector3(1.0, 0.36, -0.05)
	var br: Vector3 = Vector3(1.0, -0.36, -0.05)
	var notch: Vector3 = Vector3(0.76, 0.0, 0.05)

	_add_quad_flat(st, tl, tm, bm, bl, Vector2(0.0, 0.0), Vector2(0.55, 0.0), Vector2(0.55, 1.0), Vector2(0.0, 1.0))
	_add_tri_flat(st, tm, tr, notch, Vector2(0.55, 0.0), Vector2(1.0, 0.0), Vector2(0.76, 0.5))
	_add_tri_flat(st, tm, notch, bm, Vector2(0.55, 0.0), Vector2(0.76, 0.5), Vector2(0.55, 1.0))
	_add_tri_flat(st, notch, br, bm, Vector2(0.76, 0.5), Vector2(1.0, 1.0), Vector2(0.55, 1.0))

	var mesh: ArrayMesh = st.commit()
	_mesh_cache[key] = mesh
	return mesh


static func _add_tri_flat(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2
) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.length_squared() > 0.000001:
		n = n.normalized()
	else:
		n = Vector3.UP
	st.set_normal(n)
	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(uv_b)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uv_c)
	st.add_vertex(c)


static func _add_quad_flat(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	uv_a: Vector2,
	uv_b: Vector2,
	uv_c: Vector2,
	uv_d: Vector2
) -> void:
	_add_tri_flat(st, a, b, c, uv_a, uv_b, uv_c)
	_add_tri_flat(st, a, c, d, uv_a, uv_c, uv_d)


# ==============================================================================
# Shared Cached Materials & Textures
# ==============================================================================

func _get_terrain_texture(terrain_id: String) -> Texture2D:
	if _tex_cache.has(terrain_id):
		return _tex_cache[terrain_id] as Texture2D

	var path: String = "res://assets/textures/terrain_%s.png" % terrain_id
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[terrain_id] = tex
	return tex


func _get_terrain_cap_material(terrain_id: String, terrain_color: Color) -> StandardMaterial3D:
	return _create_cached_terrain_cap_material(terrain_id, terrain_color, 0)


func _get_terrain_cap_material_variant(
	terrain_id: String,
	terrain_color: Color,
	tile_pos: Vector2i
) -> StandardMaterial3D:
	var variant: int = _hash_int(tile_pos, 777) % CAP_VARIANT_COUNT
	return _create_cached_terrain_cap_material(terrain_id, terrain_color, variant)


func _create_cached_terrain_cap_material(
	terrain_id: String,
	terrain_color: Color,
	variant: int
) -> StandardMaterial3D:
	var v: int = posmod(variant, CAP_VARIANT_COUNT)
	var key: String = "cap_%s_%s_v%d" % [terrain_id, terrain_color.to_html(false), v]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var factors: Vector3 = _variant_factors(v)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var tex: Texture2D = _get_terrain_texture(terrain_id)
	if tex != null:
		mat.albedo_texture = tex
		# Gently harmonize texture with biome color while preserving painterly brightness;
		# per-variant tint shifts keep large fields from looking uniform.
		var tex_tint: Color = Color.WHITE.lerp(terrain_color.lightened(0.25), 0.18)
		mat.albedo_color = _vary_color(tex_tint, lerpf(1.0, factors.x, 0.80), factors.y, factors.z)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		mat.albedo_color = _vary_color(terrain_color, factors.x, factors.y, factors.z)

	match terrain_id:
		"fort":
			mat.roughness = 0.80
			mat.metallic = 0.04
		"mountain":
			mat.roughness = 0.88
			mat.metallic = 0.02
		"desert":
			mat.roughness = 0.90
			mat.metallic = 0.0
		"road":
			mat.roughness = 0.86
			mat.metallic = 0.0
		"forest":
			mat.roughness = 0.88
			mat.metallic = 0.0
		"cracked_wall":
			mat.roughness = 0.86
			mat.metallic = 0.02
		"barricade":
			mat.roughness = 0.90
			mat.metallic = 0.0
			if tex == null:
				mat.albedo_color = _vary_color(terrain_color.darkened(0.20), factors.x, factors.y, factors.z)
		"rubble":
			mat.roughness = 0.92
			mat.metallic = 0.01
		"burning_forest":
			mat.roughness = 0.92
			mat.metallic = 0.0
			if tex == null:
				mat.albedo_color = _vary_color(Color(0.22, 0.14, 0.11, 1.0), factors.x, factors.y, factors.z)
			mat.emission_enabled = true
			mat.emission = Color(0.82, 0.25, 0.04, 1.0)
			mat.emission_energy_multiplier = 0.22
		"scorched_earth":
			mat.roughness = 0.95
			mat.metallic = 0.0
			if tex == null:
				mat.albedo_color = _vary_color(Color(0.22, 0.20, 0.19, 1.0), factors.x, factors.y, factors.z)
			mat.emission_enabled = true
			mat.emission = Color(0.62, 0.19, 0.03, 1.0)
			mat.emission_energy_multiplier = 0.08
		"snow":
			mat.roughness = 0.80
			mat.metallic = 0.0
			if tex == null:
				mat.albedo_color = _vary_color(Color(0.90, 0.95, 1.0, 1.0), factors.x * 0.6, factors.y * 0.5, factors.z * 0.4)
			mat.emission_enabled = true
			mat.emission = Color(0.58, 0.74, 0.96, 1.0)
			mat.emission_energy_multiplier = 0.05
		"ice":
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.07
			mat.metallic = 0.14
			mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			if tex == null:
				mat.albedo_color = _vary_color(Color(0.64, 0.86, 0.98, 0.86), factors.x, factors.y * 0.5, factors.z * 0.5)
			else:
				var ice_tint: Color = Color.WHITE.lerp(Color(0.72, 0.90, 1.0, 1.0), 0.35)
				var varied: Color = _vary_color(ice_tint, lerpf(1.0, factors.x, 0.7), factors.y * 0.6, factors.z * 0.5)
				mat.albedo_color = Color(varied.r, varied.g, varied.b, 0.86)
			mat.emission_enabled = true
			mat.emission = Color(0.28, 0.64, 0.96, 1.0)
			mat.emission_energy_multiplier = 0.18
		_:
			mat.roughness = 0.85
			mat.metallic = 0.0

	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_snow_cap_material(terrain_color: Color) -> StandardMaterial3D:
	return _create_cached_snow_cap_material(terrain_color, 0)


func _get_snow_cap_material_variant(terrain_color: Color, tile_pos: Vector2i) -> StandardMaterial3D:
	var variant: int = _hash_int(tile_pos, 1110) % CAP_VARIANT_COUNT
	return _create_cached_snow_cap_material(terrain_color, variant)


func _create_cached_snow_cap_material(terrain_color: Color, variant: int) -> StandardMaterial3D:
	var v: int = posmod(variant, CAP_VARIANT_COUNT)
	var key: String = "snow_cap_%s_v%d" % [terrain_color.to_html(false), v]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var factors: Vector3 = _variant_factors(v)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var tex: Texture2D = _get_terrain_texture("snow")
	var snow_col: Color = Color(0.84, 0.89, 0.95, 1.0).lerp(terrain_color.lightened(0.22), 0.15)
	var varied_snow: Color = _vary_color(snow_col, lerpf(1.0, factors.x, 0.75), factors.y * 0.8, factors.z * 0.5)
	if tex != null:
		mat.albedo_texture = tex
		mat.albedo_color = _vary_color(Color.WHITE.lerp(snow_col, 0.85), lerpf(1.0, factors.x, 0.85), factors.y * 0.7, factors.z * 0.45)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		mat.albedo_color = varied_snow
	mat.roughness = 0.78
	mat.metallic = 0.0
	mat.emission_enabled = false
	mat.emission = Color(0.56, 0.74, 0.96, 1.0)
	mat.emission_energy_multiplier = 0.0
	mat.rim_enabled = true
	mat.rim = 0.18
	mat.rim_tint = 0.45
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_ice_cap_material(terrain_color: Color) -> StandardMaterial3D:
	return _create_cached_ice_cap_material(terrain_color, 0)


func _get_ice_cap_material_variant(terrain_color: Color, tile_pos: Vector2i) -> StandardMaterial3D:
	var variant: int = _hash_int(tile_pos, 1311) % CAP_VARIANT_COUNT
	return _create_cached_ice_cap_material(terrain_color, variant)


func _create_cached_ice_cap_material(terrain_color: Color, variant: int) -> StandardMaterial3D:
	var v: int = posmod(variant, CAP_VARIANT_COUNT)
	var key: String = "ice_cap_%s_v%d" % [terrain_color.to_html(false), v]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var factors: Vector3 = _variant_factors(v)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var base_blue: Color = Color(0.60, 0.85, 0.98, 1.0).lerp(terrain_color.lightened(0.38), 0.18)
	var varied_blue: Color = _vary_color(base_blue, lerpf(1.0, factors.x, 0.70), factors.y * 0.6, factors.z * 0.55)
	var alpha_v: float = clampf(0.83 + float(v - 1) * 0.015, 0.78, 0.89)
	var tex: Texture2D = _get_terrain_texture("ice")
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var tex_tint: Color = Color.WHITE.lerp(base_blue.lightened(0.20), 0.42)
		var varied_tint: Color = _vary_color(tex_tint, lerpf(1.0, factors.x, 0.75), factors.y * 0.6, factors.z * 0.5)
		mat.albedo_color = Color(varied_tint.r, varied_tint.g, varied_tint.b, alpha_v)
	else:
		mat.albedo_color = Color(varied_blue.r, varied_blue.g, varied_blue.b, alpha_v)
	mat.roughness = 0.055 + float(v) * 0.008
	mat.metallic = 0.14
	mat.metallic_specular = 0.90
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.emission_enabled = true
	mat.emission = Color(0.24, 0.62, 0.96, 1.0)
	mat.emission_energy_multiplier = 0.16 + float(v) * 0.012
	mat.rim_enabled = true
	mat.rim = 0.40
	mat.rim_tint = 0.55
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_ice_shard_material() -> StandardMaterial3D:
	var key: String = "ice_shard_crystal"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.93, 1.0, 0.88)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.06
	mat.metallic = 0.12
	mat.metallic_specular = 0.88
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.emission_enabled = true
	mat.emission = Color(0.36, 0.74, 1.0, 1.0)
	mat.emission_energy_multiplier = 0.34
	mat.rim_enabled = true
	mat.rim = 0.32
	mat.rim_tint = 0.5
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_water_surface_material(terrain_color: Color) -> StandardMaterial3D:
	var key: String = "water_surface_%s" % terrain_color.to_html(false)
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tex: Texture2D = _get_terrain_texture("water")
	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var tint: Color = Color(0.80, 0.94, 1.0, 1.0).lerp(terrain_color.lightened(0.30), 0.25)
		mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.82)
	else:
		mat.albedo_color = Color(terrain_color.r, terrain_color.g, terrain_color.b, 0.82)

	mat.roughness = 0.07
	mat.metallic = 0.14
	mat.metallic_specular = 0.85
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.emission_enabled = true
	mat.emission = Color(0.16, 0.46, 0.68, 1.0)
	mat.emission_energy_multiplier = 0.10
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_bridge_plank_material(tone_idx: int, terrain_color: Color) -> StandardMaterial3D:
	var key: String = "bridge_plank_%d_%s" % [tone_idx, terrain_color.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var tex: Texture2D = _get_terrain_texture("bridge")
	var shade: float = 1.0
	if tone_idx == 1:
		shade = 0.92
	elif tone_idx == 2:
		shade = 1.06

	if tex != null:
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var base_tint: Color = Color.WHITE.lerp(terrain_color.lightened(0.28), 0.20)
		mat.albedo_color = Color(
			clampf(base_tint.r * shade, 0.0, 1.0),
			clampf(base_tint.g * shade, 0.0, 1.0),
			clampf(base_tint.b * shade, 0.0, 1.0),
			1.0
		)
	else:
		mat.albedo_color = Color(
			clampf(terrain_color.r * shade, 0.0, 1.0),
			clampf(terrain_color.g * shade, 0.0, 1.0),
			clampf(terrain_color.b * shade, 0.0, 1.0),
			1.0
		)

	mat.roughness = 0.82
	mat.metallic = 0.0
	_mat_cache[key] = mat
	return mat


func _get_solid_material(key: String, col: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_double_sided_material(key: String, col: Color, roughness: float) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_emissive_material(
	key: String,
	col: Color,
	emission_col: Color,
	energy: float
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = emission_col
	mat.emission_energy_multiplier = energy
	mat.resource_name = key
	_mat_cache[key] = mat
	return mat


func _get_strata_palette(terrain_id: String, terrain_color: Color) -> Dictionary:
	match terrain_id:
		"mountain":
			return {
				"dark": Color(0.25, 0.27, 0.30, 1.0),
				"mid": Color(0.39, 0.40, 0.43, 1.0),
				"lip": Color(0.50, 0.50, 0.52, 1.0),
			}
		"desert":
			return {
				"dark": Color(0.56, 0.36, 0.22, 1.0),
				"mid": Color(0.73, 0.52, 0.31, 1.0),
				"lip": Color(0.81, 0.64, 0.40, 1.0),
			}
		"fort":
			return {
				"dark": Color(0.30, 0.29, 0.28, 1.0),
				"mid": Color(0.45, 0.43, 0.40, 1.0),
				"lip": Color(0.57, 0.55, 0.50, 1.0),
			}
		"forest":
			return {
				"dark": Color(0.23, 0.19, 0.15, 1.0),
				"mid": Color(0.34, 0.28, 0.21, 1.0),
				"lip": Color(0.30, 0.37, 0.23, 1.0),
			}
		"road":
			return {
				"dark": Color(0.31, 0.25, 0.19, 1.0),
				"mid": Color(0.47, 0.38, 0.28, 1.0),
				"lip": Color(0.57, 0.50, 0.39, 1.0),
			}
		"plains":
			return {
				"dark": Color(0.27, 0.23, 0.19, 1.0),
				"mid": Color(0.40, 0.32, 0.24, 1.0),
				"lip": Color(0.38, 0.46, 0.28, 1.0),
			}
		"cracked_wall":
			return {
				"dark": Color(0.28, 0.27, 0.26, 1.0),
				"mid": Color(0.42, 0.40, 0.37, 1.0),
				"lip": Color(0.54, 0.51, 0.46, 1.0),
			}
		"barricade":
			return {
				"dark": Color(0.26, 0.20, 0.15, 1.0),
				"mid": Color(0.40, 0.31, 0.22, 1.0),
				"lip": Color(0.49, 0.39, 0.26, 1.0),
			}
		"rubble":
			return {
				"dark": Color(0.29, 0.28, 0.27, 1.0),
				"mid": Color(0.43, 0.41, 0.39, 1.0),
				"lip": Color(0.55, 0.52, 0.48, 1.0),
			}
		"burning_forest":
			return {
				"dark": Color(0.17, 0.13, 0.11, 1.0),
				"mid": Color(0.27, 0.19, 0.15, 1.0),
				"lip": Color(0.36, 0.20, 0.12, 1.0),
			}
		"scorched_earth":
			return {
				"dark": Color(0.15, 0.14, 0.14, 1.0),
				"mid": Color(0.24, 0.22, 0.21, 1.0),
				"lip": Color(0.32, 0.28, 0.26, 1.0),
			}
		"snow":
			return {
				"dark": Color(0.34, 0.42, 0.54, 1.0),
				"mid": Color(0.58, 0.68, 0.80, 1.0),
				"lip": Color(0.80, 0.87, 0.94, 1.0),
			}
		"ice":
			return {
				"dark": Color(0.20, 0.32, 0.46, 1.0),
				"mid": Color(0.35, 0.54, 0.70, 1.0),
				"lip": Color(0.62, 0.80, 0.92, 1.0),
			}
		_:
			return {
				"dark": terrain_color.darkened(0.58),
				"mid": terrain_color.darkened(0.38),
				"lip": terrain_color.darkened(0.22),
			}


# ==============================================================================
# Node & Deterministic Hash Helpers
# ==============================================================================

static func _make_mesh_instance(
	node_name: String,
	mesh: Mesh,
	mat: Material,
	pos: Vector3,
	scl: Vector3,
	cast_shadows: bool
) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = pos
	inst.scale = scl
	inst.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadows
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return inst


static func _corner_vector(idx: int) -> Vector2:
	match idx % 4:
		0:
			return Vector2(-1.0, -1.0)
		1:
			return Vector2(1.0, -1.0)
		2:
			return Vector2(1.0, 1.0)
		_:
			return Vector2(-1.0, 1.0)


static func _hash_int(tile_pos: Vector2i, salt: int = 0) -> int:
	var h: int = (tile_pos.x * 73856093) ^ (tile_pos.y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


static func _hash_float(tile_pos: Vector2i, salt: int = 0) -> float:
	return float(_hash_int(tile_pos, salt) % 10000) / 10000.0


## Deterministic variant factors: x = brightness, y = hue shift, z = saturation shift.
static func _variant_factors(variant: int) -> Vector3:
	match posmod(variant, CAP_VARIANT_COUNT):
		1:
			return Vector3(0.955, 0.012, -0.03)
		2:
			return Vector3(1.045, -0.014, 0.035)
		3:
			return Vector3(0.915, 0.020, 0.065)
		_:
			return Vector3(1.0, 0.0, 0.0)


static func _vary_color(base: Color, brightness: float, hue_shift: float, sat_shift: float) -> Color:
	var h: float = fposmod(base.h + hue_shift, 1.0)
	var s: float = clampf(base.s + sat_shift, 0.0, 1.0)
	var v: float = clampf(base.v * brightness, 0.0, 1.0)
	return Color.from_hsv(h, s, v, base.a)


static func _pick3(idx: int, c0: Color, c1: Color, c2: Color) -> Color:
	match posmod(idx, 3):
		1:
			return c1
		2:
			return c2
		_:
			return c0
