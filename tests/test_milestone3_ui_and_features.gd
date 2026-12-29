extends RefCounted
## End-to-end headless SceneTree integration tests for Milestone 3 features:
## - Persistent GameSettings toggles (Combat Animations & SFX Mute) in PauseControlsMenu
## - Destructible/interactive terrain UI flow on ember_vale, 3D tile hot-swap, and rollback
## - CombatAnimationScreen read-only state safety, skip flow, and non-blue HP bars
## - BattleHud XP/Level-Up progression, banners, emerald HP bars, and UnitInspect/Inventory Load UI
## - SfxBank 21 synthesized 16-bit mono WAV clips and headless/cooldown playback safety

const MAIN_SCENE_PATH: String = "res://scenes/main.tscn"
const MainScript := preload("res://src/main.gd")

const EXPECTED_NEW_SFX_IDS: PackedStringArray = [
	"attack_magic",
	"terrain_hit",
	"terrain_break",
	"terrain_ignite",
	"level_up",
	"xp_tick",
]


func run_tests(t: TestContext) -> void:
	_cleanup_temp_files()

	t.run_case("settings_toggles_persist_combat_anim_and_sfx_mute", func() -> void:
		_test_settings_toggles_persist_combat_anim_and_sfx_mute(t)
	)
	t.run_case("terrain_attack_ui_flow_tile_hotswap_and_rollback", func() -> void:
		_test_terrain_attack_ui_flow_tile_hotswap_and_rollback(t)
	)
	t.run_case("combat_animation_screen_readonly_and_skip", func() -> void:
		_test_combat_animation_screen_readonly_and_skip(t)
	)
	t.run_case("hud_xp_level_up_and_no_blue_hp_bars", func() -> void:
		_test_hud_xp_level_up_and_no_blue_hp_bars(t)
	)
	t.run_case("sfx_bank_21_clips_and_cooldown_safety", func() -> void:
		_test_sfx_bank_21_clips_and_cooldown_safety(t)
	)
	t.run_case("hud_readability_ready_count_portrait_terrain_cost_objective_and_minimap", func() -> void:
		_test_hud_readability_upgrades(t)
	)
	t.run_case("hud_result_rollback_button_and_direction_navigation", func() -> void:
		_test_hud_result_rollback_navigation(t)
	)
	t.run_case("hud_skip_view_buttons_acted_state_and_free_area", func() -> void:
		_test_hud_first_player_fixes(t)
	)
	t.run_case("title_screen_polish_controls_difficulty_and_720p_fit", func() -> void:
		_test_title_screen_polish(t)
	)
	t.run_case("combat_log_drawer_append_cap_toggle_and_clear", func() -> void:
		_test_combat_log_drawer(t)
	)
	t.run_case("pause_menu_audio_volume_and_fullscreen_controls", func() -> void:
		_test_pause_menu_audio_and_display_controls(t)
	)

	_cleanup_temp_files()
	t.assert_false(
		FileAccess.file_exists(GameSettings.DEFAULT_SETTINGS_PATH),
		"Temporary user://settings.json should be cleaned up after suite completes"
	)
	t.assert_false(
		SaveManager.has_suspend_save(),
		"Temporary suspend save should be cleaned up after suite completes"
	)


func _cleanup_temp_files() -> void:
	SaveManager.delete_suspend_save()
	if FileAccess.file_exists(GameSettings.DEFAULT_SETTINGS_PATH):
		DirAccess.remove_absolute(GameSettings.DEFAULT_SETTINGS_PATH)


func _mount_main(t: TestContext) -> MainScript:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null

	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	t.assert_not_null(packed, "Failed to load res://scenes/main.tscn")
	if packed == null:
		return null

	var main: MainScript = packed.instantiate() as MainScript
	t.assert_not_null(main, "Instantiated scenes/main.tscn must use src/main.gd")
	if main == null:
		return null

	tree.root.add_child(main)
	# SceneTree._initialize() runs before root propagates NOTIFICATION_READY,
	# so trigger Main._ready() synchronously when running inside test_runner.gd.
	if not main.is_node_ready() and main._registry == null:
		main._ready()
		if main._input_router != null and not main._input_router.is_node_ready():
			main._input_router._ready()
	if main._presenter != null:
		main._presenter.fast_mode = true
	return main


func _unmount_main(main: MainScript) -> void:
	if main == null or not is_instance_valid(main):
		return
	var parent: Node = main.get_parent()
	if parent != null:
		parent.remove_child(main)
	main.free()


func _test_settings_toggles_persist_combat_anim_and_sfx_mute(t: TestContext) -> void:
	_cleanup_temp_files()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	t.assert_not_null(main._settings, "Main._settings should be initialized")
	t.assert_not_null(main._sfx, "Main._sfx should be initialized")
	t.assert_true(
		main._settings.combat_animations_enabled,
		"Default combat_animations_enabled should start true"
	)
	t.assert_false(
		main._settings.sfx_muted,
		"Default sfx_muted should start false"
	)
	t.assert_false(
		main._sfx.muted,
		"SfxBank.muted should start false matching default settings"
	)

	# Open PauseControlsMenu and verify initial toggle states match main._settings
	main._open_pause_menu(true)
	t.assert_not_null(main._active_pause_menu, "_active_pause_menu should be open")
	t.assert_eq(main._ui_stack.depth(), 1, "PauseControlsMenu should push 1 screen onto UiStack")
	t.assert_eq(main._ui_stack.top_screen(), main._active_pause_menu)
	t.assert_eq(
		main._active_pause_menu._combat_animations_enabled,
		main._settings.combat_animations_enabled,
		"PauseControlsMenu combat_animations_enabled should match main._settings"
	)
	t.assert_eq(
		main._active_pause_menu._sfx_muted,
		main._settings.sfx_muted,
		"PauseControlsMenu sfx_muted should match main._settings"
	)
	t.assert_eq(
		_shown_setting(main._active_pause_menu._combat_anim_btn),
		"Combat animations: On",
		"Combat animations button should initially show ON"
	)
	t.assert_eq(
		_shown_setting(main._active_pause_menu._sfx_mute_btn),
		"Sound FX: On",
		"Sound FX button should initially show ON"
	)

	# Emit toggle signals to disable combat animations and mute SFX
	main._active_pause_menu.combat_animations_toggled.emit(false)
	main._active_pause_menu.sfx_muted_toggled.emit(true)

	t.assert_false(
		main._settings.combat_animations_enabled,
		"main._settings.combat_animations_enabled should update to false"
	)
	t.assert_true(
		main._settings.sfx_muted,
		"main._settings.sfx_muted should update to true"
	)
	t.assert_true(
		main._sfx.muted,
		"main._sfx.muted should update to true"
	)
	t.assert_true(
		FileAccess.file_exists(GameSettings.DEFAULT_SETTINGS_PATH),
		"Toggling settings should persist user://settings.json to disk"
	)

	# Reload a fresh GameSettings from disk and verify BOTH values persisted identically
	var reloaded: GameSettings = GameSettings.new()
	t.assert_true(
		reloaded.load_from_disk(),
		"Fresh GameSettings.load_from_disk() should succeed"
	)
	t.assert_false(
		reloaded.combat_animations_enabled,
		"Reloaded combat_animations_enabled should be false"
	)
	t.assert_true(
		reloaded.sfx_muted,
		"Reloaded sfx_muted should be true"
	)

	# Toggle both back to defaults and verify live state + disk persistence
	main._active_pause_menu.combat_animations_toggled.emit(true)
	main._active_pause_menu.sfx_muted_toggled.emit(false)
	t.assert_true(
		main._settings.combat_animations_enabled,
		"Toggling back should restore combat_animations_enabled == true"
	)
	t.assert_false(
		main._settings.sfx_muted,
		"Toggling back should restore sfx_muted == false"
	)
	t.assert_false(
		main._sfx.muted,
		"Toggling back should unmute main._sfx"
	)

	var reloaded_after: GameSettings = GameSettings.new()
	t.assert_true(reloaded_after.load_from_disk(), "Reload after toggling back should succeed")
	t.assert_true(reloaded_after.combat_animations_enabled, "Reloaded combat_animations_enabled should be true")
	t.assert_false(reloaded_after.sfx_muted, "Reloaded sfx_muted should be false")

	# Close pause menu and verify clean teardown
	main._close_pause_menu()
	t.assert_eq(main._ui_stack.depth(), 0, "UiStack depth should return to 0 after closing pause menu")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "UiStack should have 0 children after closing pause menu")
	t.assert_null(main._active_pause_menu, "_active_pause_menu should be null after closing")

	_unmount_main(main)
	_cleanup_temp_files()
	t.assert_false(
		FileAccess.file_exists(GameSettings.DEFAULT_SETTINGS_PATH),
		"user://settings.json should be deleted on cleanup"
	)


