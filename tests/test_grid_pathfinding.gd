extends RefCounted
## Unit tests for BattleRng, TacticalGrid, and Pathfinder (Wave 2A Spatial Core).


func run_tests(t: TestContext) -> void:
	t.run_case("battle_rng_determinism_and_rollback", func() -> void: _test_battle_rng(t))
	t.run_case("tactical_grid_demo_skirmish_terrain_and_costs", func() -> void: _test_tactical_grid(t))
	t.run_case("pathfinder_reachable_ally_passthrough_and_enemy_block", func() -> void: _test_pathfinder_occupancy(t))
	t.run_case("pathfinder_find_path_around_water_and_bridge", func() -> void: _test_pathfinder_find_path(t))
	t.run_case("pathfinder_validate_path_pass_and_fail", func() -> void: _test_pathfinder_validate_path(t))
	t.run_case("pathfinder_range_queries_melee_bow_mage", func() -> void: _test_pathfinder_ranges(t))


func _load_demo_grid(t: TestContext) -> TacticalGrid:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base pack should load with 0 errors")
	var map_def: MapDef = reg.get_map_def("demo_skirmish")
	t.assert_not_null(map_def, "demo_skirmish map should exist")
	var grid: TacticalGrid = TacticalGrid.new()
	grid.setup(map_def, reg)
	return grid


func _test_battle_rng(t: TestContext) -> void:
	var rng_a: BattleRng = BattleRng.new(4242)
	var rng_b: BattleRng = BattleRng.new(4242)
	var rng_c: BattleRng = BattleRng.new(9999)

	# Determinism across identically seeded instances and range bounds.
	var diff_from_c: int = 0
	for _i: int in range(32):
		var a100: int = rng_a.roll_100()
		var b100: int = rng_b.roll_100()
		var c100: int = rng_c.roll_100()
		t.assert_eq(a100, b100, "Identical seeds must produce identical roll_100 values")
		t.assert_gte(a100, 0)
		t.assert_lte(a100, 99)
		if a100 != c100:
			diff_from_c += 1
	t.assert_gt(diff_from_c, 0, "Different seeds should diverge")

	# Verify roll_2rn matches floor((roll_100() + roll_100()) / 2).
	var rng_2rn: BattleRng = BattleRng.new(777)
	var rng_ref: BattleRng = BattleRng.new(777)
	for _i: int in range(25):
		var expected_floor: int = (rng_ref.roll_100() + rng_ref.roll_100()) >> 1
		var actual_2rn: int = rng_2rn.roll_2rn()
		t.assert_eq(actual_2rn, expected_floor, "roll_2rn must equal integer floor average of two roll_100 rolls")
		t.assert_gte(actual_2rn, 0)
		t.assert_lte(actual_2rn, 99)

	# Verify randi_range bounds and determinism.
	var rng_r1: BattleRng = BattleRng.new(1337)
	var rng_r2: BattleRng = BattleRng.new(1337)
	for _i: int in range(20):
		var v1: int = rng_r1.randi_range(-5, 5)
		var v2: int = rng_r2.randi_range(-5, 5)
		t.assert_eq(v1, v2)
		t.assert_gte(v1, -5)
		t.assert_lte(v1, 5)

	# Verify serialize / deserialize restores exact mid-stream state for rollback.
	var rng_roll: BattleRng = BattleRng.new(2026)
	for _i: int in range(10):
		rng_roll.roll_100()

	var snapshot: Dictionary = rng_roll.serialize()
	t.assert_true(snapshot.has("seed"), "Serialized RNG must contain seed")
	t.assert_true(snapshot.has("state"), "Serialized RNG must contain state")

	var expected_seq: Array[int] = []
	for _i: int in range(15):
		expected_seq.append(rng_roll.roll_100())
		expected_seq.append(rng_roll.roll_2rn())
		expected_seq.append(rng_roll.randi_range(1, 1000))

	# Advance further, then restore snapshot on both same instance and fresh instance.
	for _i: int in range(10):
		rng_roll.roll_100()

	rng_roll.deserialize(snapshot)
	var rng_fresh: BattleRng = BattleRng.new(1)
	rng_fresh.deserialize(snapshot)

	var replayed_same: Array[int] = []
	var replayed_fresh: Array[int] = []
	for _i: int in range(15):
		replayed_same.append(rng_roll.roll_100())
		replayed_same.append(rng_roll.roll_2rn())
		replayed_same.append(rng_roll.randi_range(1, 1000))
		replayed_fresh.append(rng_fresh.roll_100())
		replayed_fresh.append(rng_fresh.roll_2rn())
		replayed_fresh.append(rng_fresh.randi_range(1, 1000))

	t.assert_eq(replayed_same, expected_seq, "Deserialized RNG must replay identical roll sequence")
	t.assert_eq(replayed_fresh, expected_seq, "Fresh RNG restored from snapshot must replay identical sequence")

	# set_seed resets sequence deterministically.
	rng_roll.set_seed(4242)
	var rng_check: BattleRng = BattleRng.new(4242)
	for _i: int in range(5):
		t.assert_eq(rng_roll.roll_100(), rng_check.roll_100())


