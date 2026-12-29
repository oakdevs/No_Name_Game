extends RefCounted
## Headless regression tests for the 2.5D diorama map visual upgrade:
## deterministic terrain cap variants, richer biome props, grounded cursor/path/
## overlays, lighting/tonemap moods, and bounded material/node budgets.

const BOARD_MAX_DESCENDANTS: int = 25000
const MAX_TERRAIN_CAP_MATERIALS: int = 64
const MOOD_REQUIRED_KEYS: PackedStringArray = [
	"sun_color",
	"sun_energy",
	"fill_color",
	"fill_energy",
	"sky_top",
	"sky_horizon",
	"ground_bottom",
	"ground_horizon",
	"ambient_color",
	"ambient_energy",
	"fog_enabled",
	"fog_color",
	"fog_density",
	"exposure",
]


func run_tests(t: TestContext) -> void:
	t.run_case("board_view_map_visuals_material_cache_and_node_budget", func() -> void:
		_test_board_map_visuals_budget(t)
	)
	t.run_case("cursor_path_overlays_grounded_idempotent_and_ordered", func() -> void:
		_test_cursor_path_overlays(t)
	)
	t.run_case("terrain_props_richness_variants_and_top_y_contract", func() -> void:
		_test_terrain_props_richness_and_contracts(t)
	)
	t.run_case("lighting_and_biome_moods_finite", func() -> void:
		_test_lighting_and_moods(t)
	)
	t.run_case("terrain_props_glb_loader_cache_and_fallback", func() -> void:
		_test_terrain_props_glb_loader_and_fallback(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must load all packs with 0 errors")
	return reg


func _count_descendants(node: Node, include_self: bool = false) -> int:
	if node == null:
		return 0
	var total: int = 1 if include_self else 0
	for child: Node in node.get_children():
		total += 1 + _count_descendants(child, true)
	return total


func _color_finite(c: Color) -> bool:
	return is_finite(c.r) and is_finite(c.g) and is_finite(c.b) and is_finite(c.a)


func _is_cap_material_key(key: String) -> bool:
	return key.begins_with("cap_") or key.begins_with("snow_cap_") or key.begins_with("ice_cap_")


func _largest_map_id(reg: DataRegistry) -> String:
	var best_id: String = ""
	var best_area: int = -1
	for map_id: String in reg.list_ids("maps"):
		var md: MapDef = reg.get_map_def(map_id)
		if md == null:
			continue
		var area: int = md.width * md.height
		if area > best_area:
			best_area = area
			best_id = map_id
	return best_id


func _test_board_map_visuals_budget(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var map_id: String = "glacier_keep"
	if reg.get_map_def(map_id) == null:
		map_id = _largest_map_id(reg)
	t.assert_true(reg.get_map_def(map_id) != null, "A 24x18 stress map should be registered (got '%s')" % map_id)

	var board: BoardView = BoardView.new()
	board.name = "MapVisualUpgradeBoardView"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()

	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, 4242)
	board.build_from_state(state)

	var tile_total: int = state.grid.width * state.grid.height
	t.assert_eq(board._tiles_root.get_child_count(), tile_total, "BoardView should build one tile node per grid cell")
	var descendants: int = _count_descendants(board)
	t.assert_gt(float(descendants), 0.0, "BoardView must construct tile rig and descendants")
	t.assert_lt(
		float(descendants),
		float(BOARD_MAX_DESCENDANTS),
		"BoardView descendants on '%s' (%dx%d) must stay under %d (got %d)" % [
			map_id, state.grid.width, state.grid.height, BOARD_MAX_DESCENDANTS, descendants
		]
	)

	var cap_rim_tiles: int = 0
	var props_tiles: int = 0
	var plinth_foot_tiles: int = 0
	var cap_tiles: int = 0
	for tile_child: Node in board._tiles_root.get_children():
		var tile_node: Node3D = tile_child as Node3D
		if tile_node == null:
			continue
		if tile_node.get_node_or_null("CapRim") != null:
			cap_rim_tiles += 1
		if tile_node.get_node_or_null("PlinthFoot") != null:
			plinth_foot_tiles += 1
		if tile_node.get_node_or_null(TerrainProps.PROPS_NODE_NAME) != null:
			props_tiles += 1
		if (
			tile_node.get_node_or_null("TopCap") != null
			or tile_node.get_node_or_null("SnowCap") != null
			or tile_node.get_node_or_null("IceTopCap") != null
			or tile_node.get_node_or_null("WaterSurface") != null
			or tile_node.get_node_or_null("ChannelWater") != null
			or tile_node.get_node_or_null("DeckPlank_0") != null
		):
			cap_tiles += 1
	t.assert_eq(cap_tiles, tile_total, "Every tile should expose a readable top cap or surface")
	t.assert_gt(float(cap_rim_tiles), 0.0, "Tiles should include crisp CapRim edge frames")
	t.assert_gt(float(plinth_foot_tiles), 0.0, "Flat tiles should include grounded PlinthFoot base bands")
	t.assert_gt(float(props_tiles), float(tile_total) * 0.25, "Biome props should populate a healthy share of tiles")

	var cap_material_keys: int = 0
	for key: Variant in board._terrain_props._mat_cache.keys():
		if _is_cap_material_key(String(key)):
			cap_material_keys += 1
	t.assert_gt(float(cap_material_keys), 0.0, "Terrain cap materials should be cached")
	t.assert_lte(
		float(cap_material_keys),
		float(MAX_TERRAIN_CAP_MATERIALS),
		"Terrain cap material variant cache must stay bounded (got %d)" % cap_material_keys
	)

	# Rebuilds must remain stable and stay under the descendant guard.
	board.build_from_state(state)
	var rebuild_a: int = _count_descendants(board)
	board.build_from_state(state)
	var rebuild_b: int = _count_descendants(board)
	t.assert_eq(rebuild_a, rebuild_b, "Repeated BoardView builds must keep descendant count stable")
	t.assert_lt(float(rebuild_b), float(BOARD_MAX_DESCENDANTS), "Post-rebuild descendants must remain under guard")

	var parent: Node = board.get_parent()
	if parent != null:
		parent.remove_child(board)
	board.free()


func _test_cursor_path_overlays(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var board: BoardView = BoardView.new()
	board.name = "MapVisualUpgradeOverlayBoard"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()
	board.build_from_state(state)

	# --- Grounded layering / ordering invariants ---
	t.assert_true(BoardView.FOG_Y_OFFSET < BoardView.PATH_Y_OFFSET, "Fog must sit below grounded path preview")
	t.assert_true(BoardView.PATH_Y_OFFSET <= 0.02, "Path preview offset must hug the terrain top")
	t.assert_true(BoardView.PATH_Y_OFFSET < BoardView.DANGER_Y_OFFSET, "Path preview sits below danger overlay")
	t.assert_true(BoardView.DANGER_Y_OFFSET < BoardView.MOVE_Y_OFFSET, "Danger overlay sits below move overlay")
	t.assert_true(BoardView.MOVE_Y_OFFSET < BoardView.ATTACK_Y_OFFSET, "Move overlay sits below attack overlay")
	t.assert_true(BoardView.ATTACK_Y_OFFSET <= BoardView.TERRAIN_TARGET_Y_OFFSET, "Terrain target overlay sits on top")
	t.assert_true(BoardView.CURSOR_Y_OFFSET <= 0.02, "Cursor root must sit flush on the tile top")

	t.assert_lt(
		float(board._fog_unrevealed_mat.render_priority),
		float(board._danger_overlay_mat.render_priority),
		"Fog render priority must stay below danger overlay"
	)
	t.assert_lt(
		float(board._danger_overlay_mat.render_priority),
		float(board._move_overlay_mat.render_priority),
		"Danger overlay priority must stay below move overlay"
	)
	t.assert_lt(
		float(board._move_overlay_mat.render_priority),
		float(board._attack_overlay_mat.render_priority),
		"Move overlay priority must stay below attack overlay"
	)
	t.assert_gte(
		float(board._path_gold_mat.render_priority),
		float(board._attack_overlay_mat.render_priority),
		"Path preview should render above tactical fills"
	)
	t.assert_gt(
		float(board._cursor_mat.render_priority),
		float(board._path_gold_mat.render_priority),
		"Cursor brackets should render above path preview"
	)

	# --- Cursor anchored: small bob, crisp rim, brackets present ---
	var cursor_tile: Vector2i = Vector2i(3, 3)
	board.set_cursor_tile(cursor_tile)
	t.assert_true(board._cursor_root.visible, "Cursor root should be visible on a valid tile")
	t.assert_not_null(board._cursor_frame, "Cursor frame should exist")
	t.assert_not_null(board._cursor_mat, "Cursor gold material should exist")
	var cursor_surface: Vector3 = board.get_tile_surface_world_pos(cursor_tile)
	t.assert_true(
		absf(board._cursor_root.position.y - (cursor_surface.y + BoardView.CURSOR_Y_OFFSET)) < 0.002,
		"Cursor root should sit flush on tile top"
	)
	t.assert_not_null(board._cursor_frame.get_node_or_null("CursorInnerRim"), "Cursor should have crisp inner rim")
	t.assert_null(board._cursor_frame.get_node_or_null("CursorInnerGlow"), "Old hazy cursor glow plane should be gone")
	var bracket_count: int = 0
	for child: Node in board._cursor_frame.get_children():
		if String(child.name).begins_with("CornerX_") or String(child.name).begins_with("CornerZ_"):
			bracket_count += 1
	t.assert_eq(bracket_count, 8, "Cursor should keep 4 corner L-brackets (8 boxes)")
	t.assert_lte(BoardView.CURSOR_BOB_AMPLITUDE, 0.008, "Cursor bob amplitude must stay anchored/tiny")

	var max_abs_bob: float = 0.0
	for _i: int in range(120):
		board._process(0.037)
		if board._cursor_frame != null:
			max_abs_bob = maxf(max_abs_bob, absf(board._cursor_frame.position.y))
	t.assert_lte(max_abs_bob, 0.02, "Cursor vertical bob must stay <= 0.02 (got %.4f)" % max_abs_bob)
	t.assert_lte(
		max_abs_bob,
		BoardView.CURSOR_BOB_AMPLITUDE + 0.0005,
		"Cursor frame bob must respect CURSOR_BOB_AMPLITUDE"
	)

	# --- Path preview: grounded flat markers, cached, re-anchored on rebuild ---
	var path_tiles: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	board.set_move_path_preview(path_tiles)
	var path_child_count: int = board._path_preview_root.get_child_count()
	t.assert_gt(float(path_child_count), 0.0, "Path preview should create grounded nodes")
	t.assert_lte(float(path_child_count), 32.0, "Path preview node count must stay modest")
	var node_1: Node3D = board._path_preview_root.get_node_or_null("PathNode_1") as Node3D
	t.assert_not_null(node_1, "Path preview must keep PathNode_1 route disc")
	if node_1 != null:
		var tile_1_surface: float = board.get_tile_surface_world_pos(path_tiles[1]).y
		t.assert_true(
			absf(node_1.position.y - (tile_1_surface + BoardView.PATH_Y_OFFSET)) < 0.002,
			"PathNode_1 must anchor to tile surface + PATH_Y_OFFSET"
		)
	t.assert_not_null(board._path_preview_root.get_node_or_null("PathDestRing"), "Path should draw destination ring")
	t.assert_not_null(board._path_preview_root.get_node_or_null("PathEndChevron"), "Path should draw flat arrowhead")

	var checked_nodes: int = 0
	var max_path_offset: float = -INF
	for child: Node in board._path_preview_root.get_children():
		var n3: Node3D = child as Node3D
		t.assert_not_null(n3, "Path preview children must be Node3D markers")
		if n3 == null:
			continue
		checked_nodes += 1
		t.assert_true(n3.has_meta("surface_y"), "Path marker '%s' should record its anchor surface_y" % n3.name)
		var sy: float = float(n3.get_meta("surface_y", 0.0))
		var offset: float = n3.position.y - sy
		max_path_offset = maxf(max_path_offset, offset)
		t.assert_gte(offset, 0.0, "Path marker '%s' must not sink below tile top" % n3.name)
		t.assert_lte(offset, 0.03, "Path marker '%s' must hug terrain (offset %.3f)" % [n3.name, offset])
	t.assert_eq(checked_nodes, path_child_count, "Every path preview child should be validated")
	t.assert_lte(max_path_offset, 0.03, "All path preview nodes must sit <= 0.03 above their tile surface")

	# Same-tile caching stays idempotent.
	var first_child_ref: Node = board._path_preview_root.get_child(0)
	var path_copy: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	board.set_move_path_preview(path_copy)
	t.assert_eq(board._path_preview_root.get_child_count(), path_child_count, "Identical path must keep child count stable")
	t.assert_eq(board._path_preview_root.get_child(0), first_child_ref, "Identical path must early-return without rebuilding")

	# Elevation step rebuild re-anchors all markers on the raised tile (no float straddling).
	var rebuilt_tile: Vector2i = path_tiles[1]
	var new_elev: float = state.grid.get_elevation(rebuilt_tile) + 1.25
	t.assert_true(state.grid.set_tile_terrain(rebuilt_tile, "road", new_elev), "Should be able to raise crossed tile")
	board.sync_tiles_from_state(state)
	var rebuilt_surface: float = board.get_tile_surface_world_pos(rebuilt_tile).y
	var node_1_after: Node3D = board._path_preview_root.get_node_or_null("PathNode_1") as Node3D
	t.assert_not_null(node_1_after, "PathNode_1 must exist after elevation rebuild")
	if node_1_after != null:
		t.assert_true(
			absf(node_1_after.position.y - (rebuilt_surface + BoardView.PATH_Y_OFFSET)) < 0.002,
			"PathNode_1 must re-anchor after elevation rebuild"
		)
	var rebuilt_markers: int = 0
	for child: Node in board._path_preview_root.get_children():
		var n3: Node3D = child as Node3D
		if n3 == null or not n3.has_meta("path_tile"):
			continue
		if (n3.get_meta("path_tile") as Vector2i) != rebuilt_tile:
			continue
		rebuilt_markers += 1
		var sy: float = float(n3.get_meta("surface_y", 0.0))
		t.assert_true(
			absf(sy - rebuilt_surface) < 0.002,
			"Path marker '%s' must re-anchor to raised tile surface" % n3.name
		)
		t.assert_lte(n3.position.y - sy, 0.03, "Re-anchored path marker '%s' must hug raised tile" % n3.name)
	t.assert_gt(float(rebuilt_markers), 0.0, "Raised crossed tile should own re-anchored path markers")

	# --- Overlay texture crispness + fill behavior + fog ordering preserved ---
	var overlay_tex: ImageTexture = BoardView._create_overlay_tile_texture()
	t.assert_not_null(overlay_tex, "Overlay tile texture should build")
	if overlay_tex != null:
		t.assert_eq(overlay_tex.get_width(), 64, "Overlay tile texture should be 64x64")
		var img: Image = overlay_tex.get_image()
		var border_px: Color = img.get_pixel(0, 0)
		var center_px: Color = img.get_pixel(32, 32)
		t.assert_gte(border_px.a, 0.95, "Overlay outer border must be crisp/opaque")
		t.assert_lt(center_px.a, border_px.a * 0.7, "Overlay interior must stay light so terrain textures read")

	var move_tiles: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1)]
	board.set_move_overlay(move_tiles)
	var move_node: Node3D = board._move_overlay_root.get_node_or_null("MoveTile_3_1") as Node3D
	t.assert_not_null(move_node, "Move overlay should render refreshed tile on raised ground")
	if move_node != null:
		t.assert_true(
			absf(move_node.position.y - (rebuilt_surface + BoardView.MOVE_Y_OFFSET)) < 0.002,
			"Move overlay must sit at raised tile surface + MOVE_Y_OFFSET"
		)

	var fog_visible: Array[Vector2i] = [Vector2i(3, 1)]
	var fog_explored: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]
	board.set_fog_visibility(fog_visible, fog_explored, true)
	t.assert_true(board.is_fog_enabled(), "Fog enabled state should be preserved")
	t.assert_eq(board.get_fog_visible_tiles(), fog_visible, "Fog visible getter should be preserved")
	t.assert_eq(board.get_fog_explored_tiles(), fog_explored, "Fog explored getter should be preserved")
	t.assert_gt(float(board.get_fog_overlay_child_count()), 0.0, "Fog overlay meshes should render below action overlays")
	board.clear_action_overlays()
	t.assert_true(board.is_fog_enabled(), "clear_action_overlays must preserve fog")
	t.assert_gt(float(board.get_fog_overlay_child_count()), 0.0, "clear_action_overlays must preserve fog overlay nodes")
	t.assert_eq(board._path_preview_root.get_child_count(), 0, "clear_action_overlays must clear grounded path preview")
	board.set_fog_visibility([], [], false)
	t.assert_false(board.is_fog_enabled(), "Disabling fog should clear enabled state")
	t.assert_eq(board.get_fog_overlay_child_count(), 0, "Disabling fog must clear fog overlay nodes")

	var parent: Node = board.get_parent()
	if parent != null:
		parent.remove_child(board)
	board.free()