func _test_terrain_attack_ui_flow_tile_hotswap_and_rollback(t: TestContext) -> void:
	_cleanup_temp_files()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("ember_vale", true)
	main._presenter.fast_mode = true

	# Verify ember_vale dimensions, unit counts, and BoardView UnitViews
	t.assert_eq(main._state.map_id, "ember_vale", "Active map should be ember_vale")
	t.assert_eq(main._state.grid.width, 24, "ember_vale grid width should be 24")
	t.assert_eq(main._state.grid.height, 18, "ember_vale grid height should be 18")
	t.assert_eq(
		main._state.get_faction_units("player", true).size(),
		6,
		"ember_vale should spawn 6 alive player units"
	)
	t.assert_eq(
		main._state.get_faction_units("enemy", true).size(),
		10,
		"ember_vale should spawn 10 alive enemy units"
	)
	t.assert_eq(
		main._board._unit_views.size(),
		16,
		"ember_vale BoardView should create 16 UnitViews (6 players + 10 enemies)"
	)

	# Move player_3 (Maren, fire_tome range 1-2) from (12, 14) to (13, 13), adjacent to barricade (13, 12)
	var maren: UnitInstance = main._state.get_unit("player_3")
	t.assert_not_null(maren, "player_3 (Maren) should exist on ember_vale")
	if maren == null:
		_unmount_main(main)
		return

	var move_dest: Vector2i = Vector2i(13, 13)
	var target_pos: Vector2i = Vector2i(13, 12)
	t.assert_eq(
		main._state.grid.get_terrain_id(target_pos),
		"barricade",
		"Tile (13, 12) on ember_vale should start as 'barricade'"
	)
	t.assert_eq(
		String(main._board._tile_terrain_ids.get(target_pos, "")),
		"barricade",
		"BoardView initial _tile_terrain_ids[(13, 12)] should be 'barricade'"
	)

	var path: Array[Vector2i] = main._state.find_move_path("player_3", move_dest)
	t.assert_gte(float(path.size()), 2.0, "Maren should have a valid path to (13, 13)")
	var move_res: Dictionary = main._state.execute(BattleCommand.move("player_3", path))
	t.assert_true(bool(move_res.get("ok", false)), "Moving Maren next to barricade should succeed")
	main._board.sync_units(main._state, true)

	# Open ActionMenu and verify "attack_terrain" ("Strike Terrain") is offered
	main._selected_unit_id = "player_3"
	main._open_action_menu("player_3")
	t.assert_eq(main._mode, MainScript.Mode.ACTION_MENU, "Opening ActionMenu should enter Mode.ACTION_MENU")
	t.assert_not_null(main._active_action_menu, "_active_action_menu should be active")

	var found_strike_terrain: bool = false
	var strike_terrain_label: String = ""
	var strike_terrain_enabled: bool = false
	for opt: Dictionary in main._active_action_menu._options:
		if String(opt.get("id", "")) == "attack_terrain":
			found_strike_terrain = true
			strike_terrain_label = String(opt.get("label", ""))
			strike_terrain_enabled = bool(opt.get("enabled", false))
			break

	t.assert_true(found_strike_terrain, "ActionMenu should include 'attack_terrain' option")
	t.assert_eq(strike_terrain_label, "Strike terrain", "Label of the terrain option")
	t.assert_true(strike_terrain_enabled, "'Strike Terrain' option should be enabled")

	# Close ActionMenu and enter TERRAIN_TARGET_SELECT via _begin_terrain_target_select
	main._pop_action_menu()
	t.assert_eq(main._ui_stack.depth(), 0, "Popping ActionMenu should clear UiStack")
	main._begin_terrain_target_select("player_3")

	t.assert_eq(
		main._mode,
		MainScript.Mode.TERRAIN_TARGET_SELECT,
		"_begin_terrain_target_select should enter Mode.TERRAIN_TARGET_SELECT"
	)
	t.assert_gt(
		float(main._attackable_terrain_tiles.size()),
		0.0,
		"Maren at (13, 13) should have attackable terrain tiles in range"
	)
	t.assert_true(
		main._attackable_terrain_tiles.has(target_pos),
		"Barricade at (13, 12) should be in _attackable_terrain_tiles"
	)
	t.assert_eq(
		main._board._terrain_target_overlay_root.get_child_count(),
		main._attackable_terrain_tiles.size(),
		"Amber terrain target overlay should render 1 tile mesh per attackable terrain tile"
	)

	# Point cursor at barricade and verify HUD Terrain Card strike preview populates cleanly
	main._set_cursor_tile(target_pos, false)
	main._refresh_hud_cards()
	t.assert_true(main._hud._terrain_card_panel.visible, "Terrain Card should be visible")
	t.assert_true(
		main._hud._terrain_preview_panel.visible,
		"Terrain Card strike preview panel should be visible during TERRAIN_TARGET_SELECT"
	)
	t.assert_true(
		main._hud._terrain_preview_label.text.length() > 0,
		"Terrain Card strike preview label should be populated"
	)
	t.assert_true(
		main._hud._terrain_preview_label.text.contains("→"),
		"Terrain Card strike preview should show transformation arrow (got: '%s')" % main._hud._terrain_preview_label.text
	)

	# Execute BattleCommand.attack_terrain (Fire Tome instantly ignites barricade -> scorched_earth)
	var atk_res: Dictionary = main._state.execute(BattleCommand.attack_terrain("player_3", target_pos))
	t.assert_true(bool(atk_res.get("ok", false)), "BattleCommand.attack_terrain on barricade should succeed")
	t.assert_eq(
		main._state.grid.get_terrain_id(target_pos),
		"scorched_earth",
		"Fire strike on barricade should transform grid tile to 'scorched_earth'"
	)

	# Sync 3D board tiles and verify live hot-swap updated _tile_terrain_ids
	main._board.sync_tiles_from_state(main._state)
	t.assert_eq(
		String(main._board._tile_terrain_ids.get(target_pos, "")),
		"scorched_earth",
		"BoardView._tile_terrain_ids[target_pos] should hot-swap to 'scorched_earth'"
	)

	# Rollback via Main controller and verify BOTH simulation grid and 3D BoardView revert cleanly
	main._request_rollback()
	t.assert_eq(
		main._state.grid.get_terrain_id(target_pos),
		"barricade",
		"Rollback should restore BattleState.grid terrain at (13, 12) back to 'barricade'"
	)
	t.assert_eq(
		String(main._board._tile_terrain_ids.get(target_pos, "")),
		"barricade",
		"Rollback should restore BoardView._tile_terrain_ids[(13, 12)] back to 'barricade'"
	)
	t.assert_eq(main._mode, MainScript.Mode.BROWSE, "Mode should return to Mode.BROWSE after rollback")
	t.assert_eq(main._ui_stack.depth(), 0, "UiStack should remain empty after rollback")

	_unmount_main(main)
	_cleanup_temp_files()