func _test_tactical_grid(t: TestContext) -> void:
	var grid: TacticalGrid = _load_demo_grid(t)
	t.assert_eq(grid.map_id, "demo_skirmish")
	t.assert_eq(grid.width, 20)
	t.assert_eq(grid.height, 16)

	# Bounds checks
	t.assert_true(grid.is_in_bounds(Vector2i(0, 0)))
	t.assert_true(grid.is_in_bounds(Vector2i(19, 15)))
	t.assert_false(grid.is_in_bounds(Vector2i(-1, 0)))
	t.assert_false(grid.is_in_bounds(Vector2i(20, 5)))
	t.assert_false(grid.is_in_bounds(Vector2i(5, 16)))

	# Default plains tile
	t.assert_eq(grid.get_terrain_id(Vector2i(7, 11)), "plains")
	t.assert_eq(grid.get_elevation(Vector2i(7, 11)), 0.0)
	t.assert_eq(grid.get_move_cost(Vector2i(7, 11), "infantry"), 1)

	# Override tiles: water, mountain, forest, fort, bridge
	t.assert_eq(grid.get_terrain_id(Vector2i(5, 7)), "water")
	t.assert_eq(grid.get_elevation(Vector2i(5, 7)), -0.25)
	t.assert_eq(grid.get_move_cost(Vector2i(5, 7), "infantry"), -1, "Water impassable for infantry")
	t.assert_eq(grid.get_move_cost(Vector2i(5, 7), "cavalry"), -1, "Water impassable for cavalry")
	t.assert_eq(grid.get_move_cost(Vector2i(5, 7), "flier"), 1, "Water passable for flier")

	t.assert_eq(grid.get_terrain_id(Vector2i(0, 0)), "mountain")
	t.assert_eq(grid.get_elevation(Vector2i(0, 0)), 1.15)
	t.assert_eq(grid.get_move_cost(Vector2i(0, 0), "cavalry"), -1, "Mountain impassable for cavalry")
	t.assert_eq(grid.get_move_cost(Vector2i(0, 0), "infantry"), 4, "Mountain costs 4 for infantry")

	t.assert_eq(grid.get_terrain_id(Vector2i(5, 10)), "forest")
	t.assert_eq(grid.get_move_cost(Vector2i(5, 10), "infantry"), 2, "Forest costs 2 for infantry")
	t.assert_eq(grid.get_move_cost(Vector2i(5, 10), "cavalry"), 3, "Forest costs 3 for cavalry")
	t.assert_eq(grid.get_move_cost(Vector2i(5, 10), "flier"), 1, "Forest costs 1 for flier")

	var fort_def: TerrainDef = grid.get_terrain(Vector2i(9, 2))
	t.assert_not_null(fort_def)
	t.assert_eq(fort_def.id, "fort")
	t.assert_eq(grid.get_elevation(Vector2i(9, 2)), 0.4)

	# Out of bounds queries fail safely
	t.assert_eq(grid.get_terrain_id(Vector2i(-1, -1)), "")
	t.assert_null(grid.get_terrain(Vector2i(-1, -1)))
	t.assert_eq(grid.get_move_cost(Vector2i(-1, -1), "infantry"), -1)
	t.assert_empty(grid.get_neighbors(Vector2i(-1, 0)))

	# Neighbors & Manhattan
	t.assert_eq(grid.get_neighbors(Vector2i(0, 0)).size(), 2, "Corner tile has 2 neighbors")
	t.assert_eq(grid.get_neighbors(Vector2i(5, 0)).size(), 3, "Edge tile has 3 neighbors")
	t.assert_eq(grid.get_neighbors(Vector2i(5, 5)).size(), 4, "Interior tile has 4 neighbors")
	t.assert_eq(TacticalGrid.manhattan(Vector2i(2, 3), Vector2i(5, 7)), 7)


