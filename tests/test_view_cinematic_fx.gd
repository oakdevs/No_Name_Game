extends RefCounted
## Headless view-layer tests for cinematic biome atmosphere, snow/ice terrain
## visuals, UnitView animation/VFX guards, and reinforcement presentation.


func run_tests(t: TestContext) -> void:
	t.run_case("terrain_props_snow_ice_and_unknown_fallback", func() -> void:
		_test_terrain_props_snow_ice_and_unknown_fallback(t)
	)
	t.run_case("board_view_biome_weather_mood_and_rebuild_cleanup", func() -> void:
		_test_board_view_biome_weather_mood_and_rebuild_cleanup(t)
	)
	t.run_case("unit_view_animations_read_only_and_guards", func() -> void:
		_test_unit_view_animations_read_only_and_guards(t)
	)
	t.run_case("presenter_reinforcements_and_combat_events_fast_and_nonfast", func() -> void:
		_test_presenter_reinforcements_and_combat_events(t)
	)
	t.run_case("overlay_idempotency_and_rebuild_invalidation", func() -> void:
		_test_overlay_idempotency_and_rebuild_invalidation(t)
	)
	t.run_case("fog_visibility_hides_hostiles_dims_tiles_and_is_idempotent", func() -> void:
		_test_fog_visibility_hides_hostiles_dims_tiles_and_is_idempotent(t)
	)
	t.run_case("board_view_assist_overlay_idempotent_fog_and_clear", func() -> void:
		_test_board_view_assist_overlay(t)
	)
	t.run_case("board_view_seize_marker_shrine_optional_and_rebuild_cleanup", func() -> void:
		_test_board_seize_marker_shrine(t)
	)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must succeed with 0 errors")
	return reg


func _test_terrain_props_snow_ice_and_unknown_fallback(t: TestContext) -> void:
	var props: TerrainProps = TerrainProps.new()

	var snow_def: TerrainDef = TerrainDef.new()
	snow_def.id = "snow"
	snow_def.name = "Snow"
	snow_def.color = "#dfe9f5"
	var snow_root: Node3D = props.build_tile_node(Vector2i(0, 0), snow_def, 0.25, 1.0, true)
	t.assert_not_null(snow_root, "Snow tile should build a node")
	t.assert_eq(String(snow_root.get_meta("terrain_id", "")), "snow")
	var snow_top: float = props.get_tile_top_y("snow", 0.25)
	t.assert_gt(snow_top, 0.0, "Snow tile top-y must be valid and above ground")
	t.assert_true(absf(float(snow_root.get_meta("top_y", -1.0)) - snow_top) < 0.0001)
	t.assert_not_null(snow_root.get_node_or_null("SnowCap"), "Snow tile should have a sculpted SnowCap")
	t.assert_gt(float(snow_root.get_child_count()), 1.0, "Snow tile must contain cap + strata nodes")

	var ice_def: TerrainDef = TerrainDef.new()
	ice_def.id = "ice"
	ice_def.name = "Ice"
	ice_def.color = "#9fd5f2"
	var ice_root: Node3D = props.build_tile_node(Vector2i(1, 0), ice_def, 0.0, 1.0, true)
	t.assert_not_null(ice_root, "Ice tile should build a node")
	t.assert_eq(String(ice_root.get_meta("terrain_id", "")), "ice")
	var ice_top: float = props.get_tile_top_y("ice", 0.0)
	t.assert_gt(ice_top, 0.0, "Ice tile top-y must be valid and above ground")
	t.assert_not_null(ice_root.get_node_or_null("IceTopCap"), "Ice tile should have a glossy IceTopCap")
	t.assert_gt(float(ice_root.get_child_count()), 1.0, "Ice tile must contain cap + column nodes")
	var ice_cap: MeshInstance3D = ice_root.get_node_or_null("IceTopCap") as MeshInstance3D
	t.assert_not_null(ice_cap, "IceTopCap should be a MeshInstance3D")
	if ice_cap != null:
		var ice_mat: StandardMaterial3D = ice_cap.material_override as StandardMaterial3D
		t.assert_not_null(ice_mat, "Ice cap should use a StandardMaterial3D")
		if ice_mat != null:
			t.assert_eq(ice_mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "Ice cap should be translucent")
			t.assert_lt(ice_mat.roughness, 0.2, "Ice cap should be glossy")

	var snow_roots: Array[Node3D] = [snow_root]
	var ice_roots: Array[Node3D] = [ice_root]
	var snow_prop_tiles: int = 1 if snow_root.get_node_or_null(TerrainProps.PROPS_NODE_NAME) != null else 0
	var ice_prop_tiles: int = 1 if ice_root.get_node_or_null(TerrainProps.PROPS_NODE_NAME) != null else 0
	for y: int in range(4):
		for x: int in range(8):
			if x == 0 and y == 0:
				continue
			var pos: Vector2i = Vector2i(x, y)
			var s_root: Node3D = props.build_tile_node(pos, snow_def, 0.0, 1.0, true)
			snow_roots.append(s_root)
			if s_root.get_node_or_null(TerrainProps.PROPS_NODE_NAME) != null:
				snow_prop_tiles += 1
			var i_root: Node3D = props.build_tile_node(pos, ice_def, 0.0, 1.0, true)
			ice_roots.append(i_root)
			if i_root.get_node_or_null(TerrainProps.PROPS_NODE_NAME) != null:
				ice_prop_tiles += 1
	t.assert_gte(float(snow_prop_tiles), 3.0, "Deterministic hash placement should add snow props to some tiles")
	t.assert_gte(float(ice_prop_tiles), 3.0, "Deterministic hash placement should add ice props to some tiles")

	var unknown_def: TerrainDef = TerrainDef.new()
	unknown_def.id = "mystery_unknown_terrain"
	unknown_def.color = "#887766"
	var unknown_root: Node3D = props.build_tile_node(Vector2i(2, 2), unknown_def, 0.4, 1.0, true)
	t.assert_not_null(unknown_root, "Unknown terrain ids must fall back gracefully")
	t.assert_eq(String(unknown_root.get_meta("terrain_id", "")), "mystery_unknown_terrain")
	t.assert_gt(float(unknown_root.get_child_count()), 0.0, "Unknown terrain fallback should still build a tile")
	t.assert_gt(props.get_tile_top_y("mystery_unknown_terrain", 0.4), 0.0)
	unknown_root.free()

	for root: Node3D in snow_roots:
		if is_instance_valid(root):
			root.free()
	for root: Node3D in ice_roots:
		if is_instance_valid(root):
			root.free()


func _count_descendants(node: Node) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		total += 1 + _count_descendants(child)
	return total