func _test_combat_animation_screen_readonly_and_skip(t: TestContext) -> void:
	_cleanup_temp_files()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	var p1: UnitInstance = main._state.get_unit("player_1")
	var e1: UnitInstance = main._state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 should exist on demo_skirmish")
	if p1 == null or e1 == null:
		_unmount_main(main)
		return

	var before_snapshot_json: String = JSON.stringify(main._state.serialize_snapshot())

	var strike_ev: Dictionary = {
		"type": "combat_strike",
		"attacker_id": "player_1",
		"defender_id": "enemy_1",
		"weapon_id": "iron_sword",
		"hit": true,
		"crit": false,
		"damage": 8,
		"base_damage": 8,
		"hit_chance": 92,
		"crit_chance": 8,
		"target_hp_before": e1.hp,
		"target_hp_after": maxi(0, e1.hp - 8),
	}
	var skill_ev: Dictionary = {
		"type": "skill_triggered",
		"unit_id": "player_1",
		"skill_id": "duelist_focus",
		"effect_stat": "hit",
		"amount": 10,
	}
	var terrain_ev: Dictionary = {
		"type": "terrain_changed",
		"pos": { "x": e1.pos.x, "y": e1.pos.y },
		"old_terrain": "forest",
		"new_terrain": "burning_forest",
		"reason": "ignited",
	}
	var xp_ev: Dictionary = {
		"type": "xp_gained",
		"unit_id": "player_1",
		"gained": 120,
		"xp_before": 0,
		"xp_after": 20,
		"xp_to_next": 100,
		"level_before": 1,
		"level_after": 2,
	}
	var level_ev: Dictionary = {
		"type": "unit_leveled_up",
		"unit_id": "player_1",
		"old_level": 1,
		"new_level": 2,
		"stat_gains": { "hp": 1, "str": 1, "spd": 1 },
	}
	var combat_events: Array[Dictionary] = [
		{
			"type": "combat_started",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
			"distance": 1,
			"attacker_hp_before": p1.hp,
			"defender_hp_before": e1.hp,
			"attacker_weapon_id": "iron_sword",
			"defender_weapon_id": "iron_axe",
			"attacker_triangle": 1,
			"defender_triangle": -1,
			"attacker_effective": false,
			"defender_effective": false,
			"attacker_triggered_skills": ["duelist_focus"],
		},
		strike_ev,
		skill_ev,
		terrain_ev,
		xp_ev,
		level_ev,
		{
			"type": "combat_ended",
			"attacker_id": "player_1",
			"defender_id": "enemy_1",
		},
	]

	var anim_screen: CombatAnimationScreen = CombatAnimationScreen.new()
	main._ui_stack.push_screen(anim_screen)
	if not anim_screen.is_node_ready():
		anim_screen._ready()
	t.assert_eq(main._ui_stack.depth(), 1, "Pushing CombatAnimationScreen should give UiStack depth 1")
	t.assert_eq(main._ui_stack.get_child_count(), 1, "UiStack should have 1 child while CombatAnimationScreen is active")

	# Exercise play_combat_sequence + request_skip() + synchronous duel stage population
	anim_screen.play_combat_sequence(combat_events, main._state, main._sfx, 4.0)
	anim_screen.request_skip()
	t.assert_true(anim_screen._skip_requested, "request_skip() should set _skip_requested to true")
	t.assert_true(
		anim_screen._prepare_duel_stage(combat_events, main._state),
		"CombatAnimationScreen._prepare_duel_stage() should succeed read-only"
	)

	# Verify CombatAnimationScreen HP bars NEVER use blue (COLOR_PLAYER_BLUE)
	t.assert_not_null(anim_screen._left_hp_fill, "Left fighter HP bar fill style should exist")
	t.assert_not_null(anim_screen._right_hp_fill, "Right fighter HP bar fill style should exist")
	t.assert_ne(
		anim_screen._left_hp_fill.bg_color,
		TacticalUiTheme.COLOR_PLAYER_BLUE,
		"Left HP bar must NOT use COLOR_PLAYER_BLUE"
	)
	t.assert_ne(
		anim_screen._right_hp_fill.bg_color,
		TacticalUiTheme.COLOR_PLAYER_BLUE,
		"Right HP bar must NOT use COLOR_PLAYER_BLUE"
	)
	t.assert_eq(
		anim_screen._left_hp_fill.bg_color,
		CombatAnimationScreen.COLOR_HP_EMERALD,
		"Full-HP left fighter HP bar should be emerald green"
	)
	t.assert_eq(
		CombatAnimationScreen._get_hp_bar_color(1.0),
		CombatAnimationScreen.COLOR_HP_EMERALD,
		"High HP ratio color should be emerald"
	)
	t.assert_eq(
		CombatAnimationScreen._get_hp_bar_color(0.5),
		CombatAnimationScreen.COLOR_HP_AMBER,
		"Mid HP ratio color should be amber"
	)
	t.assert_eq(
		CombatAnimationScreen._get_hp_bar_color(0.2),
		CombatAnimationScreen.COLOR_HP_CRIMSON,
		"Low HP ratio color should be crimson"
	)
	for ratio: float in [1.0, 0.75, 0.5, 0.3, 0.1]:
		t.assert_ne(
			CombatAnimationScreen._get_hp_bar_color(ratio),
			TacticalUiTheme.COLOR_PLAYER_BLUE,
			"CombatAnimationScreen HP bar color at ratio %.2f must never be COLOR_PLAYER_BLUE" % ratio
		)

	# Drive every skipped event handler synchronously to verify skip fast-paths & zero state mutation
	anim_screen._play_combat_strike(strike_ev, main._state, main._sfx)
	anim_screen._play_skill_triggered(skill_ev, main._state, main._sfx)
	anim_screen._play_terrain_changed(terrain_ev, main._state, main._sfx)
	var xp_list: Array[Dictionary] = [xp_ev]
	var lvl_list: Array[Dictionary] = [level_ev]
	anim_screen._play_post_duel_progression(xp_list, lvl_list, main._state, main._sfx)

	t.assert_true(anim_screen._xp_panel.visible, "Post-duel XP strip should be visible after skipped XP event")
	t.assert_true(anim_screen._level_up_row.visible, "Level-up row should be visible after skipped level-up event")
	t.assert_ne(
		anim_screen._right_hp_fill.bg_color,
		TacticalUiTheme.COLOR_PLAYER_BLUE,
		"Right HP bar after strike must still NOT use COLOR_PLAYER_BLUE"
	)

	# Pop screen and verify zero orphan screens and ZERO mutation to BattleState
	main._ui_stack.pop_screen(true)
	t.assert_eq(main._ui_stack.depth(), 0, "Popping CombatAnimationScreen should return UiStack depth to 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Popping CombatAnimationScreen should leave 0 UiStack children")

	var after_snapshot_json: String = JSON.stringify(main._state.serialize_snapshot())
	t.assert_eq(
		after_snapshot_json,
		before_snapshot_json,
		"CombatAnimationScreen must be strictly read-only and cause ZERO mutation to main._state"
	)

	_unmount_main(main)
	_cleanup_temp_files()