func _make_synthetic_def(id: String) -> TerrainDef:
	var def: TerrainDef = TerrainDef.new()
	def.id = id
	def.name = id.capitalize()
	match id:
		"plains":
			def.color = "#6b8f4f"
		"forest":
			def.color = "#406b38"
		"desert":
			def.color = "#ccA86b"
		"snow":
			def.color = "#dfe9f5"
		"ice":
			def.color = "#9fd5f2"
		"water":
			def.color = "#2e6ea6"
		"road":
			def.color = "#8c7d69"
		_:
			def.color = "#887866"
	return def


func _probe_terrain_props(
	t: TestContext,
	props: TerrainProps,
	terrain_id: String,
	grid_size: int = 8
) -> Dictionary:
	var def: TerrainDef = _make_synthetic_def(terrain_id)
	var roots: Array[Node3D] = []
	var prop_tiles: int = 0
	var clump_tiles: int = 0
	var undergrowth_tiles: int = 0
	var prefix_set: Dictionary = {}
	for y: int in range(grid_size):
		for x: int in range(grid_size):
			var root: Node3D = props.build_tile_node(Vector2i(x, y), def, 0.0, 1.0, true)
			roots.append(root)
			var props_root: Node = root.get_node_or_null(TerrainProps.PROPS_NODE_NAME)
			if props_root != null and props_root.get_child_count() > 0:
				prop_tiles += 1
				if props_root.get_child_count() >= 2:
					clump_tiles += 1
				var has_undergrowth: bool = false
				for c: Node in props_root.get_children():
					var nm: String = String(c.name)
					if nm.begins_with("Bush") or nm == "MossRock_1":
						has_undergrowth = true
					var stem: String = nm
					var underscore: int = nm.find("_")
					if underscore > 0:
						stem = nm.substr(0, underscore)
					prefix_set[stem] = true
				if has_undergrowth:
					undergrowth_tiles += 1
	var total: int = grid_size * grid_size
	var result: Dictionary = {
		"coverage": float(prop_tiles) / float(total),
		"clump_coverage": float(clump_tiles) / float(total),
		"undergrowth_coverage": float(undergrowth_tiles) / float(total),
		"prefixes": prefix_set,
	}
	for root: Node3D in roots:
		if is_instance_valid(root):
			root.free()
	return result