func _test_board_view_biome_weather_mood_and_rebuild_cleanup(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var board: BoardView = BoardView.new()
	board.name = "CinematicFxBoardView"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()

	# 1. Ember biome from base map ember_vale.
	var ember_state: BattleState = BattleState.new()
	ember_state.setup(reg, "ember_vale", 4242)
	board.build_from_state(ember_state)
	t.assert_eq(board._weather_biome, "ember", "ember_vale should resolve to the ember biome")
	t.assert_not_null(board._weather_root, "BoardView must create a BiomeWeather root")
	if board._weather_root != null:
		t.assert_gt(float(board._weather_root.get_child_count()), 0.0, "Ember weather should add CPUParticles3D layers")
	t.assert_gt(float(board._weather_particles.size()), 0.0, "Ember weather particle list should be populated")
	var ember_total_particles: int = 0
	for p: CPUParticles3D in board._weather_particles:
		if p != null:
			ember_total_particles += p.amount
	t.assert_gte(float(ember_total_particles), 40.0, "Ember weather should have modest visible particle count")
	t.assert_lte(float(ember_total_particles), 120.0, "Ember weather particle count should stay performance-friendly")

	# 2. Plains default map demo_skirmish.
	var demo_state: BattleState = BattleState.new()
	demo_state.setup(reg, "demo_skirmish", 99)
	board.build_from_state(demo_state)
	t.assert_true(
		board._weather_biome == "plains" or board._weather_biome == "citadel",
		"demo_skirmish should resolve to the plains/citadel biome family (got '%s')" % board._weather_biome
	)
	t.assert_gt(float(board._weather_particles.size()), 0.0, "Plains/citadel should have soft pollen or firefly weather")
	if board._weather_root != null:
		t.assert_eq(board._weather_root.get_child_count(), board._weather_particles.size(), "Weather root children should match active particles")

	# 2b. Dusk biome from Nightwatch fog maps / hint resolution.
	t.assert_eq(BoardView._biome_from_hint("dusk_marsh"), "dusk", "dusk_marsh should resolve to dusk biome")
	t.assert_eq(BoardView._biome_from_hint("shadow_citadel"), "dusk", "shadow_citadel should resolve to dusk biome")
	if reg.get_map_def("dusk_marsh") != null:
		var dusk_state: BattleState = BattleState.new()
		dusk_state.setup(reg, "dusk_marsh", 777)
		board.build_from_state(dusk_state)
		t.assert_eq(board._weather_biome, "dusk", "dusk_marsh should use the dusk biome mood/weather")
		t.assert_gt(float(board._weather_particles.size()), 0.0, "Dusk biome should add subtle fireflies/mist layers")
		if board._weather_root != null:
			t.assert_not_null(board._weather_root.get_node_or_null("DuskFireflies"), "Dusk weather should include fireflies")

	# 3. Frost biome via synthetic frostspire map (terrain ids snow/ice).
	var frost_map: MapDef = MapDef.new()
	frost_map.id = "frostspire_campaign_test"
	frost_map.name = "Frostspire Test"
	frost_map.width = 6
	frost_map.height = 5
	frost_map.default_terrain = "snow"
	frost_map.factions = ["player", "enemy"] as Array[String]
	var frost_state: BattleState = BattleState.new()
	frost_state.registry = reg
	frost_state.map_id = frost_map.id
	frost_state.grid.setup(frost_map, reg)
	board.build_from_state(frost_state)
	t.assert_eq(board._weather_biome, "frost", "frostspire map should resolve to the frost biome")
	t.assert_gt(float(board._weather_particles.size()), 0.0, "Frost weather should create snow/glint particles")
	if board._weather_root != null:
		t.assert_not_null(board._weather_root.get_node_or_null("Snowflakes"), "Frost weather should include Snowflakes emitter")
		t.assert_gt(float(board._weather_root.get_child_count()), 0.0)
	var frost_descendants: int = _count_descendants(board)
	for _i: int in range(2):
		board.build_from_state(frost_state)
	t.assert_eq(_count_descendants(board), frost_descendants, "Rebuilding frost board must not leak weather/tile nodes")
	var snow_ice_tile_found: bool = false
	for key: Variant in board._tile_terrain_ids.keys():
		if String(board._tile_terrain_ids[key]) == "snow":
			snow_ice_tile_found = true
			break
	t.assert_true(snow_ice_tile_found, "Frost board tiles should still resolve snow terrain ids gracefully")

	# 4. Null state clears weather and resets mood cleanly.
	board.build_from_state(null)
	t.assert_eq(board._weather_biome, "", "Null build should clear weather biome")
	t.assert_empty(board._weather_particles, "Null build should clear weather particle list")
	if board._weather_root != null:
		t.assert_eq(board._weather_root.get_child_count(), 0, "Null build should remove weather children")

	var parent: Node = board.get_parent()
	if parent != null:
		parent.remove_child(board)
	board.free()


func _test_unit_view_animations_read_only_and_guards(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 1337)
	var unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(unit, "player_1 should exist on demo_skirmish")
	if unit == null:
		return

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a SceneTree")
		return

	var before_unit_json: String = JSON.stringify(unit.serialize())
	var before_state_json: String = JSON.stringify(state.serialize_snapshot())

	var uv: UnitView = UnitView.new()
	tree.root.add_child(uv)
	uv.setup(unit, reg, Vector3(1.5, 0.6, 1.5))
	t.assert_eq(uv.unit_id, "player_1", "UnitView.setup should bind unit id")
	t.assert_not_null(uv._visual_root, "UnitView should build its visual root")

	uv.play_spawn_in()
	uv.reset_visual_state()
	t.assert_eq(uv._visual_root.scale, Vector3.ONE, "reset_visual_state should restore VisualRoot scale after spawn-in")
	t.assert_eq(uv._visual_root.position, Vector3.ZERO, "reset_visual_state should restore VisualRoot position")
	t.assert_false(uv._is_animating, "reset_visual_state should clear _is_animating")

	uv.play_dodge()
	uv.reset_visual_state()
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "reset_visual_state should restore sprite holder position after dodge")

	uv.play_hit_reaction(8, false, false)
	uv.reset_visual_state()
	uv.play_hit_reaction(15, true, false)
	uv.reset_visual_state()
	uv.play_hit_reaction(0, false, true)
	uv.reset_visual_state()
	uv.play_heal_reaction(6)
	uv.reset_visual_state()
	uv.play_attack_lunge(Vector3(2.5, 0.6, 1.5))
	uv.reset_visual_state()
	uv.play_impact_flash()
	uv.reset_visual_state()
	uv.play_popup_text("TEST", Color.WHITE)
	uv.play_skill_banner("TEST SKILL", false)
	uv.face_toward_world_pos(Vector3(2.5, 0.6, 1.5))
	uv.set_selected(true)
	uv.set_hovered(true)
	uv.sync_from_unit(unit, reg, Vector3(1.5, 0.6, 1.5), true)
	t.assert_true(uv.visible, "Living synced UnitView should remain visible")
	t.assert_eq(uv._visual_root.scale, Vector3.ONE, "sync_from_unit should restore clean transforms")
	t.assert_eq(uv._sprite_holder.position, Vector3.ZERO, "sync_from_unit should restore sprite holder transform")
	t.assert_eq(uv._sprite_holder.rotation, Vector3.ZERO, "sync_from_unit should clear idle sway rotation")

	var after_unit_json: String = JSON.stringify(unit.serialize())
	var after_state_json: String = JSON.stringify(state.serialize_snapshot())
	t.assert_eq(after_unit_json, before_unit_json, "UnitView animations must not mutate UnitInstance fields")
	t.assert_eq(after_state_json, before_state_json, "UnitView animations must not mutate BattleState snapshot")

	# Outside-tree guards must return immediately without creating tweens/errors.
	var detached: UnitView = UnitView.new()
	detached.setup(unit, reg, Vector3(2.0, 0.6, 2.0))
	detached.play_spawn_in()
	detached.play_dodge()
	detached.play_hit_reaction(5, true, false)
	detached.play_heal_reaction(3)
	detached.play_impact_flash()
	detached.play_attack_lunge(Vector3(3.0, 0.6, 2.0))
	detached.reset_visual_state()
	t.assert_eq(detached._visual_root.scale, Vector3.ONE, "Detached play_spawn_in guard should keep clean transforms")
	t.assert_eq(JSON.stringify(unit.serialize()), before_unit_json, "Detached UnitView calls must not mutate UnitInstance")
	detached.free()

	var uv_parent: Node = uv.get_parent()
	if uv_parent != null:
		uv_parent.remove_child(uv)
	uv.free()


