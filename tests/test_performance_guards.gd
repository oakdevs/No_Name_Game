extends RefCounted
## Headless performance & stability regression guards.
## Uses generous CI-safe budgets plus structural invariants (determinism,
## snapshot roundtrip, bounded node counts, no leaked children).

const REGISTRY_SETUP_BUDGET_MS: float = 10000.0
const PATHFINDING_AI_BUDGET_MS: float = 5000.0
const MINIMAP_UPDATE_BUDGET_MS: float = 2000.0
const CAMERA_PICK_BUDGET_MS: float = 2000.0
const BOARD_MAX_DESCENDANTS: int = 25000
const HUD_MAX_DESCENDANTS: int = 2000
const BOARD_BUILD_BUDGET_MS: float = 8000.0
const AI_STRESS_COMMANDS: int = 12
const MINIMAP_UPDATE_ITERATIONS: int = 120
const FOG_UPDATE_ITERATIONS: int = 30
const FOG_SAME_ARRAY_CALLS: int = 8
const FOG_UPDATE_BUDGET_MS: float = 2000.0
const FOG_MINIMAP_ITERATIONS: int = 60
const FOG_MINIMAP_BUDGET_MS: float = 2000.0
const FOG_MAX_MESHES: int = 2
const FOG_MAX_OVERLAY_CHILDREN: int = 4
const PROGRESS_ROUNDTRIP_BUDGET_MS: float = 2000.0
const DIFFICULTY_SETUP_BUDGET_MS: float = 10000.0
const AUDIO_SYNTH_BUDGET_MS: float = 4000.0
const PROGRESS_STRESS_CYCLES: int = 8
const TEMP_PROGRESS_PATH: String = "user://test_performance_guards_progress.json"
const DIFFICULTY_IDS: Array[String] = ["story", "normal", "trial"]


func run_tests(t: TestContext) -> void:
	_cleanup_file(TEMP_PROGRESS_PATH)

	t.run_case("registry_load_and_state_setup_all_maps_budget", func() -> void:
		_test_registry_load_and_state_setup_all_maps_budget(t)
	)
	t.run_case("pathfinding_danger_zone_and_ai_stress_determinism", func() -> void:
		_test_pathfinding_danger_zone_and_ai_stress_determinism(t)
	)
	t.run_case("board_view_build_rebuild_node_budget", func() -> void:
		_test_board_view_build_rebuild_node_budget(t)
	)
	t.run_case("fog_of_war_board_and_minimap_stability", func() -> void:
		_test_fog_of_war_board_and_minimap_stability(t)
	)
	t.run_case("tactical_camera_bounds_zoom_and_picking_smoke", func() -> void:
		_test_tactical_camera_bounds_zoom_and_picking_smoke(t)
	)
	t.run_case("battle_hud_minimap_snapshot_scalability", func() -> void:
		_test_battle_hud_minimap_snapshot_scalability(t)
	)
	t.run_case("difficulty_setup_and_progress_manager_budget", func() -> void:
		_test_difficulty_setup_and_progress_manager_budget(t)
	)
	t.run_case("music_and_ambience_synthesis_budget_and_cleanup", func() -> void:
		_test_music_and_ambience_synthesis_budget_and_cleanup(t)
	)
	t.run_case("scene_tree_mount_unmount_lifecycle_smoke", func() -> void:
		_test_scene_tree_mount_unmount_lifecycle_smoke(t)
	)

	_cleanup_file(TEMP_PROGRESS_PATH)


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must load all packs with 0 errors")
	return reg


func _collect_map_infos(reg: DataRegistry) -> Array[Dictionary]:
	var infos: Array[Dictionary] = []
	for map_id: String in reg.list_ids("maps"):
		var map_def: MapDef = reg.get_map_def(map_id)
		if map_def == null:
			continue
		infos.append({
			"id": map_id,
			"width": map_def.width,
			"height": map_def.height,
			"area": map_def.width * map_def.height,
			"def": map_def,
		})
	return infos


func _pick_extreme_map(infos: Array[Dictionary], want_largest: bool) -> Dictionary:
	var best: Dictionary = {}
	for info: Dictionary in infos:
		if best.is_empty():
			best = info
			continue
		var area: int = int(info.get("area", 0))
		var best_area: int = int(best.get("area", 0))
		if want_largest:
			if area > best_area or (area == best_area and String(info.get("id", "")) > String(best.get("id", ""))):
				best = info
		else:
			if area < best_area or (area == best_area and String(info.get("id", "")) < String(best.get("id", ""))):
				best = info
	return best


func _make_state(reg: DataRegistry, map_id: String, rng_seed: int) -> BattleState:
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, rng_seed)
	return state


func _count_descendants(node: Node, include_self: bool = false) -> int:
	if node == null:
		return 0
	var total: int = 1 if include_self else 0
	for child: Node in node.get_children():
		total += 1 + _count_descendants(child, true)
	return total