func _test_pathfinder_occupancy(t: TestContext) -> void:
	var grid: TacticalGrid = _load_demo_grid(t)

	# Start at (9, 8) road, just south of bridges (9, 7) and (10, 7).
	# Place a friendly unit on bridge (9, 7) and an enemy unit on bridge (10, 7).
	var occupied: Dictionary = {
		Vector2i(9, 8): "player",
		Vector2i(9, 7): "player",
		Vector2i(10, 7): "enemy",
	}

	var reachable: Dictionary = Pathfinder.get_reachable_tiles(
		grid,
		Vector2i(9, 8),
		3,
		"infantry",
		"player",
		occupied
	)

	# Start tile is always stoppable with full movement remaining.
	t.assert_true(reachable.has(Vector2i(9, 8)), "Start tile must be reachable")
	t.assert_eq(int(reachable[Vector2i(9, 8)]), 3)

	# Ally tile (9, 7) cannot be stopped on, but can be traversed through to (9, 6) and (9, 5).
	t.assert_false(reachable.has(Vector2i(9, 7)), "Cannot stop on friendly unit tile")
	t.assert_true(reachable.has(Vector2i(9, 6)), "Must be able to pass through ally to (9, 6)")
	t.assert_eq(int(reachable[Vector2i(9, 6)]), 1, "Remaining mov at (9, 6) should be 3 - 2 = 1")
	t.assert_true(reachable.has(Vector2i(9, 5)), "Must be able to reach (9, 5) through ally")
	t.assert_eq(int(reachable[Vector2i(9, 5)]), 0, "Remaining mov at (9, 5) should be 3 - 3 = 0")

	# Enemy tile (10, 7) blocks both stopping and traversal.
	t.assert_false(reachable.has(Vector2i(10, 7)), "Cannot stop on hostile unit tile")
	# (10, 6) is reachable ONLY via (9,7)->(9,6)->(10,6) (cost 3), NOT via enemy (10,7) (which would be cost 2).
	t.assert_true(reachable.has(Vector2i(10, 6)), "(10, 6) is reachable around enemy via (9, 7) -> (9, 6)")
	t.assert_eq(int(reachable[Vector2i(10, 6)]), 0, "Route to (10, 6) must detour around enemy at (10, 7)")

	# If BOTH bridges are blocked by enemies, unit with mov 3 cannot cross the river at all.
	var both_blocked: Dictionary = {
		Vector2i(9, 8): "player",
		Vector2i(9, 7): "enemy",
		Vector2i(10, 7): "enemy",
	}
	var blocked_reach: Dictionary = Pathfinder.get_reachable_tiles(
		grid,
		Vector2i(9, 8),
		3,
		"infantry",
		"player",
		both_blocked
	)
	t.assert_false(blocked_reach.has(Vector2i(9, 6)), "Enemies on both bridges must block crossing")
	t.assert_false(blocked_reach.has(Vector2i(10, 6)), "Enemies on both bridges must block crossing")

	# Forest movement cost check: from (6, 10) plains with mov 2, infantry enters (5, 10) forest (cost 2),
	# whereas cavalry needs 3 mov for forest so cannot reach (5, 10) with mov 2.
	var inf_forest: Dictionary = Pathfinder.get_reachable_tiles(
		grid, Vector2i(6, 10), 2, "infantry", "player", { Vector2i(6, 10): "player" }
	)
	var cav_forest: Dictionary = Pathfinder.get_reachable_tiles(
		grid, Vector2i(6, 10), 2, "cavalry", "player", { Vector2i(6, 10): "player" }
	)
	t.assert_true(inf_forest.has(Vector2i(5, 10)), "Infantry with mov 2 can enter adjacent forest")
	t.assert_eq(int(inf_forest[Vector2i(5, 10)]), 0)
	t.assert_false(cav_forest.has(Vector2i(5, 10)), "Cavalry with mov 2 cannot enter forest (cost 3)")