func _test_presenter_reinforcements_and_combat_events(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_def: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(map_def, "demo_skirmish map should exist")
	if map_def == null or map_def.spawns.is_empty():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a SceneTree")
		return

	# --- Fast mode: instant sync, new UnitView exists, deterministic no-crash combat ---
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 2024)

	var board: BoardView = BoardView.new()
	tree.root.add_child(board)
	board.build_from_state(state)
	t.assert_null(board.get_unit_view("reinforcement_test"), "Reinforcement view should not exist before arrival")

	var spawn: Dictionary = (map_def.spawns[0] as Dictionary).duplicate(true)
	spawn["unit_id"] = "reinforcement_test"
	spawn["faction"] = "enemy"
	spawn["x"] = 1
	spawn["y"] = 1
	var reinforcement: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
	state.units["reinforcement_test"] = reinforcement
	state.unit_order.append("reinforcement_test")

	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	tree.root.add_child(presenter)
	presenter.bind_context(state, board, null)
	presenter.fast_mode = true

	var events: Array[Dictionary] = _build_combat_events(state)
	var snapshot_before_fast: String = JSON.stringify(state.serialize_snapshot())
	presenter.play_events(events, state, board, null)
	t.assert_not_null(board.get_unit_view("reinforcement_test"), "Fast presenter must sync newly spawned reinforcement UnitView")
	t.assert_eq(
		JSON.stringify(state.serialize_snapshot()),
		snapshot_before_fast,
		"Fast presenter combat/reinforcement events must be read-only"
	)

	var p_parent: Node = presenter.get_parent()
	if p_parent != null:
		p_parent.remove_child(presenter)
	presenter.free()
	var b_parent: Node = board.get_parent()
	if b_parent != null:
		b_parent.remove_child(board)
	board.free()

	# --- Non-fast mode (detached presenter/board): synchronous guards, no frame dependency ---
	var state2: BattleState = BattleState.new()
	state2.setup(reg, "demo_skirmish", 2025)
	var board2: BoardView = BoardView.new()
	board2.build_from_state(state2)
	t.assert_null(board2.get_unit_view("reinforcement_test"), "Second reinforcement view should not exist before arrival")
	var reinforcement2: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
	state2.units["reinforcement_test"] = reinforcement2
	state2.unit_order.append("reinforcement_test")

	var presenter2: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter2.bind_context(state2, board2, null)
	presenter2.fast_mode = false
	var snapshot_before_slow: String = JSON.stringify(state2.serialize_snapshot())
	var events2: Array[Dictionary] = _build_combat_events(state2)
	presenter2.play_events(events2, state2, board2, null)
	t.assert_not_null(board2.get_unit_view("reinforcement_test"), "Non-fast presenter must sync newly spawned reinforcement UnitView")
	t.assert_eq(
		JSON.stringify(state2.serialize_snapshot()),
		snapshot_before_slow,
		"Non-fast presenter combat/reinforcement events must be read-only"
	)
	presenter2.free()
	board2.free()