func _tile_array_signature(tiles: Array[Vector2i]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for tile: Vector2i in tiles:
		parts.append("%d:%d" % [tile.x, tile.y])
	parts.sort()
	return ",".join(parts)


func _reachable_signature(reachable: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key: Variant in reachable.keys():
		var tile: Vector2i = key as Vector2i
		parts.append("%d:%d=%d" % [tile.x, tile.y, int(reachable[key])])
	parts.sort()
	return ",".join(parts)


func _cleanup_file(user_path: String) -> void:
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(user_path))


func _select_fog_maps(infos: Array[Dictionary]) -> Array[Dictionary]:
	var fog_infos: Array[Dictionary] = []
	for info: Dictionary in infos:
		var map_def: MapDef = info.get("def", null) as MapDef
		if map_def != null and map_def.fog_of_war:
			fog_infos.append(info)
	return fog_infos


func _contains_tile(tiles: Array[Vector2i], tile: Vector2i) -> bool:
	for existing: Vector2i in tiles:
		if existing == tile:
			return true
	return false


func _append_unique_tile(tiles: Array[Vector2i], tile: Vector2i) -> void:
	if not _contains_tile(tiles, tile):
		tiles.append(tile)


func _build_fog_arrays(state: BattleState) -> Dictionary:
	var vis_a: Array[Vector2i] = state.get_visible_tiles("player")
	var vis_b: Array[Vector2i] = state.get_visible_tiles("enemy")
	if vis_a.is_empty():
		vis_a = [Vector2i(0, 0), Vector2i(1, 0)]
	if vis_b.is_empty() or vis_b == vis_a:
		vis_b = []
		var width: int = maxi(1, state.grid.width)
		var height: int = maxi(1, state.grid.height)
		for tile: Vector2i in vis_a:
			_append_unique_tile(vis_b, Vector2i((tile.x + width / 2) % width, (tile.y + height / 2) % height))

	var exp_a: Array[Vector2i] = []
	for tile: Vector2i in vis_a:
		_append_unique_tile(exp_a, tile)
	var exp_b: Array[Vector2i] = []
	for tile: Vector2i in vis_b:
		_append_unique_tile(exp_b, tile)
	for y: int in range(state.grid.height):
		for x: int in range(state.grid.width):
			var pos: Vector2i = Vector2i(x, y)
			if ((x + y) % 2) == 0:
				_append_unique_tile(exp_a, pos)
			else:
				_append_unique_tile(exp_b, pos)
	return {
		"vis_a": vis_a,
		"vis_b": vis_b,
		"exp_a": exp_a,
		"exp_b": exp_b,
	}


func _count_meshes(node: Node) -> int:
	if node == null:
		return 0
	var total: int = 1 if node is MeshInstance3D else 0
	for child: Node in node.get_children():
		total += _count_meshes(child)
	return total


func _child_instance_ids(node: Node) -> Array[int]:
	var ids: Array[int] = []
	if node == null:
		return ids
	for child: Node in node.get_children():
		ids.append(child.get_instance_id())
	return ids


func _pick_audio_ids(
	available: PackedStringArray,
	preferred: Array[String],
	limit: int
) -> Array[String]:
	var result: Array[String] = []
	for preferred_id: String in preferred:
		if result.size() >= limit:
			break
		if available.has(preferred_id) and not result.has(preferred_id):
			result.append(preferred_id)
	for available_id: String in available:
		if result.size() >= limit:
			break
		if not result.has(available_id):
			result.append(available_id)
	return result


func _pop_next_ai_command(
	state: BattleState,
	pending_queue: Array[BattleCommand]
) -> BattleCommand:
	if state == null or state.battle_over:
		return null
	if not pending_queue.is_empty():
		var queued: BattleCommand = pending_queue[0]
		pending_queue.remove_at(0)
		return queued

	var active_faction: String = state.get_current_faction()
	if active_faction == "":
		return null

	var next_actor: UnitInstance = null
	for unit: UnitInstance in state.get_faction_units(active_faction, true):
		if state.can_unit_act(unit.unit_id):
			next_actor = unit
			break

	if next_actor == null:
		return BattleCommand.end_phase()

	var plan: Array[BattleCommand] = AiController.decide_unit_actions(state, next_actor.unit_id)
	if plan.is_empty():
		return BattleCommand.wait(next_actor.unit_id)

	var first: BattleCommand = plan[0]
	for i: int in range(1, plan.size()):
		pending_queue.append(plan[i])
	return first


func _run_ai_steps(state: BattleState, max_steps: int) -> Dictionary:
	var pending_queue: Array[BattleCommand] = []
	var issued: Array[Dictionary] = []
	var steps: int = 0
	var error_message: String = ""

	while steps < max_steps and not state.battle_over:
		var cmd: BattleCommand = _pop_next_ai_command(state, pending_queue)
		if cmd == null:
			break
		issued.append(cmd.serialize())
		var res: Dictionary = state.execute(cmd)
		if not bool(res.get("ok", false)):
			error_message = "%s(%s): %s" % [
				cmd.type, cmd.actor_id, String(res.get("error", ""))
			]
			break
		steps += 1

	return {
		"steps": steps,
		"commands": issued,
		"error": error_message,
	}


func _test_registry_load_and_state_setup_all_maps_budget(t: TestContext) -> void:
	var start_usec: int = Time.get_ticks_usec()
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "DataRegistry.load_all() must report zero errors")

	var map_ids: PackedStringArray = reg.list_ids("maps")
	t.assert_gt(float(map_ids.size()), 0.0, "Registry must expose at least one map")

	var roundtrips_checked: int = 0
	for map_idx: int in range(map_ids.size()):
		var map_id: String = map_ids[map_idx]
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def, "MapDef '%s' must exist" % map_id)
		if map_def == null:
			continue

		var rng_seed: int = 1300 + map_idx * 97
		var state: BattleState = _make_state(reg, map_id, rng_seed)
		t.assert_eq(state.map_id, map_id, "State map_id must match '%s'" % map_id)
		t.assert_eq(state.grid.width, map_def.width, "Grid width for '%s' must match MapDef" % map_id)
		t.assert_eq(state.grid.height, map_def.height, "Grid height for '%s' must match MapDef" % map_id)
		t.assert_eq(
			state.units.size(),
			map_def.spawns.size(),
			"State requires 1 spawned unit per MapDef.spawns entry on '%s'" % map_id
		)
		t.assert_eq(
			state.unit_order.size(),
			state.units.size(),
			"unit_order must cover every spawned unit on '%s'" % map_id
		)

		var expected_by_faction: Dictionary = {}
		for spawn_entry: Dictionary in map_def.spawns:
			var uid: String = String(spawn_entry.get("unit_id", ""))
			t.assert_true(
				state.get_unit(uid) != null,
				"Map '%s' must spawn unit '%s' from MapDef.spawns" % [map_id, uid]
			)
			var fac: String = String(spawn_entry.get("faction", ""))
			expected_by_faction[fac] = int(expected_by_faction.get(fac, 0)) + 1

		for fac_key: Variant in expected_by_faction.keys():
			var fac: String = String(fac_key)
			t.assert_eq(
				state.get_faction_units(fac, true).size(),
				int(expected_by_faction[fac_key]),
				"Map '%s' faction '%s' alive unit count must match spawns" % [map_id, fac]
			)

		# Snapshot dictionary roundtrip must reproduce the snapshot bit-for-bit.
		var snap: Dictionary = state.serialize_snapshot()
		var snap_json: String = JSON.stringify(snap)
		var restored: BattleState = _make_state(reg, map_id, rng_seed)
		restored.restore_snapshot(snap)
		t.assert_eq(
			JSON.stringify(restored.serialize_snapshot()),
			snap_json,
			"Snapshot restore_snapshot roundtrip must match on '%s'" % map_id
		)
		if snap.has("triggered_reinforcements"):
			var restored_snap: Dictionary = restored.serialize_snapshot()
			t.assert_true(
				restored_snap.has("triggered_reinforcements"),
				"Snapshot must preserve triggered_reinforcements on '%s'" % map_id
			)
		if state.has_method("get_objective_summary"):
			var summary: Variant = state.call("get_objective_summary")
			t.assert_true(
				summary is Dictionary,
				"get_objective_summary() must return a Dictionary on '%s'" % map_id
			)
		roundtrips_checked += 1

	t.assert_eq(
		roundtrips_checked,
		map_ids.size(),
		"Every registered map must be exercised by setup + snapshot roundtrip"
	)
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	print("    [perf] registry load + %d map setups/roundtrips: %.1f ms" % [map_ids.size(), elapsed_ms])
	t.assert_lt(
		elapsed_ms,
		REGISTRY_SETUP_BUDGET_MS,
		"Registry load + all map setups must stay under %.0f ms (took %.1f ms)" % [
			REGISTRY_SETUP_BUDGET_MS, elapsed_ms
		]
	)


