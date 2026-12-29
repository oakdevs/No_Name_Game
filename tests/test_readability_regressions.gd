extends RefCounted
## Regressions for board readability: who is on which side, where waves arrive, what fog hides,
## where the camera looks, and the order of the map list.
## New API is reached through call() so that each case fails on its own when it is missing.

const SIDE_COPIES: Dictionary = {
	"aldric_lancer": "cavalier_1",
	"talia": "archer_1",
	"bram": "brigand_1",
	"trial_hexer": "maren",
	"highland_scaleblade": "krex",
}


func run_tests(t: TestContext) -> void:
	t.run_case("players_never_share_art_with_enemies", func() -> void: _test_no_shared_art(t))
	t.run_case("side_copies_keep_stats_and_gear", func() -> void: _test_copies_keep_stats(t))
	t.run_case("hp_bar_color_names_the_side", func() -> void: _test_hp_bar_side_color(t))
	t.run_case("duel_cloth_and_cape_follow_side", func() -> void: _test_duel_tint(t))
	t.run_case("next_wave_tiles_marked_one_turn_ahead", func() -> void: _test_wave_tiles(t))
	t.run_case("wave_tiles_in_fog_stay_secret", func() -> void: _test_wave_tiles_fog(t))
	t.run_case("spent_look_only_for_moving_faction", func() -> void: _test_acted_display(t))
	t.run_case("hidden_terrain_action_shows_nothing", func() -> void: _test_hidden_terrain(t))
	t.run_case("camera_centres_in_uncovered_area", func() -> void: _test_view_insets(t))
	t.run_case("opening_pan_runs_and_can_be_skipped", func() -> void: _test_opening_pan(t))
	t.run_case("opening_pan_keeps_fogged_boss_secret", func() -> void: _test_opening_pan_fog(t))
	t.run_case("maps_listed_by_pack_order_name", func() -> void: _test_map_order(t))


func _load_registry(t: TestContext) -> DataRegistry:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all(), "Data packs should load without errors")
	return reg


func _make_state(reg: DataRegistry, map_id: String) -> BattleState:
	var state: BattleState = BattleState.new()
	state.setup(reg, map_id, 1337)
	return state


func _make_board(state: BattleState) -> BoardView:
	var board: BoardView = BoardView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(board)
	board.build_from_state(state)
	if state.is_fog_enabled():
		board.set_fog_visibility(state.get_visible_tiles("player"), state.get_explored_tiles(), true)
	return board