func _test_overlay_idempotency_and_rebuild_invalidation(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 31337)
	var board: BoardView = BoardView.new()
	board.build_from_state(state)

	# 1. Move overlay: identical content must not rebuild nodes; changed content must update.
	var move_tiles: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	board.set_move_overlay(move_tiles)
	t.assert_eq(board._move_overlay_root.get_child_count(), 2, "Move overlay should render one node per tile")
	var move_first_before: Node = board._move_overlay_root.get_child(0)
	var move_same_copy: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]
	board.set_move_overlay(move_same_copy)
	t.assert_eq(board._move_overlay_root.get_child_count(), 2, "Identical move overlay must keep child count stable")
	t.assert_eq(board._move_overlay_root.get_child(0), move_first_before, "Identical move overlay must early-return without rebuilding")
	var move_changed: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]
	board.set_move_overlay(move_changed)
	t.assert_eq(board._move_overlay_root.get_child_count(), 3, "Changed move overlay must rebuild to new tile set")
	t.assert_ne(board._move_overlay_root.get_child(0), move_first_before, "Changed move overlay should create fresh nodes")

	# 2. Attack and terrain-target overlays cache identically.
	var atk_tiles: Array[Vector2i] = [Vector2i(4, 2), Vector2i(4, 3)]
	board.set_attack_overlay(atk_tiles)
	t.assert_eq(board._attack_overlay_root.get_child_count(), 2, "Attack overlay should render its tiles")
	var atk_first_before: Node = board._attack_overlay_root.get_child(0)
	var atk_same_copy: Array[Vector2i] = [Vector2i(4, 2), Vector2i(4, 3)]
	board.set_attack_overlay(atk_same_copy)
	t.assert_eq(board._attack_overlay_root.get_child(0), atk_first_before, "Identical attack overlay must early-return")

	var target_tiles: Array[Vector2i] = [Vector2i(5, 5)]
	board.set_terrain_target_overlay(target_tiles)
	t.assert_eq(board._terrain_target_overlay_root.get_child_count(), 1, "Terrain target overlay should render its tiles")
	var target_first_before: Node = board._terrain_target_overlay_root.get_child(0)
	var target_same_copy: Array[Vector2i] = [Vector2i(5, 5)]
	board.set_terrain_target_overlay(target_same_copy)
	t.assert_eq(board._terrain_target_overlay_root.get_child(0), target_first_before, "Identical terrain target overlay must early-return")
	var target_changed: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5)]
	board.set_terrain_target_overlay(target_changed)
	t.assert_eq(board._terrain_target_overlay_root.get_child_count(), 2, "Changed terrain target overlay must update")

	# 3. Danger-zone overlay idempotency, hide clear, and re-show.
	var danger_tiles: Array[Vector2i] = [Vector2i(6, 6), Vector2i(7, 6)]
	board.set_danger_zone_overlay(danger_tiles, true)
	t.assert_eq(board._danger_overlay_root.get_child_count(), 2, "Danger overlay should render its tiles")
	var danger_first_before: Node = board._danger_overlay_root.get_child(0)
	var danger_same_copy: Array[Vector2i] = [Vector2i(6, 6), Vector2i(7, 6)]
	board.set_danger_zone_overlay(danger_same_copy, true)
	t.assert_eq(board._danger_overlay_root.get_child(0), danger_first_before, "Identical danger overlay must early-return")
	t.assert_eq(board._danger_overlay_root.get_child_count(), 2, "Identical danger overlay must keep child count stable")
	board.set_danger_zone_overlay([], false)
	t.assert_eq(board._danger_overlay_root.get_child_count(), 0, "Hiding danger overlay must clear nodes")
	t.assert_false(board._danger_overlay_root.visible, "Hidden danger overlay root should be invisible")
	board.set_danger_zone_overlay([], false)
	t.assert_eq(board._danger_overlay_root.get_child_count(), 0, "Repeated hidden danger overlay call must stay empty")
	board.set_danger_zone_overlay(danger_tiles, true)
	t.assert_eq(board._danger_overlay_root.get_child_count(), 2, "Re-showing danger overlay must rebuild")
	t.assert_true(board._danger_overlay_root.visible, "Shown danger overlay root should be visible")

	# 4. Path preview cache idempotency and invalidation when a crossed tile's elevation changes.
	var path_tiles: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1)]
	board.set_move_path_preview(path_tiles)
	t.assert_gt(float(board._path_preview_root.get_child_count()), 0.0, "Path preview should create nodes")
	var path_same_copy: Array[Vector2i] = [Vector2i(2, 1), Vector2i(3, 1)]
	var path_node_before: Node = board._path_preview_root.get_node_or_null("PathNode_1")
	board.set_move_path_preview(path_same_copy)
	t.assert_eq(board._path_preview_root.get_node_or_null("PathNode_1"), path_node_before, "Identical path preview must early-return")

	var rebuilt_tile: Vector2i = Vector2i(3, 1)
	var new_elev: float = state.grid.get_elevation(rebuilt_tile) + 1.25
	t.assert_true(state.grid.set_tile_terrain(rebuilt_tile, "road", new_elev), "Test should be able to change tile elevation/terrain")
	board.sync_tiles_from_state(state)
	var new_surface_y: float = board.get_tile_surface_world_pos(rebuilt_tile).y
	var path_node_after: Node3D = board._path_preview_root.get_node_or_null("PathNode_1") as Node3D
	t.assert_not_null(path_node_after, "Path preview should still have PathNode_1 after tile rebuild")
	if path_node_after != null:
		t.assert_true(
			absf(path_node_after.position.y - (new_surface_y + BoardView.PATH_Y_OFFSET)) < 0.002,
			"Path preview node must re-anchor to rebuilt tile elevation"
		)

	# Overlays covering the rebuilt tile must also refresh their y position.
	var move_node_rebuilt: Node3D = board._move_overlay_root.get_node_or_null("MoveTile_3_1") as Node3D
	t.assert_not_null(move_node_rebuilt, "Move overlay node on rebuilt tile should exist")
	if move_node_rebuilt != null:
		t.assert_true(
			absf(move_node_rebuilt.position.y - (new_surface_y + BoardView.MOVE_Y_OFFSET)) < 0.002,
			"Move overlay node must re-anchor to rebuilt tile elevation"
		)
	var danger_node_rebuilt: Node3D = board._danger_overlay_root.get_node_or_null("DangerTile_6_6") as Node3D
	t.assert_not_null(danger_node_rebuilt, "Danger overlay node should still exist after unrelated tile rebuild")

	# Danger tile elevation change should refresh danger overlay y too.
	var danger_tile: Vector2i = Vector2i(6, 6)
	var danger_new_elev: float = state.grid.get_elevation(danger_tile) + 1.1
	t.assert_true(state.grid.set_tile_terrain(danger_tile, "road", danger_new_elev), "Test should be able to raise danger tile")
	board.sync_tiles_from_state(state)
	var danger_new_y: float = board.get_tile_surface_world_pos(danger_tile).y
	var danger_node_after: Node3D = board._danger_overlay_root.get_node_or_null("DangerTile_6_6") as Node3D
	t.assert_not_null(danger_node_after, "Danger overlay node should be rebuilt on danger tile rebuild")
	if danger_node_after != null:
		t.assert_true(
			absf(danger_node_after.position.y - (danger_new_y + BoardView.DANGER_Y_OFFSET)) < 0.002,
			"Danger overlay node must re-anchor to rebuilt tile elevation"
		)

	# 5. clear_action_overlays clears both nodes and caches; subsequent same tiles rebuild.
	board.clear_action_overlays()
	t.assert_eq(board._move_overlay_root.get_child_count(), 0, "clear_action_overlays must clear move overlay nodes")
	t.assert_eq(board._attack_overlay_root.get_child_count(), 0, "clear_action_overlays must clear attack overlay nodes")
	t.assert_eq(board._terrain_target_overlay_root.get_child_count(), 0, "clear_action_overlays must clear terrain target nodes")
	t.assert_eq(board._path_preview_root.get_child_count(), 0, "clear_action_overlays must clear path preview nodes")
	board.set_move_overlay(move_tiles)
	t.assert_eq(board._move_overlay_root.get_child_count(), 2, "Move overlay must rebuild after clear_action_overlays")
	board.set_move_path_preview(path_tiles)
	t.assert_gt(float(board._path_preview_root.get_child_count()), 0.0, "Path preview must rebuild after clear_action_overlays")

	board.free()