func _test_pathfinder_find_path(t: TestContext) -> void:
	var grid: TacticalGrid = _load_demo_grid(t)
	var occupied: Dictionary = { Vector2i(8, 8): "player" }

	# Infantry starts at (8, 8) south of water (8, 7) and routes to (7, 6) north of water (7, 7) via bridge (9, 7).
	var path: Array[Vector2i] = Pathfinder.find_path(
		grid,
		Vector2i(8, 8),
		Vector2i(7, 6),
		6,
		"infantry",
		"player",
		occupied
	)
	t.assert_false(path.is_empty(), "Infantry should find path across bridge (9, 7)")
	t.assert_eq(path[0], Vector2i(8, 8), "Path must begin at start")
	t.assert_eq(path[path.size() - 1], Vector2i(7, 6), "Path must end at goal")
	t.assert_true(path.has(Vector2i(9, 7)), "Path must cross bridge (9, 7)")
	t.assert_eq(path.size(), 6, "Minimum-cost path across bridge has 5 steps (6 tiles)")

	var check: Dictionary = Pathfinder.validate_path(grid, path, 6, "infantry", "player", occupied)
	t.assert_true(bool(check["ok"]), "Returned path must validate cleanly")
	t.assert_eq(int(check["cost"]), 5)

	# With mov 4, (7, 6) is unreachable for infantry (minimum cost is 5).
	var too_short: Array[Vector2i] = Pathfinder.find_path(
		grid, Vector2i(8, 8), Vector2i(7, 6), 4, "infantry", "player", occupied
	)
	t.assert_empty(too_short, "Unreachable destination within mov 4 must return empty path")

	# Flier flies directly over water (8, 7) in 2 steps from (8, 8) to (8, 6).
	var flier_path: Array[Vector2i] = Pathfinder.find_path(
		grid, Vector2i(8, 8), Vector2i(8, 6), 2, "flier", "player", occupied
	)
	t.assert_eq(flier_path, [Vector2i(8, 8), Vector2i(8, 7), Vector2i(8, 6)] as Array[Vector2i])

	# Cannot find path ending on an occupied ally tile, but can pass through ally.
	var with_ally: Dictionary = {
		Vector2i(9, 8): "player",
		Vector2i(9, 7): "player",
	}
	var to_ally: Array[Vector2i] = Pathfinder.find_path(
		grid, Vector2i(9, 8), Vector2i(9, 7), 4, "infantry", "player", with_ally
	)
	t.assert_empty(to_ally, "find_path must reject destination occupied by ally")

	var past_ally: Array[Vector2i] = Pathfinder.find_path(
		grid, Vector2i(9, 8), Vector2i(9, 6), 4, "infantry", "player", with_ally
	)
	t.assert_eq(past_ally, [Vector2i(9, 8), Vector2i(9, 7), Vector2i(9, 6)] as Array[Vector2i])

	# Start == goal returns single-element path [start].
	var stay: Array[Vector2i] = Pathfinder.find_path(
		grid, Vector2i(9, 8), Vector2i(9, 8), 0, "infantry", "player", with_ally
	)
	t.assert_eq(stay, [Vector2i(9, 8)] as Array[Vector2i])