func _test_terrain_props_richness_and_contracts(t: TestContext) -> void:
	var props: TerrainProps = TerrainProps.new()

	# --- Exact top-y contract across terrain kinds and elevations ---
	var elevations: Array[float] = [-0.5, 0.0, 0.35, 1.2]
	var contract_terrains: Array[String] = [
		"plains", "forest", "mountain", "road", "water", "bridge", "snow", "ice", "mystery_unknown_terrain"
	]
	for terrain_id: String in contract_terrains:
		var def: TerrainDef = _make_synthetic_def(terrain_id)
		for elev: float in elevations:
			var base_h: float = maxf(TerrainProps.MIN_BASE_HEIGHT, TerrainProps.BASE_HEIGHT_OFFSET + elev * TerrainProps.ELEVATION_SCALE)
			var expected: float = base_h + (TerrainProps.WATER_SURFACE_OFFSET if terrain_id == "water" else TerrainProps.CAP_HEIGHT)
			var top_y: float = TerrainProps.compute_tile_top_y(terrain_id, elev)
			t.assert_true(
				absf(top_y - expected) < 0.00001,
				"compute_tile_top_y('%s', %.2f) must stay exact (got %.4f expected %.4f)" % [terrain_id, elev, top_y, expected]
			)
			var root: Node3D = props.build_tile_node(Vector2i(1, 1), def, elev, 1.0, true)
			t.assert_true(
				absf(float(root.get_meta("top_y", -99.0)) - top_y) < 0.0001,
				"Tile meta top_y must equal compute_tile_top_y for '%s'" % terrain_id
			)
			t.assert_gt(float(root.get_child_count()), 0.0, "Tile '%s' should build geometry" % terrain_id)
			match terrain_id:
				"snow":
					t.assert_not_null(root.get_node_or_null("SnowCap"), "Snow tile keeps SnowCap")
					t.assert_not_null(root.get_node_or_null("CapRim"), "Snow tile adds crisp CapRim")
				"ice":
					t.assert_not_null(root.get_node_or_null("IceTopCap"), "Ice tile keeps IceTopCap")
					t.assert_not_null(root.get_node_or_null("CapRim"), "Ice tile adds crisp CapRim")
				"water":
					t.assert_not_null(root.get_node_or_null("WaterSurface"), "Water tile keeps WaterSurface")
				"bridge":
					t.assert_not_null(root.get_node_or_null("DeckPlank_0"), "Bridge tile keeps timber deck planks")
				_:
					t.assert_not_null(root.get_node_or_null("TopCap"), "Standard tile keeps TopCap")
					t.assert_not_null(root.get_node_or_null("CapRim"), "Standard tile adds crisp CapRim")
			if terrain_id == "plains" and elev <= 0.0:
				t.assert_not_null(root.get_node_or_null("PlinthFoot"), "Low flat column should add a base plinth foot")
			root.free()

	# Unknown terrain fallback with props should remain graceful.
	var unknown_def: TerrainDef = _make_synthetic_def("mystery_unknown_terrain")
	var unknown_root: Node3D = props.build_tile_node(Vector2i(2, 2), unknown_def, 0.4, 1.0, true)
	t.assert_not_null(unknown_root, "Unknown terrain fallback should build")
	t.assert_eq(String(unknown_root.get_meta("terrain_id", "")), "mystery_unknown_terrain")
	t.assert_not_null(unknown_root.get_node_or_null("TopCap"), "Unknown terrain fallback should keep TopCap")
	t.assert_gt(float(unknown_root.get_child_count()), 1.0, "Unknown terrain fallback should build cap + strata")
	unknown_root.free()

	# --- Deterministic cap variant cache bounded (<= 4 variants per terrain) ---
	var plains_def: TerrainDef = _make_synthetic_def("plains")
	var variant_mats: Dictionary = {}
	var roots_plains: Array[Node3D] = []
	for y: int in range(8):
		for x: int in range(8):
			var r: Node3D = props.build_tile_node(Vector2i(x, y), plains_def, 0.0, 1.0, true)
			roots_plains.append(r)
			var cap: MeshInstance3D = r.get_node_or_null("TopCap") as MeshInstance3D
			if cap != null and cap.material_override != null:
				variant_mats[cap.material_override] = true
	t.assert_gte(float(variant_mats.size()), 2.0, "Plains top caps should use multiple deterministic material variants")
	t.assert_lte(float(variant_mats.size()), 4.0, "Plains should cap at 4 deterministic material variants")
	var plains_keys: int = 0
	for key: Variant in props._mat_cache.keys():
		var ks: String = String(key)
		if ks.begins_with("cap_plains_") or ks.begins_with("cap_rim_plains_"):
			plains_keys += 1
	t.assert_lte(float(plains_keys), 4.0, "Plains terrain cap material cache must stay <= 4 variants")

	# Determinism: same tile position rebuilds identical cap variant + child structure.
	var det_a: Node3D = props.build_tile_node(Vector2i(3, 3), plains_def, 0.0, 1.0, true)
	var det_b: Node3D = props.build_tile_node(Vector2i(3, 3), plains_def, 0.0, 1.0, true)
	var cap_a: MeshInstance3D = det_a.get_node_or_null("TopCap") as MeshInstance3D
	var cap_b: MeshInstance3D = det_b.get_node_or_null("TopCap") as MeshInstance3D
	t.assert_eq(det_a.get_child_count(), det_b.get_child_count(), "Deterministic tile build must have stable child count")
	if cap_a != null and cap_b != null:
		t.assert_eq(cap_a.material_override, cap_b.material_override, "Same tile position must reuse deterministic cap variant")
		var cap_mat: StandardMaterial3D = cap_a.material_override as StandardMaterial3D
		if cap_mat != null and cap_mat.albedo_texture != null:
			t.assert_eq(
				cap_mat.texture_filter,
				BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
				"Textured terrain caps should use anisotropic mipmapped filtering"
			)
	det_b.free()
	det_a.free()
	for r: Node3D in roots_plains:
		if is_instance_valid(r):
			r.free()

	# Snow / ice caps should use terrain textures when present and keep glossy ice.
	var snow_root: Node3D = props.build_tile_node(Vector2i(0, 0), _make_synthetic_def("snow"), 0.0, 1.0, true)
	var snow_cap: MeshInstance3D = snow_root.get_node_or_null("SnowCap") as MeshInstance3D
	t.assert_not_null(snow_cap, "Snow cap node should exist")
	if snow_cap != null:
		var snow_mat: StandardMaterial3D = snow_cap.material_override as StandardMaterial3D
		t.assert_not_null(snow_mat, "Snow cap must use StandardMaterial3D")
		if snow_mat != null:
			var snow_tex: Texture2D = props._get_terrain_texture("snow")
			if snow_tex != null:
				t.assert_eq(snow_mat.albedo_texture, snow_tex, "Snow cap should use terrain_snow texture when present")
				t.assert_eq(
					snow_mat.texture_filter,
					BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
					"Snow cap should use anisotropic mipmapped filtering"
				)
			t.assert_true(
				(not snow_mat.emission_enabled) or snow_mat.emission_energy_multiplier <= 0.008,
				"Snow cap emission must stay disabled/near-zero to prevent white-out"
			)
			t.assert_true(
				snow_mat.albedo_color.r < 0.98 and snow_mat.albedo_color.b >= snow_mat.albedo_color.r,
				"Snow cap albedo should keep a cool non-white tint"
			)
	snow_root.free()

	var ice_root: Node3D = props.build_tile_node(Vector2i(0, 0), _make_synthetic_def("ice"), 0.0, 1.0, true)
	var ice_cap: MeshInstance3D = ice_root.get_node_or_null("IceTopCap") as MeshInstance3D
	t.assert_not_null(ice_cap, "Ice cap node should exist")
	if ice_cap != null:
		var ice_mat: StandardMaterial3D = ice_cap.material_override as StandardMaterial3D
		t.assert_not_null(ice_mat, "Ice cap must use StandardMaterial3D")
		if ice_mat != null:
			t.assert_eq(ice_mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "Ice cap stays translucent")
			t.assert_lt(ice_mat.roughness, 0.2, "Ice cap stays glossy")
			var ice_tex: Texture2D = props._get_terrain_texture("ice")
			if ice_tex != null:
				t.assert_eq(ice_mat.albedo_texture, ice_tex, "Ice cap should use terrain_ice texture when present")
				t.assert_eq(
					ice_mat.texture_filter,
					BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
					"Ice cap should use anisotropic mipmapped filtering"
				)
	ice_root.free()

	# --- Prop richness sanity for key biomes ---
	var plains_info: Dictionary = _probe_terrain_props(t, props, "plains")
	var plains_cov: float = float(plains_info.get("coverage", 0.0))
	t.assert_gte(plains_cov, 0.38, "Plains prop coverage should be restored (~45-55%%, got %.2f)" % plains_cov)
	t.assert_lte(plains_cov, 0.68, "Plains prop coverage should stay moderate (got %.2f)" % plains_cov)
	t.assert_gt(float(plains_info.get("clump_coverage", 0.0)), 0.0, "Plains should add richer multi-part clumps")
	var plains_prefixes: Dictionary = plains_info.get("prefixes", {}) as Dictionary
	t.assert_true(plains_prefixes.has("GrassTuft"), "Plains should include grass tufts")
	t.assert_true(plains_prefixes.has("Wildflower"), "Plains should include wildflowers")
	t.assert_true(plains_prefixes.has("FieldPebble"), "Plains should include field pebbles")

	var forest_info: Dictionary = _probe_terrain_props(t, props, "forest")
	var forest_prefixes: Dictionary = forest_info.get("prefixes", {}) as Dictionary
	t.assert_gte(float(forest_info.get("coverage", 0.0)), 0.95, "Forest tiles should all carry tree props")
	t.assert_gte(float(forest_info.get("undergrowth_coverage", 0.0)), 0.55, "Forest undergrowth should enrich ~70-80%% of tiles")
	t.assert_true(forest_prefixes.has("Pine"), "Forest should contain pines")
	t.assert_true(forest_prefixes.has("Oak"), "Forest should contain oaks")
	t.assert_true(forest_prefixes.has("Bush"), "Forest should contain leafy bushes/undergrowth")

	var desert_info: Dictionary = _probe_terrain_props(t, props, "desert")
	var desert_cov: float = float(desert_info.get("coverage", 0.0))
	t.assert_gte(desert_cov, 0.36, "Desert prop coverage should be restored (~45-50%%, got %.2f)" % desert_cov)
	t.assert_lte(desert_cov, 0.62, "Desert prop coverage should stay moderate (got %.2f)" % desert_cov)
	var desert_prefixes: Dictionary = desert_info.get("prefixes", {}) as Dictionary
	t.assert_true(desert_prefixes.has("SandDuneRidge"), "Desert should include dunes")
	t.assert_true(desert_prefixes.has("DesertScrub"), "Desert should include scrub")
	t.assert_true(desert_prefixes.has("SaguaroCactus"), "Desert should include cacti")

	var snow_info: Dictionary = _probe_terrain_props(t, props, "snow")
	var snow_cov: float = float(snow_info.get("coverage", 0.0))
	t.assert_gte(snow_cov, 0.42, "Snow prop coverage should be richer (got %.2f)" % snow_cov)
	t.assert_lte(snow_cov, 0.72, "Snow prop coverage should stay moderate (got %.2f)" % snow_cov)
	var snow_prefixes: Dictionary = snow_info.get("prefixes", {}) as Dictionary
	t.assert_true(snow_prefixes.has("SnowDrift"), "Snow should include drifts")
	t.assert_true(snow_prefixes.has("SnowPine"), "Snow should include snow-laden pines")
	t.assert_gte(float(snow_prefixes.size()), 3.0, "Snow tiles should showcase varied prop families")

	var ice_info: Dictionary = _probe_terrain_props(t, props, "ice")
	var ice_cov: float = float(ice_info.get("coverage", 0.0))
	t.assert_gte(ice_cov, 0.42, "Ice prop coverage should be richer (got %.2f)" % ice_cov)
	t.assert_lte(ice_cov, 0.72, "Ice prop coverage should stay moderate (got %.2f)" % ice_cov)
	var ice_prefixes: Dictionary = ice_info.get("prefixes", {}) as Dictionary
	t.assert_true(ice_prefixes.has("FrostCrack"), "Ice should include frost cracks")
	t.assert_true(ice_prefixes.has("IceCrystal"), "Ice should include crystal clusters")

	var water_info: Dictionary = _probe_terrain_props(t, props, "water")
	t.assert_gte(float(water_info.get("coverage", 0.0)), 0.28, "Water should include lilypads/ripples/reeds/rocks")
	var water_prefixes: Dictionary = water_info.get("prefixes", {}) as Dictionary
	t.assert_true(water_prefixes.has("Lilypad"), "Water should include lilypads")
	t.assert_true(water_prefixes.has("Reed"), "Water should include shoreline reeds")

	var road_info: Dictionary = _probe_terrain_props(t, props, "road")
	t.assert_gte(float(road_info.get("coverage", 0.0)), 0.28, "Road kerbs/cobbles coverage should be restored (~40%)")

	# Aggregate material cache stays bounded after all terrains are exercised.
	var total_cap_keys: int = 0
	for key: Variant in props._mat_cache.keys():
		if _is_cap_material_key(String(key)):
			total_cap_keys += 1
	t.assert_lte(
		float(total_cap_keys),
		float(MAX_TERRAIN_CAP_MATERIALS),
		"Total terrain cap material variants must stay bounded (got %d)" % total_cap_keys
	)