func _test_fog_visibility_hides_hostiles_dims_tiles_and_is_idempotent(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a SceneTree")
		return
	var map_def: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(map_def, "demo_skirmish map should exist")
	if map_def == null or map_def.spawns.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 4242)

	# Add an allied unit far outside the player sight bubble to verify allies stay visible.
	var ally_spawn: Dictionary = (map_def.spawns[0] as Dictionary).duplicate(true)
	ally_spawn["unit_id"] = "ally_fog_test"
	ally_spawn["faction"] = "ally"
	ally_spawn["x"] = 1
	ally_spawn["y"] = 1
	var ally_unit: UnitInstance = UnitInstance.create_from_spawn(ally_spawn, reg)
	state.units["ally_fog_test"] = ally_unit
	state.unit_order.append("ally_fog_test")

	var player_unit: UnitInstance = state.get_unit("player_1")
	var enemy_unit: UnitInstance = state.get_unit("enemy_1")
	var enemy2_unit: UnitInstance = state.get_unit("enemy_2")
	t.assert_not_null(player_unit, "player_1 should exist on demo_skirmish")
	t.assert_not_null(enemy_unit, "enemy_1 should exist on demo_skirmish")
	t.assert_not_null(enemy2_unit, "enemy_2 should exist on demo_skirmish")
	if player_unit == null or enemy_unit == null or enemy2_unit == null:
		return

	var board: BoardView = BoardView.new()
	tree.root.add_child(board)
	board.build_from_state(state)

	var player_view: UnitView = board.get_unit_view("player_1")
	var ally_view: UnitView = board.get_unit_view("ally_fog_test")
	var enemy_view: UnitView = board.get_unit_view("enemy_1")
	var enemy2_view: UnitView = board.get_unit_view("enemy_2")
	t.assert_not_null(player_view, "player view should exist")
	t.assert_not_null(ally_view, "ally view should exist")
	t.assert_not_null(enemy_view, "enemy view should exist")
	t.assert_not_null(enemy2_view, "enemy2 view should exist")
	if player_view == null or ally_view == null or enemy_view == null or enemy2_view == null:
		board.free()
		return

	# Mark enemy view selected/hovered before hiding to ensure rings/HP cannot leak.
	enemy_view.set_selected(true)
	enemy_view.set_hovered(true)

	var visible_tiles: Array[Vector2i] = [player_unit.pos, Vector2i(10, 11)]
	var explored_tiles: Array[Vector2i] = [
		player_unit.pos,
		Vector2i(10, 11),
		enemy_unit.pos,
		Vector2i(4, 4),
	]
	board.set_fog_visibility(visible_tiles, explored_tiles, true)

	t.assert_true(board.is_fog_enabled(), "Fog should report enabled")
	t.assert_eq(board.get_fog_visible_tiles(), visible_tiles, "Fog visible tiles getter should match input")
	t.assert_eq(board.get_fog_explored_tiles(), explored_tiles, "Fog explored tiles getter should match input")
	var fog_children: int = board.get_fog_overlay_child_count()
	t.assert_gt(float(fog_children), 0.0, "Fog overlay should build dimming meshes for non-visible tiles")
	t.assert_lte(float(fog_children), 500.0, "Fog overlay node count must stay bounded")
	t.assert_not_null(board._fog_root.get_node_or_null("FogUnrevealedMesh"), "Fog should include unrevealed tile mesh")
	t.assert_not_null(board._fog_root.get_node_or_null("FogExploredMesh"), "Fog should include explored tile mesh")
	t.assert_gte(board._fog_unrevealed_mat.albedo_color.a, 0.75, "Unrevealed fog should be heavily dimmed")
	t.assert_lte(board._fog_explored_mat.albedo_color.a, 0.60, "Explored fog should be lighter than unrevealed fog")
	t.assert_true(BoardView.FOG_Y_OFFSET < BoardView.MOVE_Y_OFFSET, "Fog should sit below tactical move overlays")

	t.assert_true(player_view.visible, "Player unit should remain visible in fog")
	t.assert_true(ally_view.visible, "Allied unit should remain visible outside sight in fog")
	t.assert_false(enemy_view.visible, "Hostile unit on non-visible tile must be hidden")
	t.assert_false(enemy2_view.visible, "Hostile unit on unrevealed tile must be hidden")
	t.assert_true(enemy_view.is_fog_hidden(), "Hidden hostile view should track fog hidden state")
	t.assert_false(enemy_view._selection_ring.visible, "Hidden enemy selection ring must not leak")
	t.assert_false(enemy_view._hp_bar_sprite.visible, "Hidden enemy HP bar must not leak")

	# Unrevealed fog tiles must hide BiomeProps so bright trees/forts/peaks do not poke out.
	var hidden_prop_tiles: int = 0
	var unrevealed_prop_tile: Vector2i = BoardView.INVALID_TILE
	for tile_key: Variant in board._tile_nodes.keys():
		var tile: Vector2i = tile_key as Vector2i
		var tile_node: Node3D = board._tile_nodes[tile_key] as Node3D
		if tile_node == null:
			continue
		var props_node: Node3D = tile_node.get_node_or_null(TerrainProps.PROPS_NODE_NAME) as Node3D
		if props_node == null:
			continue
		var tile_revealed: bool = board._fog_visible_lookup.has(tile) or board._fog_explored_lookup.has(tile)
		if tile_revealed:
			t.assert_true(props_node.visible, "Revealed/explored tile BiomeProps must stay visible")
		else:
			hidden_prop_tiles += 1
			t.assert_false(props_node.visible, "Unrevealed fog tile BiomeProps must be hidden")
			if unrevealed_prop_tile == BoardView.INVALID_TILE:
				unrevealed_prop_tile = tile
	t.assert_gt(float(hidden_prop_tiles), 0.0, "Test expects unrevealed fog tiles with props")

	# Overlays must never draw on unrevealed pitch-black tiles.
	var probe_unrevealed: Vector2i = unrevealed_prop_tile
	if probe_unrevealed == BoardView.INVALID_TILE:
		probe_unrevealed = Vector2i(0, 0)
	var fog_move_tiles: Array[Vector2i] = [player_unit.pos, probe_unrevealed]
	board.set_move_overlay(fog_move_tiles)
	t.assert_eq(board._move_overlay_root.get_child_count(), 1, "Move overlay must skip unrevealed fog tiles")
	t.assert_null(board._move_overlay_root.get_node_or_null("MoveTile_%d_%d" % [probe_unrevealed.x, probe_unrevealed.y]))
	var fog_attack_tiles: Array[Vector2i] = [probe_unrevealed]
	board.set_attack_overlay(fog_attack_tiles)
	t.assert_eq(board._attack_overlay_root.get_child_count(), 0, "Attack overlay must skip unrevealed fog tiles")
	board.clear_action_overlays()

	# Revealing a tile restores its BiomeProps; re-fogging hides them again.
	if unrevealed_prop_tile != BoardView.INVALID_TILE:
		var probe_tile_node: Node3D = board._tile_nodes[unrevealed_prop_tile] as Node3D
		var probe_props: Node3D = probe_tile_node.get_node_or_null(TerrainProps.PROPS_NODE_NAME) as Node3D
		var reveal_visible: Array[Vector2i] = [player_unit.pos, Vector2i(10, 11), unrevealed_prop_tile]
		board.set_fog_visibility(reveal_visible, explored_tiles, true)
		if probe_props != null:
			t.assert_true(probe_props.visible, "Revealed tile BiomeProps must become visible again")
		board.set_fog_visibility(visible_tiles, explored_tiles, true)
		if probe_props != null:
			t.assert_false(probe_props.visible, "Re-fogged unrevealed tile BiomeProps must hide again")

	# Idempotent repeat with identical content does not churn nodes.
	var fog_child_refs: Array[Node] = []
	for child: Node in board._fog_root.get_children():
		fog_child_refs.append(child)
	var same_visible: Array[Vector2i] = [player_unit.pos, Vector2i(10, 11)]
	var same_explored: Array[Vector2i] = [
		player_unit.pos,
		Vector2i(10, 11),
		enemy_unit.pos,
		Vector2i(4, 4),
	]
	board.set_fog_visibility(same_visible, same_explored, true)
	t.assert_eq(board.get_fog_overlay_child_count(), fog_children, "Repeated identical fog call must not change node count")
	if not fog_child_refs.is_empty() and board._fog_root.get_child_count() > 0:
		t.assert_eq(board._fog_root.get_child(0), fog_child_refs[0], "Repeated identical fog call must not rebuild mesh nodes")
	t.assert_false(enemy_view.visible, "Hidden hostile stays hidden after idempotent call")

	# Reveal enemy tile -> hostile becomes visible; overlay updates.
	var revealed_visible: Array[Vector2i] = [player_unit.pos, Vector2i(10, 11), enemy_unit.pos]
	board.set_fog_visibility(revealed_visible, explored_tiles, true)
	t.assert_true(enemy_view.visible, "Hostile unit should become visible when its tile is revealed")
	t.assert_false(enemy_view.is_fog_hidden(), "Revealed hostile view should clear fog hidden state")
	t.assert_false(enemy2_view.visible, "Unrevealed hostile remains hidden after partial reveal")
	if not fog_child_refs.is_empty() and board._fog_root.get_child_count() > 0:
		t.assert_ne(board._fog_root.get_child(0), fog_child_refs[0], "Changed visibility should rebuild fog overlay mesh")
	var revealed_count: int = board.get_fog_overlay_child_count()
	var revealed_child_0: Node = board._fog_root.get_child(0) if revealed_count > 0 else null
	board.set_fog_visibility(revealed_visible.duplicate(), explored_tiles.duplicate(), true)
	t.assert_eq(board._fog_root.get_child(0), revealed_child_0, "Repeated revealed fog call must early-return")

	# clear_action_overlays must NOT clear fog.
	board.clear_action_overlays()
	t.assert_true(board.is_fog_enabled(), "clear_action_overlays must preserve fog enabled state")
	t.assert_gt(float(board.get_fog_overlay_child_count()), 0.0, "clear_action_overlays must preserve fog overlay nodes")

	# Re-fog enemy tile (explored-but-not-visible), then rebuild_tile preserves fog and re-anchors fog mesh y.
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_false(enemy_view.visible, "Enemy should be hidden again before tile rebuild")
	var high_elev: float = 5.0
	t.assert_true(
		state.grid.set_tile_terrain(enemy_unit.pos, "road", high_elev),
		"Test should be able to raise a fogged tile"
	)
	board.rebuild_tile(enemy_unit.pos, state)
	var new_enemy_top_y: float = board.get_tile_surface_world_pos(enemy_unit.pos).y
	t.assert_true(board.is_fog_enabled(), "rebuild_tile must preserve fog enabled state")
	t.assert_gt(float(board.get_fog_overlay_child_count()), 0.0, "rebuild_tile must preserve fog overlay")
	t.assert_false(enemy_view.visible, "Fogged hostile should remain hidden after tile rebuild")
	t.assert_true(enemy_view.is_fog_hidden(), "Fogged hostile should keep hidden flag after tile rebuild")
	var max_fog_mesh_y: float = -INF
	for fog_child: Node in board._fog_root.get_children():
		var mi: MeshInstance3D = fog_child as MeshInstance3D
		if mi != null and mi.mesh != null:
			var mesh_aabb: AABB = mi.mesh.get_aabb()
			max_fog_mesh_y = maxf(max_fog_mesh_y, mesh_aabb.end.y)
	t.assert_true(
		max_fog_mesh_y >= new_enemy_top_y + BoardView.FOG_Y_OFFSET - 0.02,
		"Fog overlay mesh must follow raised tile elevation (mesh max y %.3f vs tile y %.3f)" % [
			max_fog_mesh_y, new_enemy_top_y + BoardView.FOG_Y_OFFSET
		]
	)

	# Disable fog -> overlay cleared, all living units restored visible.
	board.set_fog_visibility(revealed_visible, explored_tiles, false)
	t.assert_false(board.is_fog_enabled(), "Disabling fog should clear enabled state")
	t.assert_eq(board.get_fog_overlay_child_count(), 0, "Disabling fog must clear overlay nodes")
	t.assert_empty(board.get_fog_visible_tiles(), "Disabling fog must clear cached visible tiles")
	t.assert_empty(board.get_fog_explored_tiles(), "Disabling fog must clear cached explored tiles")
	t.assert_true(enemy_view.visible, "Disabling fog should restore living hostile visibility")
	t.assert_true(enemy2_view.visible, "Disabling fog should restore all living hostiles")
	t.assert_false(enemy_view.is_fog_hidden(), "Disabling fog must clear fog hidden flags")
	var all_props_restored: bool = true
	for tile_key: Variant in board._tile_nodes.keys():
		var tile_node: Node3D = board._tile_nodes[tile_key] as Node3D
		if tile_node == null:
			continue
		var props_node: Node3D = tile_node.get_node_or_null(TerrainProps.PROPS_NODE_NAME) as Node3D
		if props_node != null and not props_node.visible:
			all_props_restored = false
			break
	t.assert_true(all_props_restored, "Disabling fog must restore every BiomeProps node to visible")
	board.set_fog_visibility([], explored_tiles, false)
	t.assert_eq(board.get_fog_overlay_child_count(), 0, "Repeated disable fog call should remain clean")

	# Enabled fog with empty visible_tiles disables cleanly.
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_true(board.is_fog_enabled())
	board.set_fog_visibility([], explored_tiles, true)
	t.assert_false(board.is_fog_enabled(), "Empty visible tiles must disable fog")
	t.assert_eq(board.get_fog_overlay_child_count(), 0, "Empty visible tiles must clear fog overlay")
	t.assert_true(enemy_view.visible, "Empty visible tiles fallback restores hostile views")

	# build_from_state resets fog.
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_true(board.is_fog_enabled())
	board.build_from_state(state)
	t.assert_false(board.is_fog_enabled(), "build_from_state must reset fog enabled state")
	t.assert_eq(board.get_fog_overlay_child_count(), 0, "build_from_state must clear fog overlay nodes")
	t.assert_empty(board.get_fog_visible_tiles(), "build_from_state must clear cached fog tiles")
	var rebuilt_enemy_view: UnitView = board.get_unit_view("enemy_1")
	t.assert_not_null(rebuilt_enemy_view, "build_from_state should recreate enemy view")
	if rebuilt_enemy_view != null:
		t.assert_true(rebuilt_enemy_view.visible, "New state rebuild without fog should show living enemies")
		t.assert_false(rebuilt_enemy_view.is_fog_hidden(), "Rebuilt views should not inherit stale fog hidden flags")

	# sync_units while fog enabled should reapply fog visibility for moved/new units.
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_false(board.get_unit_view("enemy_1").visible, "Enemy hidden again after fog re-enable")
	board.sync_units(state, true)
	t.assert_false(board.get_unit_view("enemy_1").visible, "sync_units must reapply fog hidden state")
	t.assert_true(board.get_unit_view("player_1").visible, "sync_units must keep player visible in fog")

	var board_parent: Node = board.get_parent()
	if board_parent != null:
		board_parent.remove_child(board)
	board.free()