func _test_pathfinding_danger_zone_and_ai_stress_determinism(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var infos: Array[Dictionary] = _collect_map_infos(reg)
	t.assert_gt(float(infos.size()), 0.0, "Expected at least one registered map")
	if infos.is_empty():
		return

	var largest: Dictionary = _pick_extreme_map(infos, true)
	var map_id: String = String(largest.get("id", ""))
	var rng_seed: int = 24680
	var start_usec: int = Time.get_ticks_usec()

	var state_a: BattleState = _make_state(reg, map_id, rng_seed)
	var state_b: BattleState = _make_state(reg, map_id, rng_seed)

	# Reachable tiles for the first living player unit must be deterministic.
	var player_units: Array[UnitInstance] = state_a.get_faction_units("player", true)
	t.assert_gt(float(player_units.size()), 0.0, "Largest map '%s' must have player units" % map_id)
	if not player_units.is_empty():
		var unit_id: String = player_units[0].unit_id
		var reach_a: Dictionary = state_a.get_reachable_tiles(unit_id)
		var reach_b: Dictionary = state_b.get_reachable_tiles(unit_id)
		t.assert_gt(
			float(reach_a.size()),
			0.0,
			"Reachable tiles for '%s' on '%s' must be non-empty" % [unit_id, map_id]
		)
		t.assert_eq(
			reach_a.size(),
			reach_b.size(),
			"Reachable tile count must be deterministic for same seed on '%s'" % map_id
		)
		t.assert_eq(
			_reachable_signature(reach_a),
			_reachable_signature(reach_b),
			"Reachable tile/cost map must be deterministic for same seed on '%s'" % map_id
		)

		# Pathfinding query smoke: pick a reachable destination and validate path.
		var dest: Vector2i = Vector2i(-1, -1)
		for key: Variant in reach_a.keys():
			var tile: Vector2i = key as Vector2i
			if tile != player_units[0].pos:
				dest = tile
				break
		if dest != Vector2i(-1, -1):
			var path: Array[Vector2i] = state_a.find_move_path(unit_id, dest)
			t.assert_gte(float(path.size()), 2.0, "find_move_path must return a path to a reachable tile")
			if path.size() >= 2:
				t.assert_eq(path[0], player_units[0].pos, "Path must start at unit position")
				t.assert_eq(path[path.size() - 1], dest, "Path must end at destination")

	# Enemy danger zone must be deterministic and non-empty on populated maps.
	var danger_a: Array[Vector2i] = state_a.get_danger_zone("enemy")
	var danger_b: Array[Vector2i] = state_b.get_danger_zone("enemy")
	t.assert_gt(
		float(danger_a.size()),
		0.0,
		"Enemy danger zone on '%s' must be non-empty" % map_id
	)
	t.assert_eq(
		danger_a.size(),
		danger_b.size(),
		"Danger zone sizes must match across fresh states with same seed on '%s'" % map_id
	)
	t.assert_eq(
		_tile_array_signature(danger_a),
		_tile_array_signature(danger_b),
		"Danger zone tiles must be deterministic across fresh states on '%s'" % map_id
	)

	# Run several AI commands on both fresh states and assert deterministic outcome.
	var run_a: Dictionary = _run_ai_steps(state_a, AI_STRESS_COMMANDS)
	var run_b: Dictionary = _run_ai_steps(state_b, AI_STRESS_COMMANDS)
	var steps_a: int = int(run_a.get("steps", 0))
	var steps_b: int = int(run_b.get("steps", 0))
	var error_a: String = String(run_a.get("error", ""))
	var error_b: String = String(run_b.get("error", ""))

	t.assert_eq(error_a, "", "AI stress commands must execute without error on '%s': %s" % [map_id, error_a])
	t.assert_eq(error_b, "", "Determinism mirror AI run must execute without error on '%s': %s" % [map_id, error_b])
	t.assert_gt(float(steps_a), 0.0, "AI stress run must execute at least one command on '%s'" % map_id)
	t.assert_eq(steps_a, steps_b, "Both fresh states must execute the same number of AI steps")
	t.assert_eq(
		JSON.stringify(run_a.get("commands", [])),
		JSON.stringify(run_b.get("commands", [])),
		"AI command sequences must be deterministic for same seed on '%s'" % map_id
	)
	t.assert_eq(
		JSON.stringify(state_a.serialize_snapshot()),
		JSON.stringify(state_b.serialize_snapshot()),
		"Final states after identical AI sequences must match bit-for-bit on '%s'" % map_id
	)

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	print("    [perf] largest map '%s' pathfinding+danger+%d AI steps x2: %.1f ms" % [
		map_id, steps_a, elapsed_ms
	])
	t.assert_lt(
		elapsed_ms,
		PATHFINDING_AI_BUDGET_MS,
		"Pathfinding/danger zone/AI stress must stay under %.0f ms (took %.1f ms)" % [
			PATHFINDING_AI_BUDGET_MS, elapsed_ms
		]
	)


func _test_board_view_build_rebuild_node_budget(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var reg: DataRegistry = _load_registry(t)
	var infos: Array[Dictionary] = _collect_map_infos(reg)
	t.assert_gt(float(infos.size()), 0.0, "Expected at least one registered map")
	if infos.is_empty():
		return

	var largest: Dictionary = _pick_extreme_map(infos, true)
	var smallest: Dictionary = _pick_extreme_map(infos, false)
	var root_baseline: int = tree.root.get_child_count()

	var board: BoardView = BoardView.new()
	board.name = "PerfGuardBoardView"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()

	var start_usec: int = Time.get_ticks_usec()
	var largest_id: String = String(largest.get("id", ""))
	var largest_state: BattleState = _make_state(reg, largest_id, 31337)
	board.build_from_state(largest_state)
	var largest_initial_descendants: int = _count_descendants(board)
	var largest_initial_children: int = board.get_child_count()

	# Repeat build_from_state three times; node counts must stabilize after rebuild 1.
	var largest_rebuild_counts: Array[int] = []
	for _i: int in range(3):
		board.build_from_state(largest_state)
		largest_rebuild_counts.append(_count_descendants(board))

	t.assert_gt(
		float(largest_initial_descendants),
		0.0,
		"BoardView must construct nodes for '%s'" % largest_id
	)
	t.assert_gt(largest_initial_children, 0, "BoardView must have rig child nodes for '%s'" % largest_id)
	t.assert_lt(
		float(largest_initial_descendants),
		float(BOARD_MAX_DESCENDANTS),
		"BoardView descendants for '%s' (%dx%d) must stay under %d (got %d)" % [
			largest_id, int(largest.get("width", 0)), int(largest.get("height", 0)),
			BOARD_MAX_DESCENDANTS, largest_initial_descendants
		]
	)
	t.assert_eq(
		largest_rebuild_counts[1],
		largest_rebuild_counts[0],
		"BoardView rebuild #2 node count must equal rebuild #1 (no node leak) on '%s': %d vs %d" % [
			largest_id, largest_rebuild_counts[1], largest_rebuild_counts[0]
		]
	)
	t.assert_eq(
		largest_rebuild_counts[2],
		largest_rebuild_counts[0],
		"BoardView rebuild #3 node count must equal rebuild #1 (no node leak) on '%s': %d vs %d" % [
			largest_id, largest_rebuild_counts[2], largest_rebuild_counts[0]
		]
	)
	t.assert_lt(
		float(largest_rebuild_counts[2]),
		float(BOARD_MAX_DESCENDANTS),
		"BoardView descendants after rebuilds for '%s' must stay under %d (got %d)" % [
			largest_id, BOARD_MAX_DESCENDANTS, largest_rebuild_counts[2]
		]
	)

	# Same bounds + rebuild stability check on the smallest registered map.
	var smallest_id: String = String(smallest.get("id", ""))
	var smallest_state: BattleState = _make_state(reg, smallest_id, 31338)
	board.build_from_state(smallest_state)
	var smallest_initial_descendants: int = _count_descendants(board)
	var smallest_initial_children: int = board.get_child_count()
	var smallest_rebuild_counts: Array[int] = []
	for _i: int in range(3):
		board.build_from_state(smallest_state)
		smallest_rebuild_counts.append(_count_descendants(board))

	# Include a fog-of-war board build + alternating fog overlay rebuilds in the same budget.
	var fog_infos: Array[Dictionary] = _select_fog_maps(infos)
	var fog_id: String = "none"
	var fog_initial_descendants: int = 0
	var fog_after_fog_descendants: int = 0
	if not fog_infos.is_empty():
		var fog_largest: Dictionary = _pick_extreme_map(fog_infos, true)
		fog_id = String(fog_largest.get("id", ""))
		var fog_state: BattleState = _make_state(reg, fog_id, 31339)
		var fog_arrays: Dictionary = _build_fog_arrays(fog_state)
		var fog_vis_a: Array[Vector2i] = fog_arrays["vis_a"] as Array[Vector2i]
		var fog_vis_b: Array[Vector2i] = fog_arrays["vis_b"] as Array[Vector2i]
		var fog_exp_a: Array[Vector2i] = fog_arrays["exp_a"] as Array[Vector2i]
		var fog_exp_b: Array[Vector2i] = fog_arrays["exp_b"] as Array[Vector2i]
		board.build_from_state(fog_state)
		fog_initial_descendants = _count_descendants(board)
		for fog_step: int in range(8):
			if fog_step % 2 == 0:
				board.set_fog_visibility(fog_vis_a, fog_exp_a, true)
			else:
				board.set_fog_visibility(fog_vis_b, fog_exp_b, true)
		board.set_fog_visibility([], [], false)
		fog_after_fog_descendants = _count_descendants(board)
		t.assert_lt(
			float(fog_initial_descendants),
			float(BOARD_MAX_DESCENDANTS),
			"Fog map BoardView descendants on '%s' must stay under %d (got %d)" % [
				fog_id, BOARD_MAX_DESCENDANTS, fog_initial_descendants
			]
		)
		t.assert_lt(
			float(fog_after_fog_descendants),
			float(BOARD_MAX_DESCENDANTS),
			"Fog map BoardView descendants after fog updates on '%s' must stay under %d (got %d)" % [
				fog_id, BOARD_MAX_DESCENDANTS, fog_after_fog_descendants
			]
		)
		t.assert_eq(
			fog_after_fog_descendants,
			fog_initial_descendants,
			"Disabling fog must restore BoardView descendant count on '%s'" % fog_id
		)

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	print(
		"    [perf] BoardView '%s' initial=%d rebuilds=%s; '%s' initial=%d rebuilds=%s; fog '%s' initial=%d post-fog=%d; total %.1f ms" % [
			largest_id,
			largest_initial_descendants,
			str(largest_rebuild_counts),
			smallest_id,
			smallest_initial_descendants,
			str(smallest_rebuild_counts),
			fog_id,
			fog_initial_descendants,
			fog_after_fog_descendants,
			elapsed_ms,
		]
	)

	t.assert_gt(
		float(smallest_initial_descendants),
		0.0,
		"BoardView must construct nodes for smallest map '%s'" % smallest_id
	)
	t.assert_gt(
		smallest_initial_children,
		0,
		"BoardView must have rig child nodes for smallest map '%s'" % smallest_id
	)
	t.assert_lt(
		float(smallest_initial_descendants),
		float(BOARD_MAX_DESCENDANTS),
		"BoardView descendants for smallest map '%s' must stay under %d (got %d)" % [
			smallest_id, BOARD_MAX_DESCENDANTS, smallest_initial_descendants
		]
	)
	t.assert_eq(
		smallest_rebuild_counts[1],
		smallest_rebuild_counts[0],
		"BoardView rebuild #2 node count must equal rebuild #1 on smallest map '%s'" % smallest_id
	)
	t.assert_eq(
		smallest_rebuild_counts[2],
		smallest_rebuild_counts[0],
		"BoardView rebuild #3 node count must equal rebuild #1 on smallest map '%s'" % smallest_id
	)
	t.assert_lt(
		elapsed_ms,
		BOARD_BUILD_BUDGET_MS,
		"BoardView builds/rebuilds + fog map build/fog updates must stay under %.0f ms (took %.1f ms)" % [
			BOARD_BUILD_BUDGET_MS, elapsed_ms
		]
	)

	# Free cleanly and restore root child count.
	var board_ref: WeakRef = weakref(board)
	if board.get_parent() != null:
		board.get_parent().remove_child(board)
	board.free()
	t.assert_null(board_ref.get_ref(), "BoardView must be freed cleanly after test")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"BoardView test must leave SceneTree.root child count unchanged"
	)


func _test_fog_of_war_board_and_minimap_stability(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var reg: DataRegistry = _load_registry(t)
	var infos: Array[Dictionary] = _collect_map_infos(reg)
	var fog_infos: Array[Dictionary] = _select_fog_maps(infos)
	if fog_infos.is_empty():
		print("    [perf] no fog_of_war maps registered; skipping fog guards")
		return
	t.assert_gt(float(fog_infos.size()), 0.0, "Expected at least one fog_of_war map when fog systems are active")

	var largest_fog: Dictionary = _pick_extreme_map(fog_infos, true)
	var largest_fog_id: String = String(largest_fog.get("id", ""))
	var root_baseline: int = tree.root.get_child_count()

	var board: BoardView = BoardView.new()
	board.name = "PerfGuardFogBoardView"
	tree.root.add_child(board)
	if not board.is_node_ready():
		board._ready()

	var maps_checked: int = 0
	for map_idx: int in range(fog_infos.size()):
		var info: Dictionary = fog_infos[map_idx]
		var map_id: String = String(info.get("id", ""))
		var state: BattleState = _make_state(reg, map_id, 6060 + map_idx * 37)
		t.assert_true(state.is_fog_enabled(), "Map '%s' should enable fog of war" % map_id)
		var fog_arrays: Dictionary = _build_fog_arrays(state)
		var vis_a: Array[Vector2i] = fog_arrays["vis_a"] as Array[Vector2i]
		var vis_b: Array[Vector2i] = fog_arrays["vis_b"] as Array[Vector2i]
		var exp_a: Array[Vector2i] = fog_arrays["exp_a"] as Array[Vector2i]
		var exp_b: Array[Vector2i] = fog_arrays["exp_b"] as Array[Vector2i]
		t.assert_true(vis_a != vis_b, "Fog test visibility arrays must differ on '%s'" % map_id)

		board.build_from_state(state)
		var descendants_pre_fog: int = _count_descendants(board)
		board.set_fog_visibility(vis_a, exp_a, true)

		t.assert_true(board.is_fog_enabled(), "BoardView fog should enable on '%s'" % map_id)
		var overlay_children: int = board.get_fog_overlay_child_count()
		var mesh_count: int = _count_meshes(board._fog_root)
		t.assert_gte(float(overlay_children), 1.0, "Fog overlay should have at least 1 mesh child on '%s'" % map_id)
		t.assert_lte(
			float(overlay_children),
			float(FOG_MAX_OVERLAY_CHILDREN),
			"Fog overlay child count must stay bounded on '%s' (got %d)" % [map_id, overlay_children]
		)
		t.assert_lte(
			float(mesh_count),
			float(FOG_MAX_MESHES),
			"Fog overlay must use at most %d merged mesh instances on '%s' (got %d)" % [
				FOG_MAX_MESHES, map_id, mesh_count
			]
		)
		t.assert_lt(
			float(_count_descendants(board)),
			float(BOARD_MAX_DESCENDANTS),
			"Fog-enabled BoardView descendants must stay under %d on '%s'" % [
				BOARD_MAX_DESCENDANTS, map_id
			]
		)

		# Identical same-array calls must early-return without rebuilding overlay children.
		var fog_start_usec: int = Time.get_ticks_usec()
		var ids_before: Array[int] = _child_instance_ids(board._fog_root)
		for _repeat: int in range(FOG_SAME_ARRAY_CALLS):
			board.set_fog_visibility(vis_a, exp_a, true)
		board.set_fog_visibility(vis_a.duplicate(), exp_a.duplicate(), true)
		t.assert_eq(
			_child_instance_ids(board._fog_root),
			ids_before,
			"Same-array set_fog_visibility calls must not rebuild overlay children on '%s'" % map_id
		)
		t.assert_eq(
			board.get_fog_overlay_child_count(),
			overlay_children,
			"Same-array fog calls must keep overlay child count stable on '%s'" % map_id
		)
		t.assert_lte(
			float(_count_meshes(board._fog_root)),
			float(FOG_MAX_MESHES),
			"Same-array fog calls must keep mesh count <= %d on '%s'" % [FOG_MAX_MESHES, map_id]
		)

		if map_id == largest_fog_id:
			for step: int in range(FOG_UPDATE_ITERATIONS):
				if step % 2 == 0:
					board.set_fog_visibility(vis_b, exp_b, true)
				else:
					board.set_fog_visibility(vis_a, exp_a, true)
				if step % 10 == 9:
					t.assert_lte(
						float(board.get_fog_overlay_child_count()),
						float(FOG_MAX_OVERLAY_CHILDREN),
						"Fog overlay children must stay bounded during alternating updates on '%s'" % map_id
					)
					t.assert_lte(
						float(_count_meshes(board._fog_root)),
						float(FOG_MAX_MESHES),
						"Fog overlay mesh count must stay bounded during alternating updates on '%s'" % map_id
					)
			var elapsed_ms: float = float(Time.get_ticks_usec() - fog_start_usec) / 1000.0
			print("    [perf] BoardView fog '%s' (%dx%d) same-array x%d + %d alternating updates: %.1f ms" % [
				map_id, state.grid.width, state.grid.height, FOG_SAME_ARRAY_CALLS + 1,
				FOG_UPDATE_ITERATIONS, elapsed_ms
			])
			t.assert_lt(
				elapsed_ms,
				FOG_UPDATE_BUDGET_MS,
				"Same-array + %d alternating fog visibility updates must stay under %.0f ms (took %.1f ms)" % [
					FOG_UPDATE_ITERATIONS, FOG_UPDATE_BUDGET_MS, elapsed_ms
				]
			)
			t.assert_lt(
				float(_count_descendants(board)),
				float(BOARD_MAX_DESCENDANTS),
				"BoardView descendants must stay under %d after fog updates on '%s'" % [
					BOARD_MAX_DESCENDANTS, map_id
				]
			)

			# Disabling fog (explicit false, non-empty arrays + false, empty visible + true) clears to 0.
			board.set_fog_visibility(vis_a, exp_a, false)
			t.assert_false(board.is_fog_enabled(), "Fog must disable when enabled=false on '%s'" % map_id)
			t.assert_eq(board.get_fog_overlay_child_count(), 0, "Disabling fog must leave 0 overlay children on '%s'" % map_id)
			t.assert_eq(_count_meshes(board._fog_root), 0, "Disabling fog must leave 0 fog meshes on '%s'" % map_id)
			t.assert_eq(
				_count_descendants(board),
				descendants_pre_fog,
				"Disabling fog must restore BoardView descendant count on '%s'" % map_id
			)

			board.set_fog_visibility(vis_a, exp_a, true)
			board.set_fog_visibility(vis_a, exp_a, false)
			t.assert_false(board.is_fog_enabled(), "Non-empty arrays with enabled=false must disable fog on '%s'" % map_id)
			t.assert_eq(board.get_fog_overlay_child_count(), 0, "Fog overlay must clear to 0 on enabled=false")

			board.set_fog_visibility([], [], true)
			t.assert_false(board.is_fog_enabled(), "Empty visible array with enabled=true must disable fog on '%s'" % map_id)
			t.assert_eq(board.get_fog_overlay_child_count(), 0, "Fog overlay must clear to 0 on empty visible array")
			t.assert_eq(
				_count_descendants(board),
				descendants_pre_fog,
				"Fog overlay disable paths must not leak descendants on '%s'" % map_id
			)
		else:
			board.set_fog_visibility([], [], false)
			t.assert_false(board.is_fog_enabled(), "Fog must disable cleanly on '%s'" % map_id)
			t.assert_eq(board.get_fog_overlay_child_count(), 0, "Fog overlay must clear to 0 on '%s'" % map_id)
			t.assert_eq(
				_count_descendants(board),
				descendants_pre_fog,
				"Disabling fog must restore BoardView descendants on '%s'" % map_id
			)
		maps_checked += 1

	t.assert_eq(maps_checked, fog_infos.size(), "Every registered fog_of_war map should be exercised")

	var board_ref: WeakRef = weakref(board)
	if board.get_parent() != null:
		board.get_parent().remove_child(board)
	board.free()
	t.assert_null(board_ref.get_ref(), "Fog BoardView must be freed cleanly")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"Fog BoardView test must leave SceneTree.root child count unchanged"
	)

	# Minimap fog overlay scalability on the largest fog map.
	var fog_state: BattleState = _make_state(reg, largest_fog_id, 7777)
	var fog_arrays: Dictionary = _build_fog_arrays(fog_state)
	var fog_vis_a: Array[Vector2i] = fog_arrays["vis_a"] as Array[Vector2i]
	var fog_vis_b: Array[Vector2i] = fog_arrays["vis_b"] as Array[Vector2i]
	var fog_exp_a: Array[Vector2i] = fog_arrays["exp_a"] as Array[Vector2i]
	var fog_exp_b: Array[Vector2i] = fog_arrays["exp_b"] as Array[Vector2i]

	var hud: BattleHud = BattleHud.new()
	hud.name = "PerfGuardFogHud"
	tree.root.add_child(hud)
	if not hud.is_node_ready():
		hud._ready()
	hud._ensure_ui_built()
	var hud_descendants_before: int = _count_descendants(hud)
	var hud_children_before: int = hud.get_child_count()

	var minimap_start_usec: int = Time.get_ticks_usec()
	var last_cursor: Vector2i = Vector2i.ZERO
	for i: int in range(FOG_MINIMAP_ITERATIONS):
		last_cursor = Vector2i(
			(i * 5) % maxi(1, fog_state.grid.width),
			(i * 3) % maxi(1, fog_state.grid.height)
		)
		if i % 2 == 0:
			hud.update_minimap(fog_state, last_cursor, fog_vis_a, fog_exp_a, true)
		else:
			hud.update_minimap(fog_state, last_cursor, fog_vis_b, fog_exp_b, true)
	var minimap_ms: float = float(Time.get_ticks_usec() - minimap_start_usec) / 1000.0
	print("    [perf] BattleHud %d fog minimap updates on '%s' (%dx%d): %.1f ms" % [
		FOG_MINIMAP_ITERATIONS, largest_fog_id, fog_state.grid.width, fog_state.grid.height, minimap_ms
	])
	t.assert_lt(
		minimap_ms,
		FOG_MINIMAP_BUDGET_MS,
		"%d fog minimap updates must stay under %.0f ms (took %.1f ms)" % [
			FOG_MINIMAP_ITERATIONS, FOG_MINIMAP_BUDGET_MS, minimap_ms
		]
	)
	t.assert_not_null(hud._minimap_canvas, "BattleHud must expose minimap canvas after fog updates")
	if hud._minimap_canvas != null:
		t.assert_eq(
			hud._minimap_canvas._grid_width,
			fog_state.grid.width,
			"Fog minimap canvas cached grid width must match battle grid width"
		)
		t.assert_eq(
			hud._minimap_canvas._grid_height,
			fog_state.grid.height,
			"Fog minimap canvas cached grid height must match battle grid height"
		)
		t.assert_true(
			hud._minimap_canvas.is_fog_enabled(),
			"Fog minimap overlay should be enabled after fog updates"
		)
		t.assert_eq(
			hud._minimap_canvas._cursor_tile,
			last_cursor,
			"Fog minimap canvas cursor must reflect the last update"
		)
	t.assert_eq(
		_count_descendants(hud),
		hud_descendants_before,
		"Fog minimap updates must not leak HUD descendant nodes"
	)
	t.assert_eq(
		hud.get_child_count(),
		hud_children_before,
		"Fog minimap updates must not leak direct HUD children"
	)

	# No-fog minimap update should cleanly disable fog overlay state.
	hud.update_minimap(fog_state, last_cursor)
	if hud._minimap_canvas != null:
		t.assert_false(
			hud._minimap_canvas.is_fog_enabled(),
			"Minimap fog overlay should disable when fog_enabled=false"
		)
	t.assert_eq(
		_count_descendants(hud),
		hud_descendants_before,
		"Disabling minimap fog must not leak HUD descendants"
	)

	var hud_ref: WeakRef = weakref(hud)
	if hud.get_parent() != null:
		hud.get_parent().remove_child(hud)
	hud.free()
	t.assert_null(hud_ref.get_ref(), "Fog BattleHud must be freed cleanly")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"Fog test must leave SceneTree.root child count unchanged"
	)