func _test_pathfinder_validate_path(t: TestContext) -> void:
	var grid: TacticalGrid = _load_demo_grid(t)
	var occupied: Dictionary = {
		Vector2i(9, 8): "player",
		Vector2i(9, 7): "player",
		Vector2i(10, 7): "enemy",
	}

	# Valid pass-through ally path
	var valid_res: Dictionary = Pathfinder.validate_path(
		grid,
		[Vector2i(9, 8), Vector2i(9, 7), Vector2i(9, 6)] as Array[Vector2i],
		3,
		"infantry",
		"player",
		occupied
	)
	t.assert_true(bool(valid_res["ok"]), "Valid path through ally should pass")
	t.assert_eq(int(valid_res["cost"]), 2)
	t.assert_eq(String(valid_res["error"]), "")

	# Valid stay-in-place path
	var stay_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(9, 8)] as Array[Vector2i], 0, "infantry", "player", occupied
	)
	t.assert_true(bool(stay_res["ok"]))
	t.assert_eq(int(stay_res["cost"]), 0)

	# Fail: empty path
	var empty_res: Dictionary = Pathfinder.validate_path(
		grid, [] as Array[Vector2i], 5, "infantry", "player", occupied
	)
	t.assert_false(bool(empty_res["ok"]), "Empty path must fail")

	# Fail: stop on ally
	var stop_ally_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(9, 8), Vector2i(9, 7)] as Array[Vector2i], 5, "infantry", "player", occupied
	)
	t.assert_false(bool(stop_ally_res["ok"]), "Stopping on ally must fail")

	# Fail: traverse enemy
	var enemy_res: Dictionary = Pathfinder.validate_path(
		grid,
		[Vector2i(9, 8), Vector2i(10, 8), Vector2i(10, 7), Vector2i(10, 6)] as Array[Vector2i],
		5,
		"infantry",
		"player",
		occupied
	)
	t.assert_false(bool(enemy_res["ok"]), "Traversing enemy tile must fail")

	# Fail: impassable water for infantry
	var water_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(8, 8), Vector2i(8, 7)] as Array[Vector2i], 5, "infantry", "player", {}
	)
	t.assert_false(bool(water_res["ok"]), "Infantry stepping on water must fail")

	# Fail: non-adjacent / diagonal jump
	var diag_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(9, 8), Vector2i(10, 9)] as Array[Vector2i], 5, "infantry", "player", {}
	)
	t.assert_false(bool(diag_res["ok"]), "Diagonal step must fail adjacency check")

	# Fail: out of bounds
	var oob_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(0, 5), Vector2i(-1, 5)] as Array[Vector2i], 5, "infantry", "player", {}
	)
	t.assert_false(bool(oob_res["ok"]), "Out-of-bounds step must fail")

	# Fail: cost exceeds movement budget (forest costs 3 for cavalry)
	var budget_res: Dictionary = Pathfinder.validate_path(
		grid, [Vector2i(6, 10), Vector2i(5, 10)] as Array[Vector2i], 2, "cavalry", "player", {}
	)
	t.assert_false(bool(budget_res["ok"]), "Exceeding movement budget must fail")
	t.assert_eq(int(budget_res["cost"]), 3)


func _test_pathfinder_ranges(t: TestContext) -> void:
	var grid: TacticalGrid = _load_demo_grid(t)
	var center: Vector2i = Vector2i(5, 5)

	# Melee (1-1): 4 orthogonal neighbors
	var melee: Array[Vector2i] = Pathfinder.get_tiles_in_range(grid, center, 1, 1)
	t.assert_eq(melee.size(), 4, "Melee 1-1 at interior should return 4 tiles")
	for tile: Vector2i in melee:
		t.assert_eq(TacticalGrid.manhattan(center, tile), 1)

	# Corner melee (1-1): clamped to 2 in-bounds tiles
	var corner_melee: Array[Vector2i] = Pathfinder.get_tiles_in_range(grid, Vector2i(0, 0), 1, 1)
	t.assert_eq(corner_melee.size(), 2, "Melee 1-1 at corner should return 2 in-bounds tiles")

	# Bow (2-2): 8 tiles at Manhattan distance 2
	var bow: Array[Vector2i] = Pathfinder.get_tiles_in_range(grid, center, 2, 2)
	t.assert_eq(bow.size(), 8, "Bow 2-2 at interior should return 8 tiles")
	t.assert_false(bow.has(center), "Bow 2-2 must not include origin")
	t.assert_false(bow.has(Vector2i(5, 4)), "Bow 2-2 must not include distance-1 tile")
	for tile: Vector2i in bow:
		t.assert_eq(TacticalGrid.manhattan(center, tile), 2)

	# Mage (1-2): 12 tiles at Manhattan distance 1 or 2
	var mage: Array[Vector2i] = Pathfinder.get_tiles_in_range(grid, center, 1, 2)
	t.assert_eq(mage.size(), 12, "Mage 1-2 at interior should return 12 tiles")
	t.assert_false(mage.has(center), "Mage 1-2 must not include origin")
	for tile: Vector2i in mage:
		var d: int = TacticalGrid.manhattan(center, tile)
		t.assert_gte(d, 1)
		t.assert_lte(d, 2)

	# Attackable union across multiple positions deduplicates overlapping tiles
	var union_tiles: Array[Vector2i] = Pathfinder.get_attackable_tiles_from_positions(
		grid,
		[Vector2i(5, 5), Vector2i(6, 5)] as Array[Vector2i],
		1,
		1
	)
	t.assert_eq(union_tiles.size(), 8, "Union of two adjacent melee origins should yield 8 unique tiles")
	t.assert_true(union_tiles.has(Vector2i(4, 5)))
	t.assert_true(union_tiles.has(Vector2i(7, 5)))
	t.assert_true(union_tiles.has(Vector2i(5, 4)))
	t.assert_true(union_tiles.has(Vector2i(6, 6)))