func _test_board_view_assist_overlay(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish", 5150)
	var player_unit: UnitInstance = state.get_unit("player_1")
	t.assert_not_null(player_unit, "player_1 should exist on demo_skirmish")
	if player_unit == null:
		return

	var board: BoardView = BoardView.new()
	board.build_from_state(state)
	t.assert_not_null(board._assist_overlay_root, "BoardView must create a dedicated assist overlay root")
	t.assert_not_null(board._assist_overlay_mat, "BoardView must create a cached assist overlay material")
	if board._assist_overlay_root == null or board._assist_overlay_mat == null:
		board.free()
		return
	t.assert_eq(
		board._assist_overlay_mat.albedo_color,
		BoardView.COLOR_OVERLAY_ASSIST,
		"Assist overlay must use the dedicated teal/emerald color"
	)
	t.assert_ne(BoardView.COLOR_OVERLAY_ASSIST, BoardView.COLOR_MOVE_OVERLAY)
	t.assert_ne(BoardView.COLOR_OVERLAY_ASSIST, BoardView.COLOR_ATTACK_OVERLAY)
	t.assert_ne(BoardView.COLOR_OVERLAY_ASSIST, BoardView.COLOR_TERRAIN_TARGET_OVERLAY)
	t.assert_true(BoardView.ASSIST_Y_OFFSET > BoardView.FOG_Y_OFFSET, "Assist overlay must sit above fog")
	t.assert_true(BoardView.ASSIST_Y_OFFSET > 0.0, "Assist overlay must stay grounded on the tile surface")

	var tile_a: Vector2i = player_unit.pos
	var tile_b: Vector2i = Vector2i(0, 0)
	if tile_b == tile_a:
		tile_b = Vector2i(state.grid.width - 1, state.grid.height - 1)
	var initial_tiles: Array[Vector2i] = [tile_a, tile_b]
	board.set_assist_overlay(initial_tiles)
	t.assert_eq(board.get_assist_overlay_tiles(), initial_tiles, "Assist overlay getter should copy active tiles")
	t.assert_eq(board._assist_overlay_root.get_child_count(), 2, "Assist overlay should render one node per tile")
	var first_assist_node: Node = board._assist_overlay_root.get_child(0)
	var first_mesh: MeshInstance3D = first_assist_node as MeshInstance3D
	t.assert_not_null(first_mesh, "Assist overlay nodes should be MeshInstance3D")
	if first_mesh != null:
		t.assert_eq(first_mesh.material_override, board._assist_overlay_mat, "Assist overlay must share cached material")
		var surface: Vector3 = board.get_tile_surface_world_pos(tile_a)
		t.assert_true(
			absf(first_mesh.position.y - (surface.y + BoardView.ASSIST_Y_OFFSET)) < 0.002,
			"Assist overlay node must sit grounded at tile surface + ASSIST_Y_OFFSET"
		)

	# Idempotent for identical, duplicated, and out-of-bounds filtered copies.
	var same_with_noise: Array[Vector2i] = [tile_a, tile_b, tile_a, Vector2i(-1, -1)]
	board.set_assist_overlay(same_with_noise)
	t.assert_eq(board._assist_overlay_root.get_child(0), first_assist_node, "Filtered identical assist overlay must early-return")
	t.assert_eq(board._assist_overlay_root.get_child_count(), 2, "Assist overlay child count must stay stable")
	t.assert_eq(board.get_assist_overlay_tiles(), initial_tiles, "Normalized assist tiles should preserve unique in-bounds tiles")

	# Fog filters unrevealed tiles and re-filters when visibility updates.
	var visible_tiles: Array[Vector2i] = [tile_a]
	var explored_tiles: Array[Vector2i] = [tile_a]
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 1, "Assist overlay must skip unrevealed fog tiles")
	t.assert_eq(board.get_assist_overlay_tiles(), [tile_a], "Assist overlay getter must reflect fog-filtered tiles")
	t.assert_null(
		board._assist_overlay_root.get_node_or_null("AssistTile_%d_%d" % [tile_b.x, tile_b.y]),
		"Unrevealed assist tile should have no overlay node"
	)
	var revealed_tiles: Array[Vector2i] = [tile_a, tile_b]
	board.set_fog_visibility(revealed_tiles, revealed_tiles, true)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 2, "Revealing fog tile should restore assist overlay node")
	t.assert_eq(board.get_assist_overlay_tiles(), initial_tiles, "Revealed assist tiles should return to full active list")
	board.set_fog_visibility(visible_tiles, explored_tiles, true)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 1, "Re-fogging should hide assist overlay again")
	board.set_fog_visibility([], explored_tiles, false)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 2, "Disabling fog should restore all requested assist overlay tiles")

	# clear_action_overlays clears nodes and cache; same input rebuilds fresh nodes.
	board.clear_action_overlays()
	t.assert_eq(board._assist_overlay_root.get_child_count(), 0, "clear_action_overlays must clear assist overlay nodes")
	t.assert_empty(board.get_assist_overlay_tiles(), "clear_action_overlays must clear assist overlay cache")
	board.set_assist_overlay(initial_tiles)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 2, "Assist overlay must rebuild after clear_action_overlays")
	t.assert_ne(board._assist_overlay_root.get_child(0), first_assist_node, "Rebuilt assist overlay should create fresh nodes")

	# build_from_state clears assist overlay state cleanly.
	board.build_from_state(state)
	t.assert_eq(board._assist_overlay_root.get_child_count(), 0, "build_from_state must clear assist overlay nodes")
	t.assert_empty(board.get_assist_overlay_tiles(), "build_from_state must clear assist overlay tiles")
	board.free()