func _free_node(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _all_spawns(map_def: MapDef) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = map_def.spawns.duplicate()
	for wave: Dictionary in map_def.reinforcements:
		for spawn: Dictionary in wave["spawns"]:
			spawns.append(spawn)
	return spawns


func _test_no_shared_art(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	var view: UnitView = UnitView.new()
	for map_id: String in reg.list_ids("maps"):
		var used: Dictionary = { "player": {}, "enemy": {} }
		for spawn: Dictionary in _all_spawns(reg.get_map_def(map_id)):
			var faction: String = String(spawn["faction"])
			if not used.has(faction):
				continue
			var unit: UnitInstance = UnitInstance.create_from_spawn(spawn, reg)
			var side: Dictionary = used[faction]
			side["portrait " + unit.portrait_id] = unit.display_name
			side["sprite " + unit.sprite_id] = unit.display_name
			side["model " + view._resolve_mini_key(unit, reg)] = unit.display_name
		var enemy_art: Dictionary = used["enemy"]
		for art: String in (used["player"] as Dictionary).keys():
			t.assert_false(enemy_art.has(art), "%s: %s is shared by %s and %s" % [
				map_id, art, String(used["player"][art]), String(enemy_art.get(art, ""))
			])
	view.free()


func _test_copies_keep_stats(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for copy_id: String in SIDE_COPIES.keys():
		var copy: CharacterDef = reg.get_character_def(copy_id)
		var source: CharacterDef = reg.get_character_def(String(SIDE_COPIES[copy_id]))
		t.assert_not_null(copy, "Character '%s' should exist" % copy_id)
		if copy == null:
			continue
		for field: String in [
			"starting_class_id", "stat_mods", "personal_skills", "starting_equipment", "starting_bag", "ai_profile",
		]:
			t.assert_eq(copy.get(field), source.get(field), "'%s' should keep %s" % [copy_id, field])


func _hp_pixel(reg: DataRegistry, faction: String, hp_ratio: float) -> Color:
	var unit: UnitInstance = UnitInstance.create_from_spawn(
		{ "unit_id": "hp", "character_id": "rowan", "faction": faction, "x": 0, "y": 0 }, reg
	)
	unit.hp = maxi(1, int(float(unit.get_max_hp(reg)) * hp_ratio))
	var view: UnitView = UnitView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(unit, reg, Vector3.ZERO)
	var pixel: Color = view._hp_bar_image.get_pixel(4, 5)
	_free_node(view)
	return pixel


func _test_hp_bar_side_color(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for ratio: float in [1.0, 0.4, 0.15]:
		var player: Color = _hp_pixel(reg, "player", ratio)
		var enemy: Color = _hp_pixel(reg, "enemy", ratio)
		var ally: Color = _hp_pixel(reg, "ally", ratio)
		t.assert_true(player.b > player.r and player.b > player.g, "Player bar is blue at %.2f: %s" % [ratio, player])
		t.assert_true(enemy.r > enemy.g and enemy.r > enemy.b, "Enemy bar is red at %.2f: %s" % [ratio, enemy])
		t.assert_true(ally.g > ally.r and ally.g > ally.b, "Ally bar is green at %.2f: %s" % [ratio, ally])


func _test_duel_tint(t: TestContext) -> void:
	var reg: DataRegistry = _load_registry(t)
	for character_id: String in ["rowan", "maren", "cavalier_1", "archer_1", "brigand_1", "krex"]:
		var colors: Dictionary = {}
		for faction: String in ["player", "enemy", "ally"]:
			var unit: UnitInstance = UnitInstance.create_from_spawn(
				{ "unit_id": "u", "character_id": character_id, "faction": faction, "x": 0, "y": 0 }, reg
			)
			var rig: CombatantRig = CombatantRig.new()
			rig.configure(unit, reg, faction != "enemy")
			colors[faction] = [rig.cape_color, rig.primary_color]
			rig.free()
		for part: int in range(2):
			var label: String = "%s %s" % [character_id, "cape" if part == 0 else "cloth"]
			var blue: Color = colors["player"][part]
			var red: Color = colors["enemy"][part]
			var green: Color = colors["ally"][part]
			t.assert_true(blue.b > blue.r, "%s should be blue for the player: %s" % [label, blue])
			t.assert_true(red.r > red.b and red.r > red.g, "%s should be red for the enemy: %s" % [label, red])
			t.assert_true(green.g > green.r and green.g > green.b, "%s should be green for an ally: %s" % [label, green])


func _marked_wave_tiles(board: BoardView) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var root: Node = board._overlays_root.get_node_or_null("WaveOverlay")
	if root == null:
		return tiles
	for marker: Node in root.get_children():
		if not marker.is_queued_for_deletion():
			var pos: Vector3 = (marker as Node3D).position
			tiles.append(Vector2i(floori(pos.x / BoardView.TILE_SIZE), floori(pos.z / BoardView.TILE_SIZE)))
	tiles.sort()
	return tiles


func _test_wave_tiles(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "ember_vale")
	var board: BoardView = _make_board(state)
	var wave: Array[Vector2i] = [Vector2i(1, 7), Vector2i(2, 12), Vector2i(21, 10)]
	var none: Array[Vector2i] = []
	t.assert_eq(_marked_wave_tiles(board), none, "A turn 3 wave is not marked on turn 1")
	for turn: int in [2, 3]:
		state.scheduler.set("_turn_number", turn)
		board.sync_units(state, true)
		t.assert_eq(_marked_wave_tiles(board), wave, "A turn 3 wave is marked on turn %d" % turn)
	var events: Array[Dictionary] = []
	state._spawn_due_reinforcements("enemy", events)
	t.assert_eq(events.size(), 1, "The wave should arrive on turn 3")
	board.sync_units(state, true)
	t.assert_eq(_marked_wave_tiles(board), none, "Marks go away once the wave has arrived")
	_free_node(board)


func _test_wave_tiles_fog(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "dusk_marsh")
	var expected: Array[Vector2i] = []
	var hidden: int = 0
	for spawn: Dictionary in state.registry.get_map_def("dusk_marsh").reinforcements[0]["spawns"]:
		var tile: Vector2i = Vector2i(int(spawn["x"]), int(spawn["y"]))
		if state.is_tile_visible(tile, "player"):
			expected.append(tile)
		else:
			hidden += 1
	expected.sort()
	t.assert_gt(float(hidden), 0.0, "This map should have a wave tile in fog")
	t.assert_gt(float(expected.size()), 0.0, "This map should have a wave tile in sight")
	var board: BoardView = _make_board(state)
	t.assert_eq(_marked_wave_tiles(board), expected, "Only wave tiles in sight are marked")
	_free_node(board)


func _test_acted_display(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "demo_skirmish")
	var board: BoardView = _make_board(state)
	var player: UnitInstance = state.get_unit("player_4")
	var enemy: UnitInstance = state.get_unit("enemy_1")
	player.has_acted = true
	enemy.has_acted = true
	for moving: String in ["player", "enemy"]:
		state.scheduler.set("_current_faction_index", ["player", "enemy"].find(moving))
		t.assert_eq(state.get_current_faction(), moving)
		board.sync_units(state, true)
		for unit: UnitInstance in [player, enemy]:
			var view: UnitView = board.get_unit_view(unit.unit_id)
			var spent: bool = view._get_base_sprite_modulate() == UnitView.COLOR_ACTED_MODULATE
			t.assert_eq(spent, unit.faction == moving, "%s unit during the %s phase" % [unit.faction, moving])
	t.assert_true(player.has_acted and enemy.has_acted, "Drawing must not change the battle")
	_free_node(board)


func _test_hidden_terrain(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "dusk_marsh")
	var board: BoardView = _make_board(state)
	var presenter: OnMapCombatPresenter = OnMapCombatPresenter.new()
	presenter.bind_context(state, board, null)
	presenter.fast_mode = false
	var cam: TacticalCamera = board.get_camera()

	var attacker: UnitInstance = state.get_unit("marsh_archer_1")
	var tile: Vector2i = attacker.pos + Vector2i(0, 2)
	t.assert_false(state.is_unit_visible_to_player(attacker.unit_id), "The attacker should be in fog")
	t.assert_false(state.is_tile_visible(tile, "player"), "The target tile should be in fog")
	var focus: Vector3 = cam.get_target_focus()

	presenter._handle_terrain_attacked(
		{ "attacker_id": attacker.unit_id, "target_pos": tile, "damage": 5, "transformed": true }, state, board, null
	)
	state.grid.set_tile_terrain(tile, "burning_forest")
	presenter._handle_terrain_changed(
		{ "pos": tile, "to_terrain": "burning_forest", "actor_id": attacker.unit_id }, state, board, null
	)
	presenter._handle_terrain_damage({ "unit_id": attacker.unit_id, "amount": 3 }, state, board, null)
	t.assert_eq(cam.get_target_focus(), focus, "The camera must not move to a hidden action")
	t.assert_eq(cam._shake_time_remaining, 0.0, "No shake for a hidden action")
	t.assert_eq(board.get_unit_view(attacker.unit_id)._active_popup_count, 0, "No text over a hidden unit")
	t.assert_eq(board._tile_terrain_ids[tile], "burning_forest", "The tile itself is still updated")

	# A hidden attacker hitting a tile in sight is still shown.
	var seen_tile: Vector2i = state.get_faction_units("player", true)[0].pos + Vector2i(1, 0)
	presenter._handle_terrain_changed(
		{ "pos": seen_tile, "to_terrain": "plains", "actor_id": attacker.unit_id }, state, board, null
	)
	t.assert_gt(cam._shake_time_remaining, 0.0, "An action on a tile in sight is still shown")
	presenter.free()
	_free_node(board)


## Where the focus point lands on a 720 px high screen, measured from the middle.
func _focus_on_screen(cam: TacticalCamera) -> Vector2:
	var offset: Vector3 = cam.get_camera().position
	var pixels_per_unit: float = 360.0 / tan(deg_to_rad(cam.fov_degrees) * 0.5) / offset.z
	return Vector2(-offset.x, offset.y) * pixels_per_unit


func _test_view_insets(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "demo_skirmish")
	var board: BoardView = _make_board(state)
	var cam: TacticalCamera = board.get_camera()
	cam.get_camera()
	var focus: Vector3 = board.get_tile_surface_world_pos(Vector2i(6, 6))
	cam.focus_world_pos(focus, true)
	t.assert_true(_focus_on_screen(cam).is_zero_approx(), "Without insets the focus is in the middle")
	for zoom: float in [cam.min_zoom_distance, cam.max_zoom_distance]:
		cam.set_zoom_distance(zoom)
		cam._process(10.0)
		cam.call("set_view_insets", 300.0, 20.0, 100.0, 120.0)
		var shown: Vector2 = _focus_on_screen(cam)
		t.assert_true(
			shown.distance_to(Vector2(100.0, -50.0)) < 0.5,
			"The focus should sit in the middle of the uncovered area at zoom %.1f: %s" % [zoom, shown]
		)
	t.assert_eq(cam.get_target_focus(), focus, "Insets do not change what is focused")
	_free_node(board)


func _test_opening_pan(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "ember_vale")
	var board: BoardView = _make_board(state)
	var cam: TacticalCamera = board.get_camera()
	cam.get_camera()
	var squad_tile: Vector2i = state.get_faction_units("player", true)[0].pos
	var squad: Vector3 = board.get_tile_surface_world_pos(squad_tile)
	var boss_id: String = String(state.registry.get_map_def("ember_vale").objective["boss_id"])
	var boss_tile: Vector2i = state.get_unit(boss_id).pos

	t.assert_eq(board.call("_get_opening_pan_start", state), boss_tile, "The pan starts at the boss")
	t.assert_false(bool(board.call("play_opening_pan", state, squad_tile)), "No pan without a screen")
	t.assert_eq(cam.get_target_focus(), squad, "Without a pan the camera goes straight to the squad")

	var ended: Array[int] = [0]
	if cam.has_signal("opening_pan_finished"):
		cam.connect("opening_pan_finished", func() -> void: ended[0] += 1)
	var boss: Vector3 = board.get_tile_surface_world_pos(boss_tile)
	cam.call("_begin_opening_pan", boss, squad)
	cam._process(0.1)
	t.assert_eq(cam.get_target_focus(), boss, "The pan first shows the boss")
	cam._process(1.5)
	t.assert_true(
		cam.get_target_focus() != boss and cam.get_target_focus() != squad, "Then it is between the two"
	)
	cam._process(5.0)
	t.assert_eq(cam.get_target_focus(), squad, "It ends at the squad")
	t.assert_false(bool(cam.call("is_opening_pan_active")))

	cam.call("_begin_opening_pan", boss, squad)
	t.assert_true(bool(cam.call("skip_opening_pan")), "A running pan can be skipped")
	t.assert_eq(cam.get_target_focus(), squad, "Skipping goes to the squad")
	t.assert_false(bool(cam.call("skip_opening_pan")), "Nothing left to skip")

	cam.call("_begin_opening_pan", boss, squad)
	cam.focus_tile(Vector2i(4, 4))
	cam._process(3.0)
	t.assert_eq(cam.world_to_tile(cam.get_target_focus()), Vector2i(4, 4), "A cursor move takes over from the pan")
	t.assert_eq(ended[0], 3, "Each pan reports its end once")
	_free_node(board)


func _test_opening_pan_fog(t: TestContext) -> void:
	var state: BattleState = _make_state(_load_registry(t), "dusk_marsh")
	var board: BoardView = _make_board(state)
	t.assert_false(state.is_unit_visible_to_player("marsh_boss"), "The boss should start in fog")
	t.assert_eq(
		board.call("_get_opening_pan_start", state), BoardView.INVALID_TILE, "The pan must not reveal a hidden boss"
	)
	_free_node(board)


func _test_map_order(t: TestContext) -> void:
	var ids: PackedStringArray = _load_registry(t).list_ids("maps")
	t.assert_eq(ids[0], "demo_skirmish", "The first battle is listed first")
	t.assert_eq(ids[1], "ember_vale", "The other base map follows")
	var trials: Array[String] = []
	for map_id: String in ids:
		if map_id.begins_with("trial_"):
			trials.append(map_id)
	var expected: Array[String] = ["trial_blitz", "trial_last_stand", "trial_vanguard_seize", "trial_iron_gauntlet"]
	t.assert_eq(trials, expected, "Trials read I to IV")
	t.assert_lt(ids.find("frostspire_pass"), ids.find("glacier_keep"), "Frostspire reads in story order")
	t.assert_lt(ids.find("glacier_keep"), ids.find("armory_trials"), "Packs follow their load order")
	t.assert_eq(MapDef.from_dict({ "id": "m" }).get("order"), 0, "order is optional")