func _test_terrain_props_glb_loader_and_fallback(t: TestContext) -> void:
	var props: TerrainProps = TerrainProps.new()
	t.assert_eq(
		TerrainProps.PROP_MODEL_DIR,
		"res://assets/models/props",
		"PROP_MODEL_DIR contract must stay stable"
	)
	t.assert_eq(
		props.get_prop_glb_path("fort"),
		"res://assets/models/props/prop_fort.glb",
		"get_prop_glb_path('fort') must resolve to prop_fort.glb"
	)
	t.assert_eq(
		props.get_prop_glb_path("  Fort "),
		"res://assets/models/props/prop_fort.glb",
		"get_prop_glb_path must normalize whitespace and case"
	)

	# Missing/unimported glb must degrade gracefully, cache the miss as null, and
	# never re-probe the disk on repeated calls.
	t.assert_false(props.has_prop_glb("nonexistent_prop_xyz"), "Missing glb must report false")
	t.assert_true(
		props._prop_scene_cache.has("nonexistent_prop_xyz"),
		"Missing glb probe must be recorded in _prop_scene_cache"
	)
	t.assert_true(
		props._prop_scene_cache.has("nonexistent_prop_xyz")
			and props._prop_scene_cache["nonexistent_prop_xyz"] == null,
		"Missing glb cache entry must be null"
	)
	var cache_size_after_miss: int = props._prop_scene_cache.size()
	t.assert_false(props.has_prop_glb("nonexistent_prop_xyz"), "Repeated missing glb probe must stay false")
	t.assert_eq(
		props._prop_scene_cache.size(),
		cache_size_after_miss,
		"Repeated missing glb probe must reuse cached null entry"
	)
	props.clear_cache()
	t.assert_true(props._prop_scene_cache.is_empty(), "clear_cache() must clear _prop_scene_cache")

	# If a .glb is present (imported), has_prop_glb should agree with the cache loader;
	# otherwise both must report false without errors.
	var fort_glb: bool = props.has_prop_glb("fort")
	t.assert_eq(fort_glb, props._load_prop_scene("fort") != null, "has_prop_glb must mirror _load_prop_scene")
	props.clear_cache()

	# Every sculpted prop terrain must build grounded BiomeProps children whether
	# backed by an imported .glb or the procedural fallback, and free with zero leaks.
	var terrain_keys: Dictionary = {
		"fort": "fort",
		"mountain": "mountain",
		"cracked_wall": "cracked_wall",
		"barricade": "barricade",
		"rubble": "rubble",
		"burning_forest": "burning_forest",
		"forest": "forest",
	}
	var glb_primary_prefix: Dictionary = {
		"fort": "FortKeep",
		"mountain": "MountainCrag",
		"cracked_wall": "CrackedWall",
		"barricade": "Barricade",
		"rubble": "RubblePile",
		"burning_forest": "BurningForest",
	}
	var glb_primary_key: Dictionary = {
		"fort": "fort",
		"mountain": "mountain",
		"cracked_wall": "cracked_wall",
		"barricade": "barricade",
		"rubble": "rubble",
		"burning_forest": "burning_forest",
	}
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for terrain_id: String in terrain_keys.keys():
		var def: TerrainDef = _make_synthetic_def(terrain_id)
		var coords: Array[Vector2i] = [Vector2i(0, 0), Vector2i(3, 2), Vector2i(7, 5)]
		for coord: Vector2i in coords:
			var root: Node3D = props.build_tile_node(coord, def, 0.25, 1.0, true)
			var top_y: float = float(root.get_meta("top_y", 0.0))
			var props_root: Node3D = root.get_node_or_null(TerrainProps.PROPS_NODE_NAME) as Node3D
			t.assert_not_null(props_root, "%s tile must expose BiomeProps" % terrain_id)
			if props_root == null:
				root.free()
				continue
			t.assert_gt(
				float(props_root.get_child_count()),
				0.0,
				"%s tile at %s must spawn prop children" % [terrain_id, str(coord)]
			)
			for child: Node in props_root.get_children():
				var child_3d: Node3D = child as Node3D
				t.assert_not_null(child_3d, "%s prop child '%s' must be Node3D" % [terrain_id, child.name])
				if child_3d == null:
					continue
				t.assert_true(
					is_finite(child_3d.position.y),
					"%s prop '%s' vertical position must be finite" % [terrain_id, child.name]
				)
				t.assert_gte(
					child_3d.position.y,
					top_y - 0.05,
					"%s prop '%s' must be grounded at/above tile top_y %.3f" % [
						terrain_id, child.name, top_y
					]
				)
				if child_3d.has_meta("prop_glb_key"):
					var expected_key: String = String(glb_primary_key.get(terrain_id, "pine"))
					var actual_key: String = String(child_3d.get_meta("prop_glb_key", ""))
					if terrain_id == "forest":
						t.assert_true(
							actual_key == "pine" or actual_key == "oak",
							"forest glb child '%s' must carry pine/oak prop key (got '%s')" % [child.name, actual_key]
						)
					else:
						t.assert_eq(
							actual_key,
							expected_key,
							"glb prop meta key must match terrain '%s'" % terrain_id
						)
			if glb_primary_prefix.has(terrain_id):
				var glb_child: Node = props_root.get_node_or_null(String(glb_primary_prefix[terrain_id]))
				if glb_child != null:
					t.assert_true(
						glb_child.has_meta("prop_glb_key"),
						"glb-backed prop '%s' must set prop_glb_key meta" % glb_child.name
					)
			root.free()
			t.assert_false(is_instance_valid(root), "%s tile root must free cleanly" % terrain_id)

	# Forest must keep its Pine_* / Oak_* naming contract under BiomeProps for both
	# glb-backed trees and procedural fallback trees.
	var forest_def: TerrainDef = _make_synthetic_def("forest")
	var saw_pine_name: bool = false
	var saw_oak_name: bool = false
	for y: int in range(8):
		for x: int in range(8):
			var forest_root: Node3D = props.build_tile_node(Vector2i(x, y), forest_def, 0.0, 1.0, true)
			var f_props: Node = forest_root.get_node_or_null(TerrainProps.PROPS_NODE_NAME)
			if f_props != null:
				for fc: Node in f_props.get_children():
					var fname: String = String(fc.name)
					if fname.begins_with("Pine_"):
						saw_pine_name = true
					elif fname.begins_with("Oak_"):
						saw_oak_name = true
			forest_root.free()
	t.assert_true(saw_pine_name, "Forest must keep Pine_* children directly under BiomeProps")
	t.assert_true(saw_oak_name, "Forest must keep Oak_* children directly under BiomeProps")

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.assert_eq(orphans_after, orphans_before, "Terrain prop creation/free must leave zero orphan node leaks")