func _make_synthetic_shrine_scene() -> PackedScene:
	var root: Node3D = Node3D.new()
	root.name = "SyntheticShrine"
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = "ShrineMesh"
	mesh_inst.mesh = BoxMesh.new()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh_inst)
	mesh_inst.owner = root
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	root.free()
	if err != OK:
		return null
	return packed


func _free_view_node_immediate(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent_node: Node = node.get_parent()
	if parent_node != null:
		parent_node.remove_child(node)
	node.free()


func _assert_shrine_meshes_cast_shadows(t: TestContext, node: Node, label: String) -> int:
	var count: int = 0
	var mesh_inst: MeshInstance3D = node as MeshInstance3D
	if mesh_inst != null:
		count += 1
		t.assert_eq(
			mesh_inst.cast_shadow,
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
			"%s mesh '%s' must cast shadows" % [label, mesh_inst.name]
		)
	for child: Node in node.get_children():
		count += _assert_shrine_meshes_cast_shadows(t, child, label)
	return count


func _test_board_seize_marker_shrine(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var map_def: MapDef = reg.get_map_def("glacier_keep")
	t.assert_not_null(map_def, "glacier_keep seize map should be available")
	if map_def == null:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		t.assert_not_null(tree, "Engine.get_main_loop() must return a SceneTree")
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "glacier_keep", 1337)
	var target_tile: Vector2i = state.get_objective_target_tile()
	t.assert_true(target_tile.x >= 0 and target_tile.y >= 0, "glacier_keep should expose a seize target tile")

	# Actual board path: SeizeRing/SeizeCore always exist; SeizeShrine mounts when
	# the optional prop_seize_shrine.glb is available.
	var board: BoardView = BoardView.new()
	board.name = "SeizeMarkerTestBoard"
	tree.root.add_child(board)
	board.build_from_state(state)
	var marker_root: Node3D = board._seize_marker_root
	t.assert_not_null(marker_root, "BoardView must build SeizeObjectiveMarker")
	if marker_root == null:
		_free_view_node_immediate(board)
		return
	var surface: Vector3 = board.get_tile_surface_world_pos(target_tile)
	var ring: Node = marker_root.get_node_or_null("SeizeRing")
	var core: Node = marker_root.get_node_or_null("SeizeCore")
	t.assert_not_null(ring, "SeizeObjectiveMarker must keep SeizeRing")
	t.assert_not_null(core, "SeizeObjectiveMarker must keep SeizeCore")
	t.assert_true(
		ring is MeshInstance3D,
		"SeizeRing should remain a MeshInstance3D when shrine mounts alongside it"
	)
	t.assert_true(
		core is MeshInstance3D,
		"SeizeCore should remain a MeshInstance3D when shrine mounts alongside it"
	)

	var shrine_path_exists: bool = ResourceLoader.exists(BoardView.SEIZE_SHRINE_GLB_PATH)
	var shrine: Node3D = marker_root.get_node_or_null("SeizeShrine") as Node3D
	if shrine_path_exists:
		t.assert_not_null(shrine, "SeizeShrine must mount when prop_seize_shrine.glb exists")
		if shrine != null:
			var expected_pos: Vector3 = Vector3(surface.x, surface.y + 0.005, surface.z)
			t.assert_true(
				shrine.position.distance_to(expected_pos) < 0.001,
				"SeizeShrine must sit at the seize tile surface with 0.005 Y lift"
			)
			var mesh_count: int = _assert_shrine_meshes_cast_shadows(t, shrine, "SeizeShrine")
			t.assert_gt(float(mesh_count), 0.0, "SeizeShrine glb must contain at least one MeshInstance3D")
	else:
		t.assert_null(shrine, "SeizeShrine must be omitted when prop_seize_shrine.glb is absent")

	var child_count_before_rebuild: int = marker_root.get_child_count()
	var shrine_before_rebuild: Node3D = shrine
	board.build_from_state(state)
	marker_root = board._seize_marker_root
	t.assert_not_null(marker_root.get_node_or_null("SeizeRing"), "Rebuild must recreate SeizeRing")
	t.assert_not_null(marker_root.get_node_or_null("SeizeCore"), "Rebuild must recreate SeizeCore")
	t.assert_eq(
		marker_root.get_child_count(),
		child_count_before_rebuild,
		"Seize marker rebuild must keep child count stable without duplicating shrine nodes"
	)
	var shrine_after_rebuild: Node3D = marker_root.get_node_or_null("SeizeShrine") as Node3D
	if shrine_path_exists:
		t.assert_not_null(shrine_after_rebuild, "Rebuild must recreate SeizeShrine")
		if shrine_after_rebuild != null and shrine_before_rebuild != null:
			t.assert_ne(
				shrine_after_rebuild,
				shrine_before_rebuild,
				"Rebuild must create a fresh SeizeShrine instance"
			)
			t.assert_null(
				shrine_before_rebuild.get_parent(),
				"Old SeizeShrine must detach from marker root on rebuild"
			)
	else:
		t.assert_null(shrine_after_rebuild, "Rebuild without shrine asset must not create SeizeShrine")

	# Rebuild again to verify descendant count stays bounded and no duplicates leak.
	var descendants_after_first_rebuild: int = _count_descendants(board)
	board.build_from_state(state)
	t.assert_eq(
		_count_descendants(board),
		descendants_after_first_rebuild,
		"Repeated seize marker rebuilds must not leak descendants"
	)
	_free_view_node_immediate(board)

	# Simulated asset-absent build: ring/core still render cleanly with no shrine.
	var board_no_shrine: BoardView = BoardView.new()
	board_no_shrine.name = "SeizeMarkerNoShrineBoard"
	board_no_shrine._seize_shrine_probed = true
	board_no_shrine._seize_shrine_scene = null
	tree.root.add_child(board_no_shrine)
	board_no_shrine.build_from_state(state)
	t.assert_not_null(
		board_no_shrine._seize_marker_root.get_node_or_null("SeizeRing"),
		"Asset-absent board must still render SeizeRing"
	)
	t.assert_not_null(
		board_no_shrine._seize_marker_root.get_node_or_null("SeizeCore"),
		"Asset-absent board must still render SeizeCore"
	)
	t.assert_null(
		board_no_shrine._seize_marker_root.get_node_or_null("SeizeShrine"),
		"Asset-absent board must omit SeizeShrine cleanly"
	)
	_free_view_node_immediate(board_no_shrine)

	# Synthetic cached shrine build: verifies mounting/position/shadows regardless
	# of whether the real .glb is imported in this environment.
	var synthetic_scene: PackedScene = _make_synthetic_shrine_scene()
	t.assert_not_null(synthetic_scene, "Synthetic shrine PackedScene should build")
	if synthetic_scene != null:
		var board_synthetic: BoardView = BoardView.new()
		board_synthetic.name = "SeizeMarkerSyntheticBoard"
		board_synthetic._seize_shrine_probed = true
		board_synthetic._seize_shrine_scene = synthetic_scene
		tree.root.add_child(board_synthetic)
		board_synthetic.build_from_state(state)
		var synth_shrine: Node3D = board_synthetic._seize_marker_root.get_node_or_null("SeizeShrine") as Node3D
		t.assert_not_null(synth_shrine, "Cached synthetic shrine must instantiate as SeizeShrine")
		if synth_shrine != null:
			t.assert_eq(
				synth_shrine.get_parent(),
				board_synthetic._seize_marker_root,
				"SeizeShrine must mount inside SeizeObjectiveMarker root"
			)
			var synth_surface: Vector3 = board_synthetic.get_tile_surface_world_pos(target_tile)
			var synth_expected: Vector3 = Vector3(synth_surface.x, synth_surface.y + 0.005, synth_surface.z)
			t.assert_true(
				synth_shrine.position.distance_to(synth_expected) < 0.001,
				"Synthetic SeizeShrine must sit at surface + 0.005 Y"
			)
			var synth_meshes: int = _assert_shrine_meshes_cast_shadows(t, synth_shrine, "SyntheticSeizeShrine")
			t.assert_gt(float(synth_meshes), 0.0, "Synthetic shrine must enable shadows on child meshes")
		_free_view_node_immediate(board_synthetic)


func _build_combat_events(state: BattleState) -> Array[Dictionary]:
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	var p1_hp: int = p1.hp if p1 != null else 20
	var e1_hp: int = e1.hp if e1 != null else 20
	var e1_after_crit: int = maxi(0, e1_hp - 12)
	var events: Array[Dictionary] = [
		{
			"type": "reinforcements_arrived",
			"turn": 2,
			"faction": "enemy",
			"unit_ids": ["reinforcement_test"],
		},
		{
			"type": "combat_started",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"distance": 1,
			"attacker_hp_before": p1_hp,
			"defender_hp_before": e1_hp,
			"attacker_weapon_id": "iron_sword",
			"defender_weapon_id": "iron_axe",
		},
		{
			"type": "combat_strike",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"weapon_id": "iron_sword",
			"hit": false,
			"crit": false,
			"damage": 0,
			"target_hp_before": e1_hp,
			"target_hp_after": e1_hp,
		},
		{
			"type": "combat_strike",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"weapon_id": "iron_sword",
			"hit": true,
			"crit": true,
			"damage": 12,
			"target_hp_before": e1_hp,
			"target_hp_after": e1_after_crit,
		},
	]
	return events