func _test_hud_xp_level_up_and_no_blue_hp_bars(t: TestContext) -> void:
	_cleanup_temp_files()
	var main: MainScript = _mount_main(t)
	if main == null:
		return

	main._start_battle("demo_skirmish", true)
	main._presenter.fast_mode = true

	var p1: UnitInstance = main._state.get_unit("player_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	if p1 == null:
		_unmount_main(main)
		return

	# Hover player_1 at full HP and assert emerald green (#2ecc71) HP bar (NOT blue!)
	main._set_cursor_tile(p1.pos, false)
	main._refresh_hud_cards()
	t.assert_true(main._hud._unit_card_panel.visible, "BattleHud unit card should be visible for player_1")
	t.assert_eq(
		TacticalUiTheme.gauge_color(main._hud._unit_hp_bar),
		TacticalUiTheme.HEALTH_HIGH,
		"BattleHud full-HP bar should have the healthy green, not a faction's blue"
	)

	# Award 120 XP to player_1 -> Lv 2 with 20/100 XP
	var xp_res: Dictionary = p1.award_xp(120, main._registry, main._state.rng)
	t.assert_true(bool(xp_res.get("leveled_up", false)), "Awarding 120 XP should trigger a level-up")
	t.assert_eq(p1.level, 2, "player_1 should reach Level 2")
	t.assert_eq(p1.xp, 20, "player_1 should retain 20 overflow XP")

	main._refresh_all_hud()
	t.assert_eq(
		main._hud._unit_level_label.text,
		"Lv 2",
		"BattleHud unit card should display 'Lv 2' after level-up"
	)
	t.assert_eq(
		main._hud._unit_xp_bar.value,
		20.0,
		"BattleHud XP progress bar value should update to 20.0"
	)
	t.assert_eq(
		main._hud._unit_xp_value_label.text,
		"20/100",
		"BattleHud XP value label should display '20/100'"
	)
	t.assert_eq(
		TacticalUiTheme.gauge_color(main._hud._unit_xp_bar), TacticalUiTheme.XP, "BattleHud XP bar should have the XP colour"
	)

	# Exercise post-combat XP & Level-Up banners cleanly
	main._hud.show_xp_gain_banner(p1.display_name, p1.level, 0, p1.xp, 120)
	t.assert_true(main._hud._xp_banner_panel.visible, "XP gain banner should become visible")
	t.assert_eq(main._hud._xp_banner_gain_label.text, "+120 XP", "XP gain banner should display '+120 XP'")
	t.assert_true(
		main._hud._xp_banner_name_label.text.contains("Lv 2"),
		"XP gain banner should include updated 'Lv 2'"
	)

	var stat_gains: Dictionary = xp_res.get("stat_gains", {}) as Dictionary
	main._hud.show_level_up_banner(p1.display_name, 1, p1.level, stat_gains)
	t.assert_true(main._hud._level_up_panel.visible, "Level-up banner should become visible")
	t.assert_true(
		main._hud._level_up_title_label.text.contains("Lv 1 → Lv 2"),
		"Level-up banner title should show 'Lv 1 → Lv 2'"
	)
	t.assert_gte(
		float(main._hud._level_up_chips_flow.get_child_count()),
		2.0,
		"Level-up banner should display at least 2 stat gain chips"
	)

	# Open UnitInspectPanel for player_1 and verify Lv 2, emerald HP bar, Load/Weight, & clean close
	main._open_inspect_panel("player_1")
	t.assert_eq(main._ui_stack.depth(), 1, "UnitInspectPanel should push 1 screen onto UiStack")
	t.assert_not_null(main._active_inspect_panel, "_active_inspect_panel should be active")
	t.assert_eq(
		main._active_inspect_panel._level_badge_label.text,
		"Lv 2",
		"UnitInspectPanel level badge should display 'Lv 2'"
	)
	var inspect_hp_color: Color = TacticalUiTheme.gauge_color(main._active_inspect_panel._hp_bar)
	t.assert_eq(inspect_hp_color, TacticalUiTheme.HEALTH_HIGH, "UnitInspectPanel full-HP bar should be the healthy green")
	t.assert_ne(inspect_hp_color, TacticalUiTheme.BLUE, "UnitInspectPanel HP bar must NOT use player blue")
	t.assert_true(
		main._active_inspect_panel._load_summary_label.text.contains("Load "),
		"UnitInspectPanel should display Carry Load summary"
	)
	t.assert_true(
		main._active_inspect_panel._load_summary_label.text.contains("Equip Wt "),
		"UnitInspectPanel should display Equipped Weight summary"
	)
	t.assert_true(
		main._active_inspect_panel._load_summary_label.text.contains("CON "),
		"UnitInspectPanel should display CON comparison"
	)

	main._close_inspect_panel()
	t.assert_eq(main._ui_stack.depth(), 0, "Closing UnitInspectPanel should return UiStack depth to 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Closing UnitInspectPanel should leave 0 UiStack children")
	t.assert_null(main._active_inspect_panel, "_active_inspect_panel should be null after close")

	# Open InventoryPanel for player_1 and verify Load/Weight pill & clean close
	main._select_unit("player_1")
	main._open_inventory_panel("player_1", false)
	t.assert_eq(main._ui_stack.depth(), 1, "InventoryPanel should push 1 screen onto UiStack")
	t.assert_not_null(main._active_inventory_panel, "_active_inventory_panel should be active")
	t.assert_true(
		main._active_inventory_panel._unit_load_label.text.contains("Load "),
		"InventoryPanel header pill should display Load readout"
	)
	t.assert_true(
		main._active_inventory_panel._unit_load_label.text.contains("/"),
		"InventoryPanel header pill should display Load / Capacity ratio"
	)

	main._on_inv_closed()
	t.assert_eq(main._ui_stack.depth(), 0, "Closing InventoryPanel should return UiStack depth to 0")
	t.assert_eq(main._ui_stack.get_child_count(), 0, "Closing InventoryPanel should leave 0 UiStack children")
	t.assert_null(main._active_inventory_panel, "_active_inventory_panel should be null after close")

	_unmount_main(main)
	_cleanup_temp_files()


func _test_sfx_bank_21_clips_and_cooldown_safety(t: TestContext) -> void:
	var sfx: SfxBank = SfxBank.new()
	t.assert_not_null(sfx, "SfxBank should instantiate cleanly")
	t.assert_eq(SfxBank.SFX_IDS.size(), 21, "SfxBank.SFX_IDS should define all 21 procedural clips")
	t.assert_eq(sfx.list_sfx().size(), 21, "SfxBank.list_sfx() should return 21 SFX IDs")

	for new_id: String in EXPECTED_NEW_SFX_IDS:
		t.assert_true(
			SfxBank.SFX_IDS.has(new_id),
			"SfxBank.SFX_IDS should contain Milestone 3 clip '%s'" % new_id
		)

	for sfx_id: String in SfxBank.SFX_IDS:
		t.assert_true(sfx.has_sfx(sfx_id), "SfxBank should synthesize clip '%s'" % sfx_id)
		var stream: AudioStreamWAV = sfx.get_stream(sfx_id)
		t.assert_not_null(stream, "Stream for '%s' must be non-null AudioStreamWAV" % sfx_id)
		if stream != null:
			t.assert_eq(
				stream.format,
				AudioStreamWAV.FORMAT_16_BITS,
				"Stream '%s' must be 16-bit PCM" % sfx_id
			)
			t.assert_false(stream.stereo, "Stream '%s' must be mono" % sfx_id)
			t.assert_eq(
				stream.mix_rate,
				SfxBank.MIX_RATE,
				"Stream '%s' mix_rate should equal SfxBank.MIX_RATE" % sfx_id
			)
			t.assert_gt(
				float(stream.data.size()),
				0.0,
				"Stream '%s' must have non-empty PCM data" % sfx_id
			)

	# Mount onto SceneTree.root and exercise play() across all 21 clips + cooldown & mute safety
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(sfx)
		if not sfx.is_node_ready():
			sfx._ready()

	for sfx_id: String in SfxBank.SFX_IDS:
		sfx.play(sfx_id)
	# Rapid cooldown-gated calls & invalid ID / muted calls must never error headlessly
	for _i: int in range(5):
		sfx.play("cursor")
		sfx.play("xp_tick")
		sfx.play("move_step")
	sfx.play("nonexistent_sfx_id")
	sfx.muted = true
	sfx.play("crit")
	sfx.stop_all()
	sfx.muted = false
	t.assert_true(true, "Calling SfxBank.play() headlessly across all 21 clips & cooldowns completed without errors")

	if sfx.get_parent() != null:
		sfx.get_parent().remove_child(sfx)
	sfx.free()


func _mount_ui_control(ctrl: Control, t: TestContext) -> Window:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	t.assert_not_null(tree, "Engine.get_main_loop() must return a live SceneTree")
	if tree == null or tree.root == null:
		return null
	tree.root.add_child(ctrl)
	if not ctrl.is_node_ready() and ctrl.has_method("_ready"):
		ctrl.call("_ready")
	return tree.root


func _unmount_ui_control(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var parent: Node = ctrl.get_parent()
	if parent != null:
		parent.remove_child(ctrl)
	ctrl.free()


func _test_hud_readability_upgrades(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	var errors: Array[String] = reg.load_all()
	t.assert_empty(errors, "Base data packs should load without errors for HUD readability test")
	if not errors.is_empty():
		return

	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var p1: UnitInstance = state.get_unit("player_1")
	var e1: UnitInstance = state.get_unit("enemy_1")
	t.assert_not_null(p1, "player_1 should exist on demo_skirmish")
	t.assert_not_null(e1, "enemy_1 should exist on demo_skirmish")
	if p1 == null or e1 == null:
		return

	var hud: BattleHud = BattleHud.new()
	_mount_ui_control(hud, t)

	# Ready player count appears only during Player Phase.
	hud.update_turn_info(2, "player", 4, 7, true, false, 0, 3)
	t.assert_eq(hud._ready_count_label.text, "3/4", "Player phase should show ready units out of all")
	t.assert_true((hud._ready_count_label.get_parent() as Control).visible, "Ready count should show in the player phase")
	t.assert_eq(hud._enemy_count_label.text, "7", "Unit counts should show alive enemies")
	hud.update_turn_info(2, "enemy", 4, 7, true, false, 0, 3)
	t.assert_false(
		(hud._ready_count_label.get_parent() as Control).visible,
		"Enemy phase should hide the player ready count"
	)

	# Unit card: portrait, clipped loadout bounds, and XP visibility by faction.
	hud.update_unit_card(p1, reg)
	t.assert_true(hud._unit_card_panel.visible, "Unit card should show for player_1")
	t.assert_lte(
		hud._unit_card_panel.get_combined_minimum_size().x,
		hud._left_width + 0.01,
		"The unit card must keep to the width of its column"
	)
	t.assert_lte(
		hud._unit_card_panel.offset_left + hud._unit_card_panel.get_combined_minimum_size().x,
		640.0 + hud._hints_panel.offset_left,
		"Unit card must stay clear of the hints bar at 1280x720"
	)
	t.assert_not_null(
		hud.get_unit_portrait_texture(),
		"Player unit card should load a portrait thumbnail texture"
	)
	t.assert_true(hud._unit_portrait_rect.visible, "Portrait thumbnail should be visible when texture resolves")
	t.assert_true(hud._unit_xp_row.visible, "Player unit card should keep XP row visible")

	hud.update_unit_card(e1, reg)
	t.assert_false(hud._unit_xp_row.visible, "Enemy unit card must hide the XP row")
	t.assert_true(hud._unit_card_panel.visible, "Enemy unit card should still show")

	# Objective dedupe: exact duplicate progress is visually suppressed but text retained.
	hud.update_objective({
		"type": "defeat_boss",
		"label": "Defeat Captain Vael",
		"progress": "Defeat Captain Vael",
		"completed": false,
	})
	t.assert_eq(hud._objective_label.text, "Defeat Captain Vael", "Objective label preserved")
	t.assert_eq(hud._objective_progress_label.text, "Defeat Captain Vael", "Objective progress text preserved for compatibility")
	t.assert_false(hud._objective_progress_row.visible, "A duplicate progress line must be hidden")
	hud.update_objective({
		"type": "rout",
		"label": "Rout all enemy forces",
		"progress": "Enemies remaining: 4",
		"completed": false,
	})
	t.assert_true(hud._objective_progress_row.visible, "Distinct progress line should be visible again")

	# Terrain card shows movement cost for hovered unit movement type / default.
	var cost_terrain: TerrainDef = TerrainDef.from_dict({
		"id": "test_marsh",
		"name": "Test Marsh",
		"move_cost": { "infantry": 2, "cavalry": 1 },
	})
	hud.update_terrain_card(cost_terrain, 0.0, Vector2i(2, 2), 0, 0, {}, "infantry")
	t.assert_eq(hud._terrain_cost_label.text, "2", "Infantry movement cost should display 2")
	hud.update_terrain_card(cost_terrain, 0.0, Vector2i(2, 2), 0, 0, {}, "cavalry")
	t.assert_eq(hud._terrain_cost_label.text, "1", "Cavalry movement cost should display 1")
	var wall_terrain: TerrainDef = TerrainDef.from_dict({
		"id": "test_wall",
		"name": "Test Wall",
		"move_cost": {},
	})
	hud.update_terrain_card(wall_terrain, 0.0, Vector2i(2, 2))
	t.assert_eq(hud._terrain_cost_label.text, "Blocked", "Impassable terrain should display Blocked")

	# Minimap colorblind shapes + acted flag + boss / seize objective markers.
	p1.has_acted = true
	hud.update_minimap(state, p1.pos)
	var markers: Array[Dictionary] = hud._minimap_canvas.get_visible_unit_markers()
	var found_acted_player: bool = false
	for entry: Dictionary in markers:
		if (entry["pos"] as Vector2i) == p1.pos and String(entry["faction"]) == "player":
			found_acted_player = bool(entry.get("acted", false))
	t.assert_true(found_acted_player, "Minimap marker snapshot should flag acted units for hollow rendering")

	var boss_state: BattleState = BattleState.new()
	boss_state.setup(reg, "ember_vale")
	hud.update_minimap(boss_state, Vector2i(0, 0))
	var boss_marked: bool = false
	for entry: Dictionary in hud._minimap_canvas.get_visible_unit_markers():
		if bool(entry.get("is_boss", false)):
			boss_marked = true
	t.assert_true(boss_marked, "Defeat-boss map should mark the visible boss unit on the minimap")

	var seize_state: BattleState = BattleState.new()
	seize_state.setup(reg, "glacier_keep")
	hud.update_minimap(seize_state, Vector2i(0, 0))
	t.assert_eq(
		hud._minimap_canvas.get_seize_marker_tile(),
		seize_state.get_objective_target_tile(),
		"Seize map minimap should mark the seize objective target tile"
	)
	t.assert_true(
		hud._minimap_canvas.has_objective_overlay_marker(),
		"Minimap should report an active objective overlay marker"
	)

	_unmount_ui_control(hud)


func _test_hud_result_rollback_navigation(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_ui_control(hud, t)

	var quick_rollback_count: Array[int] = [0]
	hud.quick_rollback_requested.connect(func() -> void:
		quick_rollback_count[0] += 1
	)

	# Legacy call keeps rollback hidden.
	hud.show_battle_result(true, "All enemies routed.")
	t.assert_false(hud._result_rollback_btn.visible, "Legacy show_battle_result hides rollback button")

	# Rollback-enabled result overlay.
	hud.show_battle_result(true, "Routed the enemy.", "S", "Turns 5", true)
	t.assert_eq(
		hud.get_focused_result_button(), hud._result_title_btn, "After a victory, focus should start on Return to title"
	)
	hud.show_battle_result(false, "Lost on turn 5.", "", "Turns 5", true)
	t.assert_true(hud._result_overlay.visible, "Result overlay should show")
	t.assert_true(hud._result_rollback_btn.visible, "Rollback button should show when enabled")
	t.assert_true(hud._result_rollback_btn.text.contains("Rollback"), "Rollback button text should mention Rollback")
	t.assert_eq(
		hud.get_focused_result_button(),
		hud._result_restart_btn,
		"After a defeat, focus should start on Restart battle"
	)

	hud.navigate_result_buttons(1)
	t.assert_eq(hud.get_focused_result_button(), hud._result_title_btn, "Navigate +1 moves Restart -> Title")
	hud.navigate_result_buttons(1)
	t.assert_eq(hud.get_focused_result_button(), hud._result_rollback_btn, "Navigate wraps Title -> Rollback")
	hud.navigate_result_buttons(-1)
	t.assert_eq(hud.get_focused_result_button(), hud._result_title_btn, "Navigate -1 moves Rollback -> Title")
	hud.navigate_result_buttons(-1)
	t.assert_eq(hud.get_focused_result_button(), hud._result_restart_btn, "Navigate -1 moves Title -> Restart")

	hud._result_rollback_btn.pressed.emit()
	t.assert_eq(quick_rollback_count[0], 0, "Presses right after the result opens should be ignored")
	hud._result_shown_msec -= BattleHud.RESULT_INPUT_DELAY_MSEC
	hud._result_rollback_btn.pressed.emit()
	t.assert_eq(quick_rollback_count[0], 1, "Rollback button should emit quick_rollback_requested")

	hud.set_result_can_rollback(false)
	t.assert_false(hud._result_rollback_btn.visible, "set_result_can_rollback(false) hides rollback button")
	t.assert_false(
		hud.get_result_nav_buttons().has(hud._result_rollback_btn),
		"Hidden rollback button should be excluded from navigation"
	)
	hud.navigate_result_buttons(1)
	t.assert_true(
		hud.get_focused_result_button() != null
		and hud.get_focused_result_button() != hud._result_rollback_btn,
		"Navigation should cycle only visible buttons"
	)

	hud.set_result_can_rollback(true)
	t.assert_true(hud._result_rollback_btn.visible, "set_result_can_rollback(true) shows rollback button")
	hud.hide_battle_result()

	_unmount_ui_control(hud)


func _test_hud_first_player_fixes(t: TestContext) -> void:
	var reg: DataRegistry = DataRegistry.new()
	t.assert_empty(reg.load_all(), "Data packs should load")
	var state: BattleState = BattleState.new()
	state.setup(reg, "demo_skirmish")
	var hud: BattleHud = BattleHud.new()
	_mount_ui_control(hud, t)

	# End turn reads Skip while another faction moves, and says so with its own signal.
	var sent: Array[String] = []
	hud.end_turn_clicked.connect(func() -> void: sent.append("end"))
	hud.skip_phase_clicked.connect(func() -> void: sent.append("skip"))
	hud.rotate_left_clicked.connect(func() -> void: sent.append("left"))
	hud.rotate_right_clicked.connect(func() -> void: sent.append("right"))
	hud.inspect_clicked.connect(func() -> void: sent.append("inspect"))
	hud.update_turn_info(1, "enemy", 5, 8, true, false)
	t.assert_eq(hud._end_turn_btn.text, "Skip", "The button should read Skip in the enemy phase")
	t.assert_false(hud._end_turn_btn.disabled, "Skip should be usable")
	t.assert_true(hud._rollback_btn.disabled and hud._pause_btn.disabled, "Undo and Menu wait for the player phase")
	hud._end_turn_btn.pressed.emit()
	hud.set_replay_banner(true)
	t.assert_true(hud._end_turn_btn.disabled, "A replay cannot be skipped with this button")
	hud._end_turn_btn.pressed.emit()
	hud.set_replay_banner(false)
	hud.update_turn_info(2, "player", 5, 8, true, false)
	t.assert_eq(hud._end_turn_btn.text, "End turn", "The button should read End turn in the player phase")
	hud._end_turn_btn.pressed.emit()

	# View buttons.
	hud._rotate_left_btn.pressed.emit()
	hud._rotate_right_btn.pressed.emit()
	hud.update_unit_card(null, reg)
	t.assert_true(hud._inspect_btn.disabled, "Inspect needs a unit under the cursor")
	hud.update_unit_card(state.get_unit("enemy_1"), reg)
	t.assert_false(hud._inspect_btn.disabled, "Inspect should work with a unit under the cursor")
	hud._inspect_btn.pressed.emit()
	t.assert_eq(sent, ["skip", "end", "left", "right", "inspect"] as Array[String], "Each button should emit its signal")

	# Only the faction that is moving can have acted.
	var foe: UnitInstance = state.get_unit("enemy_1")
	foe.has_acted = true
	hud.update_unit_card(foe, reg)
	t.assert_false(hud._unit_status_label.visible, "Enemies should not read Acted in the player phase")
	hud.update_minimap(state, Vector2i.ZERO)
	for entry: Dictionary in hud._minimap_canvas.get_visible_unit_markers():
		if String(entry["faction"]) == "enemy":
			t.assert_false(bool(entry.get("acted", false)), "Enemy markers should not be dimmed in the player phase")

	# The free area lies between the columns.
	var free_area: Rect2 = hud.get_visible_board_rect()
	t.assert_gte(free_area.position.x, BattleHud.LEFT_COLUMN_WIDTH, "Free area should start right of the left column")
	t.assert_lte(free_area.end.y, hud.size.y, "Free area should end above the key hints")

	_unmount_ui_control(hud)


func _test_title_screen_polish(t: TestContext) -> void:
	var title: TitleScreen = TitleScreen.new()
	_mount_ui_control(title, t)

	t.assert_eq(
		title._controls_button.text,
		"Settings and controls",
		"Controls button should read Settings and controls"
	)
	var controls_events: Array[int] = [0]
	title.controls_requested.connect(func() -> void:
		controls_events[0] += 1
	)
	title._controls_button.pressed.emit()
	t.assert_eq(controls_events[0], 1, "Controls button should keep its controls_requested signal")

	t.assert_not_null(title._difficulty_btn, "Title difficulty pill should be built")
	t.assert_eq(title._difficulty_btn.text, "Difficulty: Normal", "Default title difficulty pill shows Normal")
	title.set_difficulty_display("story")
	t.assert_eq(title._difficulty_btn.text, "Difficulty: Story", "set_difficulty_display updates pill text")
	t.assert_eq(title.get_difficulty_display(), "story", "get_difficulty_display returns normalized id")
	title.set_difficulty_display("Trial")
	t.assert_eq(title._difficulty_btn.text, "Difficulty: Trial", "set_difficulty_display accepts capitalized difficulty")
	title.set_difficulty_display("bogus")
	t.assert_eq(title._difficulty_btn.text, "Difficulty: Normal", "Unknown difficulty falls back to Normal")

	var cycle_events: Array[int] = [0]
	title.difficulty_cycle_requested.connect(func() -> void:
		cycle_events[0] += 1
	)
	title._difficulty_btn.pressed.emit()
	t.assert_eq(cycle_events[0], 1, "Difficulty pill click emits difficulty_cycle_requested")
	t.assert_eq(title._difficulty_btn.text, "Difficulty: Trial", "Difficulty pill cycles Normal -> Trial")

	# 1280x720 fit with Continue Suspend visible + subtitle + buttons + footer.
	title.set_suspend_save_info(true, "Border Crossing — Turn 4")
	t.assert_true(title._continue_section.visible, "Continue Suspend section should be visible with a suspend save")
	t.assert_not_null(title.get_child(1), "TitleScreen should have a root margin container")
	if title.get_child_count() > 1:
		var root_margin_ctrl: Control = title.get_child(1) as Control
		if root_margin_ctrl != null:
			t.assert_lte(
				root_margin_ctrl.get_combined_minimum_size().y,
				720.0,
				"TitleScreen layout with Continue visible should fit inside 720px height"
			)
			t.assert_lte(
				root_margin_ctrl.get_combined_minimum_size().x,
				1280.0,
				"TitleScreen layout with Continue visible should fit inside 1280px width"
			)

	_unmount_ui_control(title)


func _test_combat_log_drawer(t: TestContext) -> void:
	var hud: BattleHud = BattleHud.new()
	_mount_ui_control(hud, t)

	# Drawer starts hidden and blocks board clicks when open.
	t.assert_not_null(hud._combat_log_panel, "BattleHud should build a combat log drawer")
	t.assert_false(hud.is_combat_log_open(), "Combat log should start closed")
	t.assert_false(hud._combat_log_panel.visible, "Combat log drawer should start hidden")
	t.assert_eq(
		hud._combat_log_panel.mouse_filter,
		Control.MOUSE_FILTER_STOP,
		"Combat log drawer must consume clicks so they never pass through to the board"
	)
	t.assert_not_null(hud._combat_log_btn, "BattleHud should expose a quick-action Log button")
	if hud._combat_log_btn != null:
		t.assert_true(hud._combat_log_btn.text.contains("Log"), "Quick-action button should read Log")
		t.assert_eq(
			hud._combat_log_btn.mouse_filter,
			Control.MOUSE_FILTER_STOP,
			"Log button must consume clicks"
		)

	# Toggle open/close via API, button press, and explicit setter.
	hud.toggle_combat_log()
	t.assert_true(hud.is_combat_log_open(), "toggle_combat_log should open the drawer")
	t.assert_true(hud._combat_log_panel.visible, "Open drawer should be visible")
	hud.toggle_combat_log()
	t.assert_false(hud.is_combat_log_open(), "toggle_combat_log should close the drawer")
	t.assert_false(hud._combat_log_panel.visible, "Closed drawer should be hidden")
	if hud._combat_log_btn != null:
		hud._combat_log_btn.pressed.emit()
		t.assert_true(hud.is_combat_log_open(), "Log quick-action button should toggle drawer open")
		t.assert_true(hud._combat_log_panel.visible, "Log button toggle should show panel")
	hud.set_combat_log_visible(false)
	t.assert_false(hud.is_combat_log_open(), "set_combat_log_visible(false) should close drawer")
	hud.set_combat_log_visible(true)
	t.assert_true(hud.is_combat_log_open(), "set_combat_log_visible(true) should open drawer")

	# Blank entries ignored; rolling buffer caps to last 30 entries.
	hud.append_combat_log("")
	hud.append_combat_log("   ")
	t.assert_eq(hud.get_combat_log_entries().size(), 0, "Blank combat log lines should be ignored")
	for i: int in range(1, 36):
		hud.append_combat_log("Action %d" % i)
	var entries: PackedStringArray = hud.get_combat_log_entries()
	t.assert_eq(entries.size(), 30, "Combat log should cap rolling buffer at 30 entries")
	if entries.size() == 30:
		t.assert_eq(entries[0], "Action 6", "Oldest entries should roll off the front of the buffer")
		t.assert_eq(entries[29], "Action 35", "Newest entry should be at the end of the buffer")
	t.assert_eq(
		hud._combat_log_list.get_child_count(),
		30,
		"Combat log list should render one row per retained entry"
	)
	if hud._combat_log_list.get_child_count() == 30:
		var first_row: Label = hud._combat_log_list.get_child(0) as Label
		var last_row: Label = hud._combat_log_list.get_child(29) as Label
		if first_row != null:
			t.assert_eq(first_row.text, "Action 6", "First rendered log row should match oldest retained entry")
		if last_row != null:
			t.assert_eq(last_row.text, "Action 35", "Last rendered log row should match newest entry")
	# Returned array must be a defensive copy.
	var copied_entries: PackedStringArray = hud.get_combat_log_entries()
	if copied_entries.size() > 0:
		copied_entries.remove_at(0)
	t.assert_eq(hud.get_combat_log_entries().size(), 30, "Mutating returned log entries must not alter internal buffer")

	# Clear empties buffer and rendered rows while leaving drawer open state untouched.
	hud.clear_combat_log()
	t.assert_eq(hud.get_combat_log_entries().size(), 0, "clear_combat_log should empty the buffer")
	t.assert_eq(hud._combat_log_list.get_child_count(), 0, "clear_combat_log should clear rendered rows")
	t.assert_true(hud.is_combat_log_open(), "clear_combat_log should preserve drawer open state")

	_unmount_ui_control(hud)


## What a settings row of the menu shows, as "name: value".
func _shown_setting(setting: Button) -> String:
	var texts: PackedStringArray = PackedStringArray()
	for cell: Node in setting.find_children("*", "Label", true, false):
		texts.append((cell as Label).text)
	return ": ".join(texts)


func _test_pause_menu_audio_and_display_controls(t: TestContext) -> void:
	var router: InputRouter = InputRouter.new()
	var menu: PauseControlsMenu = PauseControlsMenu.new()
	_mount_ui_control(menu, t)
	menu.configure(router, true)

	var master_events: Array[float] = []
	var music_events: Array[float] = []
	var sfx_events: Array[float] = []
	var fullscreen_events: Array[bool] = []
	menu.master_volume_changed.connect(func(volume: float) -> void:
		master_events.append(volume)
	)
	menu.music_volume_changed.connect(func(volume: float) -> void:
		music_events.append(volume)
	)
	menu.sfx_volume_changed.connect(func(volume: float) -> void:
		sfx_events.append(volume)
	)
	menu.fullscreen_toggled.connect(func(enabled: bool) -> void:
		fullscreen_events.append(enabled)
	)

	for volume_row: Button in [menu._master_vol_btn, menu._music_vol_btn, menu._sfx_vol_btn]:
		t.assert_eq((menu._volume_gauges[volume_row] as ProgressBar).value, 1.0, "Volume gauge starts full")

	t.assert_eq(menu._master_volume, 1.0, "Default master volume 100%")
	t.assert_eq(menu._music_volume, 1.0, "Default music volume 100%")
	t.assert_eq(menu._sfx_volume, 1.0, "Default SFX volume 100%")
	t.assert_false(menu._fullscreen_enabled, "Default display mode windowed")
	t.assert_eq(_shown_setting(menu._master_vol_btn), "Master volume: 100%", "Master volume button default label")
	t.assert_eq(_shown_setting(menu._music_vol_btn), "Music volume: 100%", "Music volume button default label")
	t.assert_eq(_shown_setting(menu._sfx_vol_btn), "Sound FX volume: 100%", "SFX volume button default label")
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Windowed", "Display button default label")

	# Volume cycle 100 -> 80 -> 60 -> 40 -> 20 -> 0 -> 100 with signal emission.
	var expected_master: Array[float] = [0.8, 0.6, 0.4, 0.2, 0.0, 1.0]
	var encountered_master: Array[float] = []
	for _i: int in range(6):
		menu._master_vol_btn.pressed.emit()
		encountered_master.append(menu._master_volume)
	t.assert_eq(encountered_master, expected_master, "Master volume button should cycle 100->80->60->40->20->0->100")
	t.assert_eq(master_events, expected_master, "master_volume_changed should emit each cycled value")
	t.assert_eq(_shown_setting(menu._master_vol_btn), "Master volume: 100%", "Master volume label wraps back to 100%")

	menu._music_vol_btn.pressed.emit()
	t.assert_eq(menu._music_volume, 0.8, "Music volume cycles to 80%")
	t.assert_eq(_shown_setting(menu._music_vol_btn), "Music volume: 80%", "Music volume label updates to 80%")
	t.assert_eq(music_events, [0.8] as Array[float], "music_volume_changed emits 0.8")
	menu.set_music_volume(0.42)
	t.assert_eq(menu._music_volume, 0.4, "set_music_volume snaps to nearest 20% step")
	t.assert_eq(_shown_setting(menu._music_vol_btn), "Music volume: 40%", "set_music_volume updates button label")
	t.assert_eq(music_events.size(), 1, "set_music_volume must not emit music_volume_changed")

	menu._sfx_vol_btn.pressed.emit()
	t.assert_eq(menu._sfx_volume, 0.8, "SFX volume cycles to 80%")
	t.assert_eq(sfx_events, [0.8] as Array[float], "sfx_volume_changed emits 0.8")
	menu.set_sfx_volume(0.2)
	t.assert_eq(menu._sfx_volume, 0.2, "set_sfx_volume sets 20%")
	t.assert_eq(_shown_setting(menu._sfx_vol_btn), "Sound FX volume: 20%", "set_sfx_volume updates button label")
	t.assert_eq(sfx_events.size(), 1, "set_sfx_volume must not emit sfx_volume_changed")

	menu.set_master_volume(0.6)
	t.assert_eq(menu._master_volume, 0.6, "set_master_volume sets 60%")
	t.assert_eq(_shown_setting(menu._master_vol_btn), "Master volume: 60%", "set_master_volume updates button label")
	t.assert_eq(master_events.size(), 6, "set_master_volume must not emit master_volume_changed")
	menu.set_master_volume(5.0)
	t.assert_eq(menu._master_volume, 1.0, "set_master_volume clamps extreme values to 100%")
	menu.set_master_volume(-2.0)
	t.assert_eq(menu._master_volume, 0.0, "set_master_volume clamps negative values to 0%")

	# Fullscreen toggle + setter.
	menu._fullscreen_btn.pressed.emit()
	t.assert_true(menu._fullscreen_enabled, "Fullscreen button toggles ON")
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Fullscreen", "Display label updates to Fullscreen")
	menu._fullscreen_btn.pressed.emit()
	t.assert_false(menu._fullscreen_enabled, "Fullscreen button toggles OFF")
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Windowed", "Display label updates to Windowed")
	t.assert_eq(fullscreen_events, [true, false] as Array[bool], "fullscreen_toggled emits per press")
	menu.set_fullscreen_enabled(true)
	t.assert_true(menu._fullscreen_enabled, "set_fullscreen_enabled updates state")
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Fullscreen", "set_fullscreen_enabled updates label")
	t.assert_eq(fullscreen_events.size(), 2, "set_fullscreen_enabled must not emit fullscreen_toggled")
	menu.set_fullscreen_enabled(false)
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Windowed", "set_fullscreen_enabled(false) restores Windowed label")

	# New controls are focusable and integrated into row-aware navigation.
	for new_btn: Button in [
		menu._master_vol_btn,
		menu._music_vol_btn,
		menu._sfx_vol_btn,
		menu._fullscreen_btn,
	]:
		t.assert_not_null(new_btn, "Audio/display control should exist")
		t.assert_true(menu._focus_ring.has(new_btn), "Focus ring should include audio/display control '%s'" % _shown_setting(new_btn))
	menu._focus_control(menu._music_vol_btn)
	menu.handle_semantic_action("move_down")
	t.assert_eq(menu._get_current_focus(), menu._sfx_mute_btn, "move_down from Music volume goes to the next row")
	menu._focus_control(menu._fullscreen_btn)
	menu.handle_semantic_action("move_right")
	t.assert_eq(menu._get_current_focus(), menu._fullscreen_btn, "move_right changes the setting and stays on it")
	t.assert_eq(_shown_setting(menu._fullscreen_btn), "Display: Fullscreen", "move_right changes the value")

	var panel_min: Vector2 = menu._panel.get_combined_minimum_size()
	t.assert_lte(panel_min.x, 1280.0 - 48.0, "Pause panel with audio/display controls still fits 1280 width")
	t.assert_lte(panel_min.y, 720.0 - 48.0, "Pause panel with audio/display controls still fits 720 height")

	_unmount_ui_control(menu)
	router.free()