func _test_tactical_camera_bounds_zoom_and_picking_smoke(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var root_baseline: int = tree.root.get_child_count()
	var cam: TacticalCamera = TacticalCamera.new()
	cam.name = "PerfGuardCamera"
	tree.root.add_child(cam)
	if not cam.is_node_ready():
		cam._ready()

	cam.tile_origin_offset = Vector2(0.5, 0.5)
	cam.configure_bounds(24, 18, 1.0)

	t.assert_true(is_finite(cam.max_zoom_distance), "max_zoom_distance must be finite")
	t.assert_gte(
		cam.max_zoom_distance,
		cam.min_zoom_distance,
		"max_zoom_distance must be >= min_zoom_distance"
	)
	t.assert_gte(cam.min_zoom_distance, 0.5, "min_zoom_distance must stay in a sane positive range")
	t.assert_lte(cam.max_zoom_distance, 64.0, "max_zoom_distance must stay clamped to a sane upper bound")
	t.assert_gte(cam.max_zoom_distance, 20.0, "max_zoom_distance should allow framing a 24x18 board")

	# Rotate / quarter-turn operations stay bounded and finite.
	for i: int in range(12):
		if i % 2 == 0:
			cam.rotate_left()
		else:
			cam.rotate_right()
	var quarter: int = cam.get_yaw_quarter()
	t.assert_true(quarter >= 0 and quarter < TacticalCamera.QUARTER_COUNT, "Yaw quarter must stay in [0, 3]")
	cam.set_yaw_quarter(3, true)
	t.assert_eq(cam.get_yaw_quarter(), 3, "set_yaw_quarter(3) must select quarter 3")
	t.assert_true(is_finite(cam._target_yaw), "Target yaw must remain finite")

	# Zoom clamping under repeated and extreme zoom commands.
	for i: int in range(24):
		if i % 2 == 0:
			cam.zoom_in()
		else:
			cam.zoom_out()
	t.assert_gte(cam.get_zoom_distance(), cam.min_zoom_distance - 0.001, "Zoom must never go below min_zoom_distance")
	t.assert_lte(cam.get_zoom_distance(), cam.max_zoom_distance + 0.001, "Zoom must never exceed max_zoom_distance")
	cam.set_zoom_distance(-99999.0)
	t.assert_gte(cam.get_zoom_distance(), cam.min_zoom_distance - 0.001, "Extreme zoom-in must clamp to min_zoom_distance")
	cam.set_zoom_distance(99999.0)
	t.assert_lte(cam.get_zoom_distance(), cam.max_zoom_distance + 0.001, "Extreme zoom-out must clamp to max_zoom_distance")

	# Focus clamping must keep target focus inside the board bounds and finite.
	cam.focus_world_pos(Vector3(-99999.0, 0.0, -99999.0), true)
	var low_focus: Vector3 = cam.get_target_focus()
	t.assert_true(
		is_finite(low_focus.x) and is_finite(low_focus.y) and is_finite(low_focus.z),
		"Low clamped focus must be finite"
	)
	t.assert_gte(low_focus.x, -1.0, "Focus x must be clamped near the board left edge")
	t.assert_gte(low_focus.z, -1.0, "Focus z must be clamped near the board top edge")
	t.assert_lte(low_focus.x, 23.0, "Focus x must not stay far left of the board")

	cam.focus_world_pos(Vector3(99999.0, 0.0, 99999.0), true)
	var high_focus: Vector3 = cam.get_target_focus()
	t.assert_true(
		is_finite(high_focus.x) and is_finite(high_focus.y) and is_finite(high_focus.z),
		"High clamped focus must be finite"
	)
	t.assert_lte(high_focus.x, 25.0, "Focus x must be clamped near the board right edge")
	t.assert_lte(high_focus.z, 19.0, "Focus z must be clamped near the board bottom edge")
	t.assert_gte(high_focus.x, 1.0, "Focus x must not stay far right of the board")

	for _i: int in range(8):
		cam.pan_by_screen_delta(Vector2(1.0e6, -1.0e6))
	var pan_focus: Vector3 = cam.get_target_focus()
	t.assert_true(
		is_finite(pan_focus.x) and is_finite(pan_focus.y) and is_finite(pan_focus.z),
		"Pan focus must remain finite after huge deltas"
	)
	t.assert_true(
		pan_focus.x >= -1.0 and pan_focus.x <= 25.0 and pan_focus.z >= -1.0 and pan_focus.z <= 19.0,
		"Pan focus must remain clamped to board bounds (got %s)" % str(pan_focus)
	)
	cam.focus_world_pos(Vector3(12.0, 0.53, 9.0), true)
	cam.set_yaw_quarter(0, true)
	cam.set_zoom_distance(cam.default_zoom_distance)

	# Coordinate conversion roundtrip across corners & interior of the 24x18 board.
	var sample_tiles: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(23, 0),
		Vector2i(0, 17),
		Vector2i(23, 17),
		Vector2i(12, 9),
	]
	for tile: Vector2i in sample_tiles:
		t.assert_true(cam.is_tile_in_bounds(tile), "Sample tile %s must be in bounds" % str(tile))
		var world: Vector3 = cam.tile_to_world(tile, 0.53)
		t.assert_true(
			is_finite(world.x) and is_finite(world.y) and is_finite(world.z),
			"tile_to_world(%s) must be finite" % str(tile)
		)
		t.assert_eq(
			cam.world_to_tile(world),
			tile,
			"world_to_tile(tile_to_world(%s)) must roundtrip" % str(tile)
		)
	t.assert_false(cam.is_tile_in_bounds(Vector2i(-1, 0)), "Out-of-bounds tile must be rejected")
	t.assert_false(cam.is_tile_in_bounds(Vector2i(24, 17)), "Out-of-bounds x=24 must be rejected")

	var cam3d: Camera3D = cam.get_camera()
	t.assert_not_null(cam3d, "TacticalCamera must expose a Camera3D")
	if cam3d == null:
		if cam.get_parent() != null:
			cam.get_parent().remove_child(cam)
		cam.free()
		return

	# During test_runner._initialize(), SceneTree.root is not yet entered into the tree,
	# so camera viewport ray picking returns INVALID_TILE safely. Guard the live-viewport
	# ray assertions while always timing the repeated pick path.
	var camera_in_tree: bool = cam3d.is_inside_tree()
	if camera_in_tree:
		t.assert_not_null(cam3d.get_viewport(), "Camera3D must resolve a viewport in-tree")

	var view_size: Vector2 = Vector2(1280.0, 720.0)
	if camera_in_tree and cam3d.get_viewport() != null:
		var rect: Rect2 = cam3d.get_viewport().get_visible_rect()
		if rect.size.x > 0.0 and rect.size.y > 0.0:
			view_size = rect.size
	var sample_points: Array[Vector2] = [
		view_size * Vector2(0.5, 0.5),
		view_size * Vector2(0.4, 0.55),
		view_size * Vector2(0.6, 0.45),
		view_size * Vector2(0.5, 0.35),
		view_size * Vector2(0.5, 0.65),
	]

	var picks_start_usec: int = Time.get_ticks_usec()
	var valid_picks: int = 0
	var invalid_picks: int = 0
	for _iter: int in range(120):
		for pt: Vector2 in sample_points:
			var tile: Vector2i = cam.screen_to_tile(pt, 0.53)
			if tile == TacticalCamera.INVALID_TILE:
				invalid_picks += 1
				continue
			valid_picks += 1
			if tile.x < 0 or tile.x >= 24 or tile.y < 0 or tile.y >= 18:
				t.assert_true(
					false,
					"screen_to_tile(%s) returned out-of-bounds tile %s" % [str(pt), str(tile)]
				)
	var picks_ms: float = float(Time.get_ticks_usec() - picks_start_usec) / 1000.0
	print("    [perf] TacticalCamera 600 screen_to_tile picks (in_tree=%s): %.2f ms (%d valid, %d invalid)" % [
		str(camera_in_tree), picks_ms, valid_picks, invalid_picks
	])
	if camera_in_tree:
		t.assert_gte(
			float(valid_picks),
			1.0,
			"At least some screen_to_tile picks near viewport center should resolve to a board tile"
		)
	else:
		t.assert_eq(
			invalid_picks,
			600,
			"Out-of-tree screen_to_tile calls must fail safely with INVALID_TILE"
		)
	t.assert_lt(
		picks_ms,
		CAMERA_PICK_BUDGET_MS,
		"600 screen_to_tile picks must stay under %.0f ms (took %.2f ms)" % [
			CAMERA_PICK_BUDGET_MS, picks_ms
		]
	)

	var cam_ref: WeakRef = weakref(cam)
	if cam.get_parent() != null:
		cam.get_parent().remove_child(cam)
	cam.free()
	t.assert_null(cam_ref.get_ref(), "TacticalCamera must be freed cleanly")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"TacticalCamera test must leave SceneTree.root child count unchanged"
	)


