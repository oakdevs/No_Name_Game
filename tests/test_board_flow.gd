extends RefCounted
## How the board shows what happens: who acts is shown before it acts, the camera moves once and
## only for what matters, bars run to their true value and scenes change without a wrong picture.

## Read by test_runner.gd: these watch the running game frame by frame.
const NEEDS_TREE: bool = true
const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")
const FOG_MAP: String = "dusk_marsh"
const LONGEST_WAIT: float = 30.0

var _tree: SceneTree = Engine.get_main_loop() as SceneTree
var _main: MainScript = null
## One entry per frame while _is_recording, see _record_frame().
var _frames: Array[Dictionary] = []
var _is_recording: bool = false


func run_tests(t: TestContext) -> void:
	var root_size: Vector2i = _tree.root.size
	_tree.root.size = Vector2i(1280, 720)
	await _check_attack_is_staged(t)
	await _check_attack_already_in_view(t)
	await _check_nothing_to_show(t)
	await _check_fog(t)
	await _check_skip(t)
	await _check_one_camera_move_per_walk(t)
	await _check_health_bar(t)
	await _check_card_health(t)
	await _check_messages(t)
	await _check_scene_changes(t)
	_tree.root.size = root_size


# ------------------------------------------------------------------------------
# Phase of the others
# ------------------------------------------------------------------------------