func _assert_lighting_finite(t: TestContext, board: BoardView, label: String) -> void:
	t.assert_not_null(board._sun_light, "%s: sun light must exist" % label)
	t.assert_not_null(board._fill_light, "%s: fill light must exist" % label)
	t.assert_not_null(board._rim_light, "%s: rim light must exist" % label)
	t.assert_not_null(board._world_env, "%s: WorldEnvironment must exist" % label)
	t.assert_not_null(board._sky_mat, "%s: sky material must exist" % label)
	if board._sun_light != null:
		t.assert_true(is_finite(board._sun_light.light_energy) and board._sun_light.light_energy > 0.0, "%s: sun energy finite/positive" % label)
		t.assert_true(_color_finite(board._sun_light.light_color), "%s: sun color finite" % label)
		t.assert_true(is_finite(board._sun_light.shadow_bias) and board._sun_light.shadow_bias >= 0.0, "%s: shadow bias finite" % label)
		t.assert_true(is_finite(board._sun_light.shadow_blur) and board._sun_light.shadow_blur >= 0.0, "%s: shadow blur finite" % label)
		t.assert_true(
			is_finite(board._sun_light.directional_shadow_max_distance) and board._sun_light.directional_shadow_max_distance > 0.0,
			"%s: shadow max distance finite" % label
		)
	if board._fill_light != null:
		t.assert_true(is_finite(board._fill_light.light_energy) and board._fill_light.light_energy > 0.0, "%s: fill energy finite/positive" % label)
		t.assert_true(_color_finite(board._fill_light.light_color), "%s: fill color finite" % label)
	if board._rim_light != null:
		t.assert_true(is_finite(board._rim_light.light_energy) and board._rim_light.light_energy >= 0.0, "%s: rim energy finite" % label)
		t.assert_true(_color_finite(board._rim_light.light_color), "%s: rim color finite" % label)
	if board._sky_mat != null:
		t.assert_true(_color_finite(board._sky_mat.sky_top_color), "%s: sky top finite" % label)
		t.assert_true(_color_finite(board._sky_mat.sky_horizon_color), "%s: sky horizon finite" % label)
		t.assert_true(_color_finite(board._sky_mat.ground_bottom_color), "%s: ground bottom finite" % label)
		t.assert_true(_color_finite(board._sky_mat.ground_horizon_color), "%s: ground horizon finite" % label)
	if board._world_env != null and board._world_env.environment != null:
		var env: Environment = board._world_env.environment
		t.assert_true(is_finite(env.ambient_light_energy) and env.ambient_light_energy > 0.0, "%s: ambient energy finite" % label)
		t.assert_true(_color_finite(env.ambient_light_color), "%s: ambient color finite" % label)
		t.assert_true(is_finite(env.tonemap_exposure) and env.tonemap_exposure > 0.0, "%s: tonemap exposure finite" % label)
		t.assert_true(env.adjustment_enabled, "%s: color adjustments should be enabled" % label)
		t.assert_true(is_finite(env.adjustment_brightness) and env.adjustment_brightness > 0.0, "%s: adjustment brightness finite" % label)
		t.assert_true(is_finite(env.adjustment_contrast) and env.adjustment_contrast > 0.0, "%s: adjustment contrast finite" % label)
		t.assert_true(is_finite(env.adjustment_saturation) and env.adjustment_saturation > 0.0, "%s: adjustment saturation finite" % label)
		t.assert_true(is_finite(env.fog_density) and env.fog_density >= 0.0, "%s: fog density finite" % label)
		t.assert_true(_color_finite(env.fog_light_color), "%s: fog color finite" % label)
		t.assert_true(
			absf(env.fog_sky_affect) < 0.0001,
			"%s: fog_sky_affect must stay 0 so background void is never washed out (got %.3f)" % [
				label, env.fog_sky_affect
			]
		)