func _test_battle_hud_minimap_snapshot_scalability(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var reg: DataRegistry = _load_registry(t)
	var infos: Array[Dictionary] = _collect_map_infos(reg)
	t.assert_gt(float(infos.size()), 0.0, "Expected at least one registered map")
	if infos.is_empty():
		return

	var largest: Dictionary = _pick_extreme_map(infos, true)
	var map_id: String = String(largest.get("id", ""))
	var state: BattleState = _make_state(reg, map_id, 5150)
	var root_baseline: int = tree.root.get_child_count()

	var hud: BattleHud = BattleHud.new()
	hud.name = "PerfGuardBattleHud"
	tree.root.add_child(hud)
	if not hud.is_node_ready():
		hud._ready()

	hud._ensure_ui_built()
	var descendants_before: int = _count_descendants(hud)
	var direct_children_before: int = hud.get_child_count()
	for _i: int in range(12):
		hud._ensure_ui_built()
	var descendants_after: int = _count_descendants(hud)
	var direct_children_after: int = hud.get_child_count()

	t.assert_gt(float(descendants_before), 0.0, "BattleHud must build UI nodes")
	t.assert_lt(
		float(descendants_before),
		float(HUD_MAX_DESCENDANTS),
		"BattleHud descendants must stay under %d (got %d)" % [
			HUD_MAX_DESCENDANTS, descendants_before
		]
	)
	t.assert_eq(
		descendants_after,
		descendants_before,
		"Repeated _ensure_ui_built() calls must not change HUD descendant count"
	)
	t.assert_eq(
		direct_children_after,
		direct_children_before,
		"Repeated _ensure_ui_built() calls must not add direct HUD children"
	)

	var start_usec: int = Time.get_ticks_usec()
	var last_cursor: Vector2i = Vector2i.ZERO
	for i: int in range(MINIMAP_UPDATE_ITERATIONS):
		last_cursor = Vector2i(
			(i * 7) % maxi(1, state.grid.width),
			(i * 5) % maxi(1, state.grid.height)
		)
		hud.update_minimap(state, last_cursor)
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	print("    [perf] BattleHud %d minimap updates on '%s' (%dx%d): %.1f ms" % [
		MINIMAP_UPDATE_ITERATIONS, map_id, state.grid.width, state.grid.height, elapsed_ms
	])

	t.assert_lt(
		elapsed_ms,
		MINIMAP_UPDATE_BUDGET_MS,
		"%d minimap snapshot updates must stay under %.0f ms (took %.1f ms)" % [
			MINIMAP_UPDATE_ITERATIONS, MINIMAP_UPDATE_BUDGET_MS, elapsed_ms
		]
	)
	t.assert_not_null(hud._minimap_canvas, "BattleHud must expose minimap canvas after build")
	if hud._minimap_canvas != null:
		t.assert_eq(
			hud._minimap_canvas._grid_width,
			state.grid.width,
			"Minimap canvas cached grid width must match battle grid width"
		)
		t.assert_eq(
			hud._minimap_canvas._grid_height,
			state.grid.height,
			"Minimap canvas cached grid height must match battle grid height"
		)
		t.assert_eq(
			hud._minimap_canvas._cursor_tile,
			last_cursor,
			"Minimap canvas cursor tile must reflect the latest update_minimap call"
		)
	t.assert_eq(
		_count_descendants(hud),
		descendants_before,
		"Minimap updates must not leak HUD child nodes"
	)

	var hud_ref: WeakRef = weakref(hud)
	if hud.get_parent() != null:
		hud.get_parent().remove_child(hud)
	hud.free()
	t.assert_null(hud_ref.get_ref(), "BattleHud must be freed cleanly")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"BattleHud test must leave SceneTree.root child count unchanged"
	)