func _check_attack_is_staged(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	var foe: UnitInstance = _keep_one("enemy", Vector2i(9, 9))
	hero.hp = hero.get_max_hp(_main._registry)
	_main._board.sync_units(_main._state, false)
	# The camera looks somewhere else, so it has to come first.
	_main._board.get_camera().focus_tile(Vector2i(16, 2), true)
	var hp_before: int = hero.hp
	await _record_phase()

	var walk: int = _find_frame("walker", foe.unit_id)
	var blow: int = _find_frame("striker", foe.unit_id)
	var camera: int = _find_frame("camera_moves", true)
	var hurt: int = _find_frame("hero_hp_is_lower", true)
	t.run_case("camera_then_beat_then_walk_then_blow", func() -> void:
		t.assert_gte(camera, 0, "The camera goes to the acting unit")
		t.assert_gt(walk, camera, "It sets out before the unit does")
		t.assert_gt(blow, walk, "The blow comes after the walk")
		if walk < 0 or blow < 0:
			return
		t.assert_false(_frames[walk - 1]["camera_moves"], "The camera stands still when the unit starts")
		t.assert_true(_frames[walk]["foe_in_view"], "The unit is in the picture before its first step")
		t.assert_true(_frames[blow]["hero_in_view"], "The target is in the picture at the blow")
		t.assert_eq(_count_camera_moves(0, blow), 1, "One camera move shows the whole action")
	)
	t.run_case("nobody_acts_under_the_phase_banner", func() -> void:
		t.assert_gte(_find_frame("banner", true), 0, "The phase has a banner")
		for i: int in range(maxi(walk, 0), maxi(blow, 0) + 1):
			t.assert_false(_frames[i]["banner"], "The banner is gone before the first step")
	)
	t.run_case("card_shows_the_actor_then_the_victim", func() -> void:
		if walk < 0 or blow < 0 or hurt < 0:
			t.assert_true(false, "The enemy should walk, strike and hit")
			return
		t.assert_eq(_frames[walk]["card"], foe.unit_id, "The card names who acts")
		t.assert_eq(_frames[blow]["card"], hero.unit_id, "Then who is struck")
		t.assert_eq(_frames[blow]["card_hp"], float(hp_before), "With the health from before the blow")
		var seen: Dictionary[float, bool] = {}
		for i: int in range(blow, _frames.size()):
			if _frames[i]["card"] != hero.unit_id:
				break
			seen[_frames[i]["card_hp"]] = true
		t.assert_gt(float(seen.size()), 2.0, "The health on the card runs down in steps")
	)
	await _close_battle()


func _check_attack_already_in_view(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	var foe: UnitInstance = _keep_one("enemy", Vector2i(9, 9))
	_main._board.sync_units(_main._state, false)
	_main._board.get_camera().focus_tile(Vector2i(9, 11), true)
	await _record_phase()
	var walk: int = _find_frame("walker", foe.unit_id)
	var blow: int = _find_frame("striker", foe.unit_id)
	t.run_case("no_camera_move_when_all_is_in_view", func() -> void:
		t.assert_gt(blow, walk, "The enemy walks and strikes")
		if walk < 0 or blow < 0:
			return
		t.assert_eq(_count_camera_moves(0, blow), 0, "The camera has nothing to do")
		t.assert_false(_frames[walk]["banner"], "The unit still waits for the banner to go")
		t.assert_eq(_frames[walk - 1]["card"], foe.unit_id, "And is named before it starts")
		t.assert_true(_frames[blow]["hero_in_view"], "The target is in the picture")
	)
	await _close_battle()


## Idle units, walks out of the picture and empty orders cost neither camera nor time.
func _check_nothing_to_show(t: TestContext) -> void:
	await _open_battle()
	_keep_one("player", Vector2i(9, 12))
	var foe: UnitInstance = _keep_one("enemy", Vector2i(16, 2))
	_main._board.sync_units(_main._state, false)
	var cam: TacticalCamera = _main._board.get_camera()
	cam.focus_tile(Vector2i(4, 14), true)
	var focus: Vector3 = cam.get_target_focus()
	var idle: ActionStaging = ActionStaging.plan(
		_main._state, foe.unit_id, [BattleCommand.wait(foe.unit_id)] as Array[BattleCommand]
	)
	var walk: ActionStaging = _plan_walk(foe, [Vector2i(16, 2), Vector2i(15, 2)] as Array[Vector2i])
	var frame: int = Engine.get_process_frames()
	var is_idle_shown: bool = await _main._stage_action(idle)
	var is_walk_shown: bool = await _main._stage_action(walk)
	var frames_used: int = Engine.get_process_frames() - frame
	var card: String = _main._hud.get_card_unit_id()
	t.run_case("no_camera_and_no_time_for_idle_or_distant_units", func() -> void:
		t.assert_false(is_idle_shown, "Waiting needs no showing")
		t.assert_false(is_walk_shown, "Nor does a walk out of the picture")
		t.assert_eq(frames_used, 0, "Neither takes a frame")
		t.assert_eq(cam.get_target_focus(), focus, "Neither moves the camera")
		t.assert_ne(card, foe.unit_id, "Neither takes the card")
	)

	cam.focus_tile(Vector2i(16, 4), true)
	focus = cam.get_target_focus()
	is_walk_shown = await _main._stage_action(walk)
	t.run_case("a_walk_in_the_picture_needs_no_camera_either", func() -> void:
		t.assert_true(is_walk_shown, "It is shown")
		t.assert_eq(cam.get_target_focus(), focus, "Without a camera move")
		t.assert_eq(_main._hud.get_card_unit_id(), foe.unit_id, "The card names the unit")
	)
	await _close_battle()


func _check_fog(t: TestContext) -> void:
	await _open_battle(FOG_MAP)
	var hidden: UnitInstance = null
	for foe: UnitInstance in _main._state.get_faction_units("enemy", true):
		if not _main._state.is_unit_visible_to_player(foe.unit_id):
			hidden = foe
			break
	if hidden == null:
		t.run_case("fog_keeps_its_secrets", func() -> void:
			t.assert_true(false, "%s should start with an enemy in the fog" % FOG_MAP)
		)
		await _close_battle()
		return
	var cam: TacticalCamera = _main._board.get_camera()
	var focus: Vector3 = cam.get_target_focus()
	var cursor: Vector2i = _main._cursor_tile
	var wait_only: ActionStaging = _plan_walk(hidden, [hidden.pos] as Array[Vector2i])
	var is_shown: bool = await _main._stage_action(wait_only)
	var events: Array[Dictionary] = [
		{"type": "terrain_heal", "unit_id": hidden.unit_id, "amount": 1, "hp_after": hidden.hp},
		{"type": "unit_leveled_up", "unit_id": hidden.unit_id, "old_level": 1, "new_level": 2},
	]
	await _main._presenter.play_events(events, _main._state, _main._board, null)
	t.run_case("fog_keeps_its_secrets", func() -> void:
		t.assert_false(is_shown, "A hidden unit is not staged")
		t.assert_true(wait_only.path.is_empty(), "The plan holds no hidden tile")
		t.assert_eq(cam.get_target_focus(), focus, "The camera does not give it away")
		t.assert_eq(_main._cursor_tile, cursor, "Nor does the cursor")
		t.assert_ne(_main._hud.get_card_unit_id(), hidden.unit_id, "Nor does the card")
		var uv: UnitView = _main._board.get_unit_view(hidden.unit_id)
		t.assert_true(uv == null or not uv.visible, "And it stays unseen")
	)
	await _close_battle()


func _check_skip(t: TestContext) -> void:
	await _open_battle()
	_main._presenter.fast_mode = false
	_main._request_end_phase()
	await _tree.process_frame
	await _tree.process_frame
	var was_running: bool = _main._other_phase_running
	var is_skipped: bool = _main._skip_other_phase()
	var frame: int = Engine.get_process_frames()
	await _wait_for_own_turn()
	var frames_used: int = Engine.get_process_frames() - frame
	t.run_case("skip_key_ends_the_phase_at_once", func() -> void:
		t.assert_true(was_running, "The others are moving")
		t.assert_true(is_skipped, "The key is taken")
		t.assert_lt(float(frames_used), 30.0, "And nothing is waited for any more")
		t.assert_false(_main._other_phase_running, "The player's turn has come")
		t.assert_true(_main._presenter.follow_walks, "Own walks are followed again")
		t.assert_eq(_main._presented_unit_id, "", "The card is free again")
		_assert_bars_are_true(t)
	)
	await _close_battle()


# ------------------------------------------------------------------------------
# Own moves
# ------------------------------------------------------------------------------

func _check_one_camera_move_per_walk(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	var foe: UnitInstance = _keep_one("enemy", Vector2i(9, 7))
	_main._board.sync_units(_main._state, false)
	_main._board.get_camera().focus_tile(hero.pos, true)
	_main._select_unit(hero.unit_id)
	_start_recording(hero, foe)
	await _main._execute_move_then_open_menu(hero.unit_id, Vector2i(9, 9))
	var is_still: bool = _main._board.get_camera().get_glide_time_left() <= 0.0
	await _wait(0.4)
	_is_recording = false
	var plain_moves: int = _count_camera_moves(0, _frames.size() - 1)
	var plain_goals: int = _count_camera_goals()
	t.run_case("one_camera_move_per_walk", func() -> void:
		t.assert_eq(plain_moves, 1, "The camera starts once")
		t.assert_eq(plain_goals, 1, "And knows where it goes from the start")
		t.assert_true(is_still, "The menu opens over a picture that stands still")
	)

	_main._on_action_menu_cancelled()
	await _wait(0.6)
	_main._select_unit(hero.unit_id)
	_start_recording(hero, foe)
	await _main._move_then_open_forecast(hero.unit_id, Vector2i(9, 8), foe.unit_id)
	await _wait(0.4)
	_is_recording = false
	var attack_moves: int = _count_camera_moves(0, _frames.size() - 1)
	var attack_goals: int = _count_camera_goals()
	t.run_case("one_camera_move_for_walk_and_attack", func() -> void:
		t.assert_not_null(_main._active_forecast_panel, "The forecast is open")
		t.assert_eq(attack_moves, 1, "The camera starts once")
		t.assert_eq(attack_goals, 1, "And does not change its mind on the way")
	)
	await _close_battle()


# ------------------------------------------------------------------------------
# Health
# ------------------------------------------------------------------------------

func _check_health_bar(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	_main._board.sync_units(_main._state, false)
	var uv: UnitView = _main._board.get_unit_view(hero.unit_id)
	uv.set_process(false)
	uv.animation_speed_scale = 1.0
	uv.set_display_hp(20, 20)
	uv._advance_hp_bar(10.0)
	t.run_case("bar_runs_down_and_leaves_a_pale_rest", func() -> void:
		uv.set_display_hp(10, 20)
		t.assert_eq(uv._hp_fill, 1.0, "Nothing jumps in the first frame")
		uv._advance_hp_bar(0.1)
		t.assert_true(uv._hp_fill < 1.0 and uv._hp_fill > 0.5, "The fill is on its way")
		uv._advance_hp_bar(0.15)
		t.assert_true(is_equal_approx(uv._hp_fill, 0.5), "It arrives after a quarter of a second")
		t.assert_eq(uv._hp_rest, 1.0, "The rest still shows what was lost")
		uv._advance_hp_bar(1.0)
		t.assert_eq(uv._hp_rest, 0.5, "Then it is gone")
	)
	t.run_case("bar_ends_at_the_true_value", func() -> void:
		uv.set_display_hp(8, 20)
		uv._advance_hp_bar(0.05)
		uv.set_display_hp(3, 20)
		uv._advance_hp_bar(0.05)
		uv.set_display_hp(1, 20)
		_assert_bar_ends_at(t, uv, 0.05, "after three quick hits")
		uv.set_display_hp(15, 20)
		uv._advance_hp_bar(0.1)
		t.assert_true(uv._hp_fill > 0.05 and uv._hp_fill < 0.75, "Healing runs as well")
		_assert_bar_ends_at(t, uv, 0.75, "after healing")
		uv.set_display_hp(0, 20)
		uv._advance_hp_bar(0.1)
		uv.set_display_hp(20, 20)
		_assert_bar_ends_at(t, uv, 1.0, "after undoing a blow that still ran")
	)
	t.run_case("value_put_back_in_the_same_frame_shows_nothing", func() -> void:
		uv.set_display_hp(4, 20)
		uv.set_display_hp(20, 20)
		uv._advance_hp_bar(0.02)
		t.assert_eq(uv._hp_fill, 1.0, "The board syncs before the fight is shown")
	)
	await _close_battle()


func _assert_bar_ends_at(t: TestContext, uv: UnitView, share: float, when: String) -> void:
	uv._advance_hp_bar(2.0)
	t.assert_true(is_equal_approx(uv._hp_fill, share), "Fill is true %s" % when)
	t.assert_true(is_equal_approx(uv._hp_rest, share), "No rest is left %s" % when)
	t.assert_false(uv._hp_bar_running, "The bar has come to rest %s" % when)


func _check_card_health(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	var hud: BattleHud = _main._hud
	var max_hp: int = hero.get_max_hp(_main._registry)
	hud.update_unit_card(hero, _main._registry, {"hp": max_hp})
	hud.run_card_health(max_hp - 4)
	var at_once: float = hud._unit_hp_bar.value
	await _wait(0.05)
	hud.run_card_health(max_hp - 9)
	await _wait(0.9)
	var at_end: float = hud._unit_hp_bar.value
	var text: String = hud._unit_hp_value_label.text
	t.run_case("card_health_runs_to_the_true_value", func() -> void:
		t.assert_eq(at_once, float(max_hp), "It does not jump")
		t.assert_eq(at_end, float(max_hp - 9), "Two quick hits end at the second value")
		t.assert_eq(text, "%d/%d" % [max_hp - 9, max_hp], "And so does the number")
		t.assert_lte(hud._card_health_rest, at_end, "No pale rest is left")
	)
	hud.update_unit_card(hero, _main._registry, {"hp": 4})
	hero.alive = false
	hud.update_unit_card(hero, _main._registry, {"hp": 4})
	var is_told_early: bool = hud._unit_status_label.text == "Defeated"
	hud.run_card_health(0)
	await _wait(BattleHud.CARD_HEALTH_RUN + 0.1)
	var fallen_text: String = hud._unit_status_label.text
	hero.alive = true
	t.run_case("card_says_defeated_when_the_bar_is_empty", func() -> void:
		t.assert_false(is_told_early, "Not before the blow has landed")
		t.assert_eq(fallen_text, "Defeated", "But as soon as nothing is left")
	)
	hud.update_unit_card(hero, _main._registry, {"hp": 5, "hp_gain": 1, "level": 1, "xp": 90})
	t.run_case("card_does_not_give_a_level_away", func() -> void:
		t.assert_eq(hud._unit_hp_value_label.text, "5/%d" % (max_hp - 1), "Maximum health from before the level")
		t.assert_eq(hud._unit_xp_bar.value, 90.0, "And the experience")
	)
	hud.update_unit_card(hero, _main._registry)
	t.run_case("card_goes_back_to_the_real_unit", func() -> void:
		t.assert_eq(hud._unit_hp_bar.value, float(hero.hp), "Undo and healing show at once")
	)
	await _close_battle()


# ------------------------------------------------------------------------------
# Messages and scenes
# ------------------------------------------------------------------------------

func _check_messages(t: TestContext) -> void:
	await _open_battle()
	var hero: UnitInstance = _keep_one("player", Vector2i(9, 12))
	var hud: BattleHud = _main._hud
	hud.show_xp_gain_banner(hero.display_name, hero.level, 10, 40, 30)
	await _wait(0.1)
	var was_shown: bool = hud._xp_banner_panel.visible
	hud.clear_fight_messages()
	await _wait(BattleHud.MESSAGE_CLEAR_TIME + 0.15)
	var is_shown: bool = hud._xp_banner_panel.visible
	hud.show_xp_gain_banner(hero.display_name, hero.level, 40, 50, 10)
	await _wait(0.3)
	t.run_case("experience_of_the_last_fight_leaves_before_the_next", func() -> void:
		t.assert_true(was_shown, "It is shown after a fight")
		t.assert_false(is_shown, "And gone when the next one begins")
		t.assert_true(hud._xp_banner_panel.visible, "The next one shows its own")
		t.assert_gt(hud._xp_banner_panel.modulate.a, 0.9, "In full")
	)
	hud.show_level_up_banner(hero.display_name, 1, 2, {"hp": 1})
	_main._state.execute(BattleCommand.wait(hero.unit_id))
	_main._request_rollback()
	await _wait(BattleHud.MESSAGE_CLEAR_TIME + 0.15)
	t.run_case("undo_takes_its_messages_along", func() -> void:
		t.assert_false(hud._level_up_panel.visible, "No level-up over a battle where it did not happen")
	)
	await _close_battle()


func _check_scene_changes(t: TestContext) -> void:
	_main = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainScript
	_tree.root.add_child(_main)
	var title: Control = _main._active_title_screen
	var title_alpha: float = title.modulate.a if title != null else 0.0
	t.run_case("title_covers_the_battlefield_from_the_first_frame", func() -> void:
		t.assert_not_null(title, "The game opens with the title")
		t.assert_eq(title_alpha, 1.0, "It does not fade in over the board")
	)
	await _tree.process_frame
	_main._presenter.fast_mode = false
	_main._start_battle("demo_skirmish", true)
	# Headless battles leave the story out.
	_main._launch_intro_cutscene(_main._registry.get_map_def("demo_skirmish"), _main._battle_session_id)
	var story: Control = _main._active_cutscene_screen
	var story_alpha: float = story.modulate.a if story != null else 0.0
	t.run_case("story_covers_the_battle_from_the_first_frame", func() -> void:
		t.assert_not_null(story, "The battle opens with its story")
		t.assert_eq(story_alpha, 1.0, "It does not fade in over the battle")
	)
	t.run_case("last_picture_fades_and_takes_no_input", func() -> void:
		var fade: SceneFade = _main._scene_fade
		t.assert_eq(fade.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Clicks go through")
		t.assert_eq(fade.get_index(), fade.get_parent().get_child_count() - 1, "It lies over every screen")
		fade.start(ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGB8)))
		fade._process(5.0)
		t.assert_gt(fade.modulate.a, 0.5, "A slow first frame does not swallow it")
		for i: int in 20:
			fade._process(0.03)
		t.assert_false(fade.is_fading(), "And it ends")
	)
	await _close_battle()


# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------

func _open_battle(map_id: String = "demo_skirmish") -> void:
	_main = (load(MAIN_SCENE_PATH) as PackedScene).instantiate() as MainScript
	_tree.root.add_child(_main)
	await _tree.process_frame
	_main._rng_seed = 1337
	_main._use_fixed_rng_seed = true
	_main._settings.combat_animations_enabled = false
	_main._settings.animation_speed = 1.0
	_main._presenter.fast_mode = true
	_main._start_battle(map_id, true)
	if _main._active_cutscene_screen != null:
		_main._active_cutscene_screen.skip()
	await _wait(0.1)
	_main._mode = MainScript.Mode.BROWSE
	_main._presenter.fast_mode = false


func _close_battle() -> void:
	_is_recording = false
	_main._battle_session_id += 1
	await _tree.process_frame
	_main.queue_free()
	_main = null
	await _tree.process_frame
	await _tree.process_frame


## Leaves the first unit of a side, on the given tile.
func _keep_one(faction: String, tile: Vector2i) -> UnitInstance:
	var units: Array[UnitInstance] = _main._state.get_faction_units(faction, true)
	for i: int in range(1, units.size()):
		units[i].hp = 0
		units[i].alive = false
	units[0].pos = tile
	return units[0]


func _plan_walk(unit: UnitInstance, path: Array[Vector2i]) -> ActionStaging:
	var command: BattleCommand = BattleCommand.wait(unit.unit_id)
	command.type = "move"
	command.payload = {"path": path}
	return ActionStaging.plan(_main._state, unit.unit_id, [command] as Array[BattleCommand])


func _record_phase() -> void:
	_start_recording(
		_main._state.get_faction_units("player", true)[0], _main._state.get_faction_units("enemy", true)[0]
	)
	_main._request_end_phase()
	await _wait_for_own_turn()
	_is_recording = false


func _wait_for_own_turn() -> void:
	var left: float = LONGEST_WAIT
	while left > 0.0 and _main._mode != MainScript.Mode.BROWSE and not _main._state.battle_over:
		await _tree.process_frame
		left -= _main.get_process_delta_time()


func _wait(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		await _tree.process_frame
		left -= _main.get_process_delta_time()


func _start_recording(hero: UnitInstance, foe: UnitInstance) -> void:
	_frames.clear()
	_is_recording = true
	_record_frames(hero, foe)


func _record_frames(hero: UnitInstance, foe: UnitInstance) -> void:
	var main: MainScript = _main
	var cam: TacticalCamera = main._board.get_camera()
	var full_hp: int = main._board.get_unit_view(hero.unit_id).get_display_hp()
	while _is_recording and is_instance_valid(main) and main == _main:
		var hero_view: UnitView = main._board.get_unit_view(hero.unit_id)
		var foe_view: UnitView = main._board.get_unit_view(foe.unit_id)
		var walker: String = ""
		var striker: String = ""
		for uv: UnitView in [hero_view, foe_view] as Array[UnitView]:
			walker = uv.unit_id if uv._move_active else walker
			striker = uv.unit_id if uv._attack_active else striker
		_frames.append({
			"camera_moves": cam.get_glide_time_left() > 0.0,
			"goal": cam.get_target_focus(),
			"walker": walker,
			"striker": striker,
			"banner": main._hud._phase_banner_panel.visible,
			"card": main._hud.get_card_unit_id(),
			"card_hp": main._hud._unit_hp_bar.value,
			"hero_hp_is_lower": hero_view.get_display_hp() < full_hp,
			"hero_in_view": cam.are_points_in_view([hero_view.global_position] as Array[Vector3]),
			"foe_in_view": cam.are_points_in_view([foe_view.global_position] as Array[Vector3]),
		})
		await _tree.process_frame


func _find_frame(key: String, value: Variant) -> int:
	for i: int in range(_frames.size()):
		if _frames[i][key] == value:
			return i
	return -1


func _count_camera_moves(from: int, to: int) -> int:
	var count: int = 0
	for i: int in range(maxi(from, 1), to + 1):
		if _frames[i]["camera_moves"] and not _frames[i - 1]["camera_moves"]:
			count += 1
	return count


## Different places the camera was sent to, not counting where it stood.
func _count_camera_goals() -> int:
	var count: int = 0
	for i: int in range(1, _frames.size()):
		if not (_frames[i]["goal"] as Vector3).is_equal_approx(_frames[i - 1]["goal"] as Vector3):
			count += 1
	return count


func _assert_bars_are_true(t: TestContext) -> void:
	for unit: UnitInstance in _main._state.get_all_units(true):
		var uv: UnitView = _main._board.get_unit_view(unit.unit_id)
		if uv != null:
			t.assert_eq(uv.get_display_hp(), unit.hp, "Bar of %s stands for its health" % unit.unit_id)