func _test_lighting_and_moods(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 2026)
	var board: BoardView = BoardView.new()
	board.name = "MapVisualUpgradeMoodBoard"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()
	board.build_from_state(state)
	_assert_lighting_finite(t, board, "demo_skirmish")

	t.assert_eq(BoardView._biome_from_hint("dusk_marsh"), "dusk", "dusk_marsh should resolve to the dusk biome")
	t.assert_eq(BoardView._biome_from_hint("shadow_citadel"), "dusk", "shadow_citadel should resolve to the dusk biome")

	var biomes: Array[String] = ["plains", "ember", "frost", "desert", "highland", "citadel", "dusk", "unknown_biome"]
	for biome: String in biomes:
		var mood: Dictionary = board._get_biome_mood(biome)
		for req_key: String in MOOD_REQUIRED_KEYS:
			t.assert_true(mood.has(req_key), "Biome mood '%s' must keep required key '%s'" % [biome, req_key])
		if mood.is_empty():
			continue
		for color_key: String in ["sun_color", "fill_color", "sky_top", "sky_horizon", "ground_bottom", "ground_horizon", "ambient_color", "fog_color"]:
			if mood.has(color_key):
				t.assert_true(_color_finite(mood[color_key] as Color), "Mood '%s' color '%s' must be finite" % [biome, color_key])
		for float_key: String in ["sun_energy", "fill_energy", "ambient_energy", "fog_density", "exposure"]:
			if mood.has(float_key):
				var fv: float = float(mood[float_key])
				t.assert_true(is_finite(fv) and fv >= 0.0, "Mood '%s' value '%s' must be finite/non-negative" % [biome, float_key])
		if mood.has("rim_energy"):
			var rim_e: float = float(mood["rim_energy"])
			t.assert_true(is_finite(rim_e) and rim_e >= 0.0, "Mood '%s' rim energy must be finite" % biome)
		var total_energy: float = (
			float(mood.get("sun_energy", 0.0))
			+ float(mood.get("fill_energy", 0.0))
			+ float(mood.get("rim_energy", 0.0))
			+ float(mood.get("ambient_energy", 0.0))
		)
		t.assert_lt(
			total_energy,
			1.9,
			"Biome mood '%s' total light energy must stay bounded against overexposure (got %.3f)" % [biome, total_energy]
		)
		t.assert_true(bool(mood.get("fog_enabled", false)) is bool, "Mood '%s' fog_enabled must remain boolean" % biome)

		board._apply_biome_mood(biome)
		_assert_lighting_finite(t, board, biome)
		if board._sun_light != null:
			t.assert_true(
				absf(board._sun_light.light_energy - float(mood["sun_energy"])) < 0.0001,
				"Mood '%s' sun energy should apply to the key light" % biome
			)
		if board._world_env != null and board._world_env.environment != null:
			var env: Environment = board._world_env.environment
			t.assert_true(
				absf(env.adjustment_contrast - float(mood.get("adjust_contrast", 1.08))) < 0.0001,
				"Mood '%s' contrast adjustment should apply" % biome
			)
			t.assert_true(
				absf(env.adjustment_saturation - float(mood.get("adjust_saturation", 1.12))) < 0.0001,
				"Mood '%s' saturation adjustment should apply" % biome
			)
			t.assert_eq(env.fog_enabled, bool(mood["fog_enabled"]), "Mood '%s' fog flag should apply" % biome)

	var parent: Node = board.get_parent()
	if parent != null:
		parent.remove_child(board)
	board.free()