func _test_difficulty_setup_and_progress_manager_budget(t: TestContext) -> void:
	_cleanup_file(TEMP_PROGRESS_PATH)

	var reg: DataRegistry = _load_registry(t)
	var map_ids: PackedStringArray = reg.list_ids("maps")
	t.assert_gt(float(map_ids.size()), 0.0, "Registry must expose at least one map")
	var progress_map_ids: PackedStringArray = map_ids
	progress_map_ids.sort()

	# --- ProgressManager record / save / load roundtrip on a temp user:// path ---
	var progress_start_usec: int = Time.get_ticks_usec()
	var pm: ProgressManager = ProgressManager.new()
	var progress_ok: bool = true
	for cycle: int in range(PROGRESS_STRESS_CYCLES):
		for map_idx: int in range(progress_map_ids.size()):
			var map_id: String = progress_map_ids[map_idx]
			var turns: int = 4 + ((map_idx + cycle) % 9)
			var rank: String = String(ProgressManager.RANK_ORDER[(map_idx + cycle) % ProgressManager.RANK_ORDER.size()])
			var difficulty: String = DIFFICULTY_IDS[(map_idx + cycle) % DIFFICULTY_IDS.size()]
			var record: Dictionary = pm.record_result(map_id, true, turns, rank, difficulty)
			if record.is_empty():
				progress_ok = false
		t.assert_true(pm.save_to_disk(TEMP_PROGRESS_PATH), "ProgressManager.save_to_disk should succeed (cycle %d)" % cycle)
		t.assert_true(FileAccess.file_exists(TEMP_PROGRESS_PATH), "Temp progress file should exist after save")
		var loaded: ProgressManager = ProgressManager.new()
		t.assert_true(
			loaded.load_from_disk(TEMP_PROGRESS_PATH),
			"ProgressManager.load_from_disk should succeed (cycle %d)" % cycle
		)
		t.assert_eq(
			loaded.list_cleared_maps(),
			progress_map_ids,
			"Loaded cleared map list should match all recorded maps (cycle %d)" % cycle
		)
		var sample_map_id: String = progress_map_ids[cycle % progress_map_ids.size()]
		t.assert_eq(
			JSON.stringify(loaded.get_map_record(sample_map_id)),
			JSON.stringify(pm.get_map_record(sample_map_id)),
			"Loaded map record must match recorded state for '%s' (cycle %d)" % [sample_map_id, cycle]
		)
	t.assert_true(progress_ok, "Every ProgressManager.record_result call should return a record")
	var progress_ms: float = float(Time.get_ticks_usec() - progress_start_usec) / 1000.0
	print("    [perf] ProgressManager %d cycles x %d maps save/load: %.1f ms" % [
		PROGRESS_STRESS_CYCLES, progress_map_ids.size(), progress_ms
	])
	t.assert_lt(
		progress_ms,
		PROGRESS_ROUNDTRIP_BUDGET_MS,
		"ProgressManager record/save/load roundtrip must stay under %.0f ms (took %.1f ms)" % [
			PROGRESS_ROUNDTRIP_BUDGET_MS, progress_ms
		]
	)
	_cleanup_file(TEMP_PROGRESS_PATH)
	t.assert_false(
		FileAccess.file_exists(TEMP_PROGRESS_PATH),
		"Temporary progress file must be deleted after ProgressManager roundtrip"
	)

	# --- BattleState setup + snapshot roundtrip across all maps x difficulties ---
	var setup_start_usec: int = Time.get_ticks_usec()
	var setups_checked: int = 0
	for map_idx: int in range(map_ids.size()):
		var map_id: String = map_ids[map_idx]
		var map_def: MapDef = reg.get_map_def(map_id)
		t.assert_not_null(map_def, "MapDef '%s' must exist" % map_id)
		if map_def == null:
			continue
		for diff_idx: int in range(DIFFICULTY_IDS.size()):
			var diff_id: String = DIFFICULTY_IDS[diff_idx]
			var state: BattleState = BattleState.new()
			state.difficulty_id = diff_id
			state.setup(reg, map_id, 9000 + map_idx * 131 + diff_idx * 17)
			t.assert_eq(state.map_id, map_id, "State map_id must match '%s'" % map_id)
			t.assert_eq(
				state.difficulty_id,
				diff_id,
				"Difficulty '%s' must persist through setup on '%s'" % [diff_id, map_id]
			)
			t.assert_eq(
				state.units.size(),
				map_def.spawns.size(),
				"Setup on '%s' (%s) must spawn every MapDef.spawns entry" % [map_id, diff_id]
			)

			var snap: Dictionary = state.serialize_snapshot()
			var snap_json: String = JSON.stringify(snap)
			t.assert_true(
				snap_json.length() > 0,
				"BattleState snapshot must be JSON-serializable on '%s' (%s)" % [map_id, diff_id]
			)
			var restored: BattleState = BattleState.new()
			restored.registry = reg
			restored.restore_snapshot(snap)
			t.assert_eq(
				JSON.stringify(restored.serialize_snapshot()),
				snap_json,
				"Exact snapshot roundtrip must match on '%s' (%s)" % [map_id, diff_id]
			)
			var parsed: Variant = JSON.parse_string(snap_json)
			t.assert_true(
				parsed is Dictionary,
				"JSON.parse_string must return a Dictionary snapshot on '%s' (%s)" % [map_id, diff_id]
			)
			if parsed is Dictionary:
				var json_restored: BattleState = BattleState.new()
				json_restored.registry = reg
				json_restored.restore_snapshot(parsed as Dictionary)
				t.assert_eq(
					json_restored.map_id,
					map_id,
					"JSON snapshot restore must preserve map_id on '%s' (%s)" % [map_id, diff_id]
				)
				t.assert_eq(
					json_restored.difficulty_id,
					diff_id,
					"JSON snapshot restore must preserve difficulty on '%s' (%s)" % [map_id, diff_id]
				)
				t.assert_eq(
					json_restored.units.size(),
					state.units.size(),
					"JSON snapshot restore must preserve unit count on '%s' (%s)" % [map_id, diff_id]
				)
				t.assert_eq(
					json_restored.grid.width,
					state.grid.width,
					"JSON snapshot restore must preserve grid width on '%s' (%s)" % [map_id, diff_id]
				)
				t.assert_eq(
					json_restored.grid.height,
					state.grid.height,
					"JSON snapshot restore must preserve grid height on '%s' (%s)" % [map_id, diff_id]
				)
			setups_checked += 1
	t.assert_eq(
		setups_checked,
		map_ids.size() * DIFFICULTY_IDS.size(),
		"Every registered map should be exercised across all difficulties"
	)
	var setup_ms: float = float(Time.get_ticks_usec() - setup_start_usec) / 1000.0
	print("    [perf] %d difficulty setups + snapshot JSON roundtrips across %d maps: %.1f ms" % [
		setups_checked, map_ids.size(), setup_ms
	])
	t.assert_lt(
		setup_ms,
		DIFFICULTY_SETUP_BUDGET_MS,
		"Setup + snapshot roundtrip across all maps/difficulties must stay under %.0f ms (took %.1f ms)" % [
			DIFFICULTY_SETUP_BUDGET_MS, setup_ms
		]
	)


func _test_music_and_ambience_synthesis_budget_and_cleanup(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var root_baseline: int = tree.root.get_child_count()
	var music: MusicLayer = MusicLayer.new()
	var ambience: AmbienceLayer = AmbienceLayer.new()
	tree.root.add_child(music)
	tree.root.add_child(ambience)
	if not music.is_node_ready():
		music._ready()
	if not ambience.is_node_ready():
		ambience._ready()

	var tracks: Array[String] = _pick_audio_ids(
		MusicLayer.TRACK_IDS,
		["battle", "title"],
		2
	)
	var biomes: Array[String] = _pick_audio_ids(
		AmbienceLayer.BIOMES,
		["plains", "frost", "ember"],
		3
	)
	t.assert_gt(float(tracks.size()), 0.0, "MusicLayer should expose at least one track")
	t.assert_gt(float(biomes.size()), 0.0, "AmbienceLayer should expose at least one biome")

	var start_usec: int = Time.get_ticks_usec()
	for track_id: String in tracks:
		t.assert_true(music.set_track(track_id, true), "MusicLayer.set_track('%s') should succeed" % track_id)
		music.start()
		var stream: AudioStreamWAV = music.get_track_stream(track_id)
		t.assert_not_null(stream, "Music track '%s' should synthesize a stream" % track_id)
		if stream != null:
			t.assert_eq(
				stream.format,
				AudioStreamWAV.FORMAT_16_BITS,
				"Music track '%s' must be 16-bit PCM" % track_id
			)
			t.assert_false(stream.stereo, "Music track '%s' must be mono" % track_id)
			t.assert_eq(
				stream.loop_mode,
				AudioStreamWAV.LOOP_FORWARD,
				"Music track '%s' must forward-loop" % track_id
			)
			t.assert_gt(float(stream.data.size()), 0.0, "Music track '%s' must have PCM data" % track_id)
			var cached: AudioStreamWAV = music.get_track_stream(track_id)
			t.assert_true(cached == stream, "Music track '%s' stream should be cached/reused" % track_id)
		t.assert_false(
			music.is_playing(),
			"MusicLayer must not play on headless/dummy audio for '%s'" % track_id
		)
	music.stop()

	for biome_id: String in biomes:
		t.assert_true(ambience.set_biome(biome_id), "AmbienceLayer.set_biome('%s') should succeed" % biome_id)
		ambience.start()
		var stream: AudioStreamWAV = ambience.get_ambience_stream(biome_id)
		t.assert_not_null(stream, "Ambience biome '%s' should synthesize a stream" % biome_id)
		if stream != null:
			t.assert_eq(
				stream.format,
				AudioStreamWAV.FORMAT_16_BITS,
				"Ambience '%s' must be 16-bit PCM" % biome_id
			)
			t.assert_false(stream.stereo, "Ambience '%s' must be mono" % biome_id)
			t.assert_eq(
				stream.loop_mode,
				AudioStreamWAV.LOOP_FORWARD,
				"Ambience '%s' must forward-loop" % biome_id
			)
			t.assert_gt(float(stream.data.size()), 0.0, "Ambience '%s' must have PCM data" % biome_id)
			var cached: AudioStreamWAV = ambience.get_ambience_stream(biome_id)
			t.assert_true(cached == stream, "Ambience '%s' stream should be cached/reused" % biome_id)
		t.assert_false(
			ambience.is_playing(),
			"AmbienceLayer must not play on headless/dummy audio for '%s'" % biome_id
		)
	ambience.stop()
	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	print("    [perf] Audio synthesis tracks=%s biomes=%s: %.1f ms" % [
		str(tracks), str(biomes), elapsed_ms
	])
	t.assert_lt(
		elapsed_ms,
		AUDIO_SYNTH_BUDGET_MS,
		"Music/ambience synthesis for selected tracks/biomes must stay under %.0f ms (took %.1f ms)" % [
			AUDIO_SYNTH_BUDGET_MS, elapsed_ms
		]
	)

	var music_ref: WeakRef = weakref(music)
	var ambience_ref: WeakRef = weakref(ambience)
	if music.get_parent() != null:
		music.get_parent().remove_child(music)
	music.free()
	if ambience.get_parent() != null:
		ambience.get_parent().remove_child(ambience)
	ambience.free()
	t.assert_null(music_ref.get_ref(), "MusicLayer must be freed cleanly after synthesis test")
	t.assert_null(ambience_ref.get_ref(), "AmbienceLayer must be freed cleanly after synthesis test")
	t.assert_eq(
		tree.root.get_child_count(),
		root_baseline,
		"Audio synthesis test must leave SceneTree.root child count unchanged"
	)


func _test_scene_tree_mount_unmount_lifecycle_smoke(t: TestContext) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return

	var root_baseline: int = tree.root.get_child_count()
	for iteration: int in range(3):
		var cam: TacticalCamera = TacticalCamera.new()
		var hud: BattleHud = BattleHud.new()
		cam.name = "LifecycleCam_%d" % iteration
		hud.name = "LifecycleHud_%d" % iteration
		tree.root.add_child(cam)
		tree.root.add_child(hud)
		if not cam.is_node_ready():
			cam._ready()
		if not hud.is_node_ready():
			hud._ready()
		t.assert_eq(
			tree.root.get_child_count(),
			root_baseline + 2,
			"Iteration %d must mount exactly 2 transient nodes" % iteration
		)

		var cam_ref: WeakRef = weakref(cam)
		var hud_ref: WeakRef = weakref(hud)
		if hud.get_parent() != null:
			hud.get_parent().remove_child(hud)
		hud.free()
		if cam.get_parent() != null:
			cam.get_parent().remove_child(cam)
		cam.free()
		t.assert_null(hud_ref.get_ref(), "Iteration %d HUD must be freed" % iteration)
		t.assert_null(cam_ref.get_ref(), "Iteration %d camera must be freed" % iteration)
		t.assert_eq(
			tree.root.get_child_count(),
			root_baseline,
			"Iteration %d must restore SceneTree.root child count" % iteration
		)
